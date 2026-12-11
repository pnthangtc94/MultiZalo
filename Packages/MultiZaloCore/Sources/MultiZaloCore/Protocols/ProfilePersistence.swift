import Foundation

/// Persistence abstraction for storing and loading `ZaloProfile` metadata.
public protocol ProfilePersistence: Sendable {
    func loadProfiles() throws -> [ZaloProfile]
    func saveProfiles(_ profiles: [ZaloProfile]) throws
    func loadActiveProfileID() -> UUID?
    func saveActiveProfileID(_ id: UUID?)
}
