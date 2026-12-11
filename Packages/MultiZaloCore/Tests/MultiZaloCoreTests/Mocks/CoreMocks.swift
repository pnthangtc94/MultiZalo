import Foundation
@testable import MultiZaloCore

final class InMemoryProfilePersistence: ProfilePersistence, @unchecked Sendable {
    var storedProfiles: [ZaloProfile] = []
    var storedActiveID: UUID?
    var shouldThrowOnSave = false
    var shouldThrowOnLoad = false

    struct MockError: Error, LocalizedError {
        var errorDescription: String? { "Mock persistence error" }
    }

    func loadProfiles() throws -> [ZaloProfile] {
        if shouldThrowOnLoad { throw MockError() }
        return storedProfiles
    }

    func saveProfiles(_ profiles: [ZaloProfile]) throws {
        if shouldThrowOnSave { throw MockError() }
        storedProfiles = profiles
    }

    func loadActiveProfileID() -> UUID? {
        storedActiveID
    }

    func saveActiveProfileID(_ id: UUID?) {
        storedActiveID = id
    }
}

@MainActor
final class MockWebViewInstance: WebViewInstance {
    let profileID: UUID
    private(set) var reloadCount = 0
    private(set) var loadHomeCount = 0
    private(set) var tearDownCount = 0
    var onTearDown: ((UUID) -> Void)?

    init(profileID: UUID, onTearDown: ((UUID) -> Void)? = nil) {
        self.profileID = profileID
        self.onTearDown = onTearDown
    }

    func reloadPage() {
        reloadCount += 1
    }

    func loadHomeURL() {
        loadHomeCount += 1
    }

    func tearDown() {
        tearDownCount += 1
        onTearDown?(profileID)
    }
}

@MainActor
final class MockWebViewFactory: WebViewInstanceFactory {
    private(set) var createdIDs: [UUID] = []
    private(set) var instances: [MockWebViewInstance] = []
    var onTearDown: ((UUID) -> Void)?

    func makeWebView(for profileID: UUID) -> any WebViewInstance {
        createdIDs.append(profileID)
        let instance = MockWebViewInstance(profileID: profileID, onTearDown: onTearDown)
        instances.append(instance)
        return instance
    }
}

final class MockWebsiteDataStoreManager: WebsiteDataStoreManaging, @unchecked Sendable {
    private(set) var removedIdentifiers: [UUID] = []
    private(set) var clearedIdentifiers: [UUID] = []
    var shouldFailRemove = false
    var shouldFailClear = false
    var onRemoveCalled: (@MainActor (UUID) -> Void)?

    struct StoreError: Error, LocalizedError {
        var errorDescription: String? { "Mock WKWebsiteDataStore error" }
    }

    @MainActor
    func removeDataStore(for identifier: UUID) async throws {
        onRemoveCalled?(identifier)
        if shouldFailRemove { throw StoreError() }
        removedIdentifiers.append(identifier)
    }

    @MainActor
    func clearSessionData(for identifier: UUID) async throws {
        if shouldFailClear { throw StoreError() }
        clearedIdentifiers.append(identifier)
    }
}

final class MockBiometricAuthenticator: BiometricAuthenticating, @unchecked Sendable {
    var biometry: BiometryKind = .faceID
    var canEvaluate = true
    var nextResult: AuthenticationResult = .success
    private(set) var authenticateCallCount = 0

    func availableBiometry() -> BiometryKind {
        biometry
    }

    func canEvaluateDeviceOwnerAuthentication() -> Bool {
        canEvaluate
    }

    func authenticate(reason: String) async -> AuthenticationResult {
        authenticateCallCount += 1
        return nextResult
    }
}

final class InMemoryKeychainStore: KeychainStoring, @unchecked Sendable {
    private var storage: [String: Data] = [:]

    func readData(forKey key: String) throws -> Data? {
        storage[key]
    }

    func saveData(_ data: Data, forKey key: String) throws {
        storage[key] = data
    }

    func deleteData(forKey key: String) throws {
        storage.removeValue(forKey: key)
    }
}
