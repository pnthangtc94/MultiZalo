import Foundation

/// `UserDefaults`-backed persistence for non-sensitive `ZaloProfile` metadata (name, UUID, color, icon).
public final class UserDefaultsProfilePersistence: ProfilePersistence, @unchecked Sendable {
    private let defaults: UserDefaults
    private let profilesKey: String
    private let activeProfileIDKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(
        defaults: UserDefaults = .standard,
        profilesKey: String = "com.multizalo.profiles.v1",
        activeProfileIDKey: String = "com.multizalo.activeProfileID.v1"
    ) {
        self.defaults = defaults
        self.profilesKey = profilesKey
        self.activeProfileIDKey = activeProfileIDKey
    }

    public func loadProfiles() throws -> [ZaloProfile] {
        guard let data = defaults.data(forKey: profilesKey) else {
            return []
        }
        return try decoder.decode([ZaloProfile].self, from: data)
    }

    public func saveProfiles(_ profiles: [ZaloProfile]) throws {
        let data = try encoder.encode(profiles)
        defaults.set(data, forKey: profilesKey)
    }

    public func loadActiveProfileID() -> UUID? {
        guard let raw = defaults.string(forKey: activeProfileIDKey) else {
            return nil
        }
        return UUID(uuidString: raw)
    }

    public func saveActiveProfileID(_ id: UUID?) {
        if let id {
            defaults.set(id.uuidString, forKey: activeProfileIDKey)
        } else {
            defaults.removeObject(forKey: activeProfileIDKey)
        }
    }
}
