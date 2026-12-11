import Foundation
import MultiZaloCore
import WebKit

/// Live iOS 17+ implementation of `WebsiteDataStoreManaging` backed by `WKWebsiteDataStore`.
final class LiveWebsiteDataStoreManager: WebsiteDataStoreManaging, Sendable {
    init() {}

    @MainActor
    func removeDataStore(for identifier: UUID) async throws {
        try await WKWebsiteDataStore.remove(forIdentifier: identifier)
    }

    @MainActor
    func clearSessionData(for identifier: UUID) async throws {
        let store = WKWebsiteDataStore(forIdentifier: identifier)
        let allTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        await store.removeData(ofTypes: allTypes, modifiedSince: .distantPast)
    }
}
