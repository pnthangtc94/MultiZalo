import Foundation

/// Abstraction over iOS 17+ `WKWebsiteDataStore` lifecycle operations.
public protocol WebsiteDataStoreManaging: Sendable {
    /// Completely removes the persistent `WKWebsiteDataStore` for the given profile UUID.
    /// Callers MUST tear down any active `WKWebView` using this identifier before calling.
    @MainActor
    func removeDataStore(for identifier: UUID) async throws

    /// Clears cookies/website data inside an existing store without deleting the profile
    /// (used for forcing a fresh QR re-login).
    @MainActor
    func clearSessionData(for identifier: UUID) async throws
}
