import Foundation

/// Represents an isolated personal Zalo account profile.
/// The `id` UUID is used directly as the persistent `WKWebsiteDataStore(forIdentifier:)` key.
public struct ZaloProfile: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public var name: String
    public var color: ProfileColor
    public var icon: ProfileIcon
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        color: ProfileColor = .zaloBlue,
        icon: ProfileIcon = .person,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.color = color
        self.icon = icon
        self.createdAt = createdAt
    }

    /// Returns a trimmed, non-empty display name with a safe fallback.
    public var sanitizedName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Tài khoản Zalo" : trimmed
    }
}
