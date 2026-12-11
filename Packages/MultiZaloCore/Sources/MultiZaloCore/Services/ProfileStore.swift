import Foundation
import Observation

/// Errors thrown by `ProfileStore`.
public enum ProfileStoreError: Error, LocalizedError, Equatable, Sendable {
    case profileNotFound
    case persistenceFailed(String)
    case dataStoreCleanupFailed(String)

    public var errorDescription: String? {
        switch self {
        case .profileNotFound:
            return "Không tìm thấy tài khoản Zalo được yêu cầu."
        case .persistenceFailed(let message):
            return "Không thể lưu danh sách tài khoản: \(message)"
        case .dataStoreCleanupFailed(let message):
            return "Không thể dọn sạch dữ liệu phiên đăng nhập: \(message)"
        }
    }
}

/// Manages CRUD lifecycle of isolated Zalo profiles, coordinating WebView teardown
/// and `WKWebsiteDataStore` cleanup to guarantee session isolation.
@MainActor
@Observable
public final class ProfileStore {
    public private(set) var profiles: [ZaloProfile] = []
    public private(set) var activeProfileID: UUID?
    public private(set) var lastError: ProfileStoreError?

    private let persistence: any ProfilePersistence
    private let dataStoreManager: any WebsiteDataStoreManaging
    private let webViewPool: WebViewPoolManager

    public init(
        persistence: any ProfilePersistence,
        dataStoreManager: any WebsiteDataStoreManaging,
        webViewPool: WebViewPoolManager,
        seedDefaultProfileIfEmpty: Bool = true
    ) {
        self.persistence = persistence
        self.dataStoreManager = dataStoreManager
        self.webViewPool = webViewPool

        do {
            let loaded = try persistence.loadProfiles()
            self.profiles = loaded
        } catch {
            self.profiles = []
            self.lastError = .persistenceFailed(error.localizedDescription)
        }

        if self.profiles.isEmpty && seedDefaultProfileIfEmpty {
            let defaultProfile = ZaloProfile(
                name: "Zalo Chính",
                color: .zaloBlue,
                icon: .person
            )
            self.profiles = [defaultProfile]
            self.activeProfileID = defaultProfile.id
            persistSilently()
        } else {
            let savedActiveID = persistence.loadActiveProfileID()
            if let savedActiveID, self.profiles.contains(where: { $0.id == savedActiveID }) {
                self.activeProfileID = savedActiveID
            } else {
                self.activeProfileID = self.profiles.first?.id
            }
        }
    }

    /// Currently selected profile, if any.
    public var activeProfile: ZaloProfile? {
        guard let activeProfileID else { return nil }
        return profiles.first { $0.id == activeProfileID }
    }

    /// Selects a profile as active and persists the selection.
    public func selectProfile(id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        activeProfileID = id
        persistence.saveActiveProfileID(id)
    }

    /// Adds a new isolated profile and optionally switches to it immediately.
    @discardableResult
    public func addProfile(
        name: String,
        color: ProfileColor = .zaloBlue,
        icon: ProfileIcon = .person,
        selectImmediately: Bool = true
    ) throws -> ZaloProfile {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmed.isEmpty ? "Zalo \(profiles.count + 1)" : trimmed
        let profile = ZaloProfile(name: resolvedName, color: color, icon: icon)

        profiles.append(profile)
        if selectImmediately || activeProfileID == nil {
            activeProfileID = profile.id
        }

        try persistOrRollback {
            self.profiles.removeAll { $0.id == profile.id }
            if self.activeProfileID == profile.id {
                self.activeProfileID = self.profiles.first?.id
            }
        }
        return profile
    }

    /// Updates display metadata (name, color, icon) of an existing profile without touching its UUID/session.
    public func updateProfile(
        id: UUID,
        name: String,
        color: ProfileColor,
        icon: ProfileIcon
    ) throws {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else {
            throw ProfileStoreError.profileNotFound
        }

        let previous = profiles[index]
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        profiles[index].name = trimmed.isEmpty ? previous.sanitizedName : trimmed
        profiles[index].color = color
        profiles[index].icon = icon

        try persistOrRollback {
            self.profiles[index] = previous
        }
    }

    /// Deletes a profile and completely wipes its persistent `WKWebsiteDataStore`.
    /// Order is strictly enforced:
    /// 1. Tear down and evict any live `WKWebView` holding the store.
    /// 2. Remove the persistent `WKWebsiteDataStore(forIdentifier:)`.
    /// 3. Remove metadata and update `activeProfileID`.
    public func deleteProfile(id: UUID) async throws {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else {
            throw ProfileStoreError.profileNotFound
        }

        // Step 1: Must tear down live WKWebView first so the data store is not "in use".
        webViewPool.evict(profileID: id)

        // Step 2: Wipe the persistent isolated WKWebsiteDataStore on disk.
        do {
            try await dataStoreManager.removeDataStore(for: id)
        } catch {
            let storeError = ProfileStoreError.dataStoreCleanupFailed(error.localizedDescription)
            lastError = storeError
            throw storeError
        }

        // Step 3: Remove profile metadata and select fallback profile.
        let removed = profiles.remove(at: index)
        let previousActiveID = activeProfileID
        if activeProfileID == id {
            activeProfileID = profiles.first?.id
        }

        do {
            try persistence.saveProfiles(profiles)
            persistence.saveActiveProfileID(activeProfileID)
            lastError = nil
        } catch {
            profiles.insert(removed, at: index)
            activeProfileID = previousActiveID
            let persistenceError = ProfileStoreError.persistenceFailed(error.localizedDescription)
            lastError = persistenceError
            throw persistenceError
        }
    }

    /// Clears only the session data (cookies/storage) of a specific profile to force a fresh QR code login,
    /// without affecting any other profiles.
    public func resetSessionForQRLogin(profileID: UUID) async throws {
        guard profiles.contains(where: { $0.id == profileID }) else {
            throw ProfileStoreError.profileNotFound
        }

        webViewPool.evict(profileID: profileID)

        do {
            try await dataStoreManager.clearSessionData(for: profileID)
            lastError = nil
        } catch {
            let storeError = ProfileStoreError.dataStoreCleanupFailed(error.localizedDescription)
            lastError = storeError
            throw storeError
        }
    }

    public func clearLastError() {
        lastError = nil
    }

    private func persistOrRollback(_ rollback: () -> Void) throws {
        do {
            try persistence.saveProfiles(profiles)
            persistence.saveActiveProfileID(activeProfileID)
            lastError = nil
        } catch {
            rollback()
            let persistenceError = ProfileStoreError.persistenceFailed(error.localizedDescription)
            lastError = persistenceError
            throw persistenceError
        }
    }

    private func persistSilently() {
        do {
            try persistence.saveProfiles(profiles)
            persistence.saveActiveProfileID(activeProfileID)
        } catch {
            lastError = .persistenceFailed(error.localizedDescription)
        }
    }
}
