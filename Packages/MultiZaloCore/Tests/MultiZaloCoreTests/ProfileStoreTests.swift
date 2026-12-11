import XCTest
@testable import MultiZaloCore

@MainActor
final class ProfileStoreTests: XCTestCase {
    func testInitSeedsDefaultProfileWhenEmpty() {
        let persistence = InMemoryProfilePersistence()
        let dataStore = MockWebsiteDataStoreManager()
        let pool = WebViewPoolManager(factory: MockWebViewFactory())

        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStore,
            webViewPool: pool
        )

        XCTAssertEqual(store.profiles.count, 1)
        XCTAssertEqual(store.activeProfileID, store.profiles.first?.id)
        XCTAssertEqual(persistence.storedProfiles.count, 1)
    }

    func testSupportsFiveOrMoreIndependentProfiles() throws {
        let persistence = InMemoryProfilePersistence()
        let dataStore = MockWebsiteDataStoreManager()
        let pool = WebViewPoolManager(factory: MockWebViewFactory())
        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStore,
            webViewPool: pool,
            seedDefaultProfileIfEmpty: false
        )

        for index in 1...6 {
            try store.addProfile(name: "Zalo \(index)", color: .zaloBlue, icon: .person)
        }

        XCTAssertEqual(store.profiles.count, 6)
        let uniqueIDs = Set(store.profiles.map(\.id))
        XCTAssertEqual(uniqueIDs.count, 6, "Each profile must have a unique UUID for isolated WKWebsiteDataStore")
    }

    func testUpdateProfilePreservesUUID() throws {
        let persistence = InMemoryProfilePersistence()
        let dataStore = MockWebsiteDataStoreManager()
        let pool = WebViewPoolManager(factory: MockWebViewFactory())
        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStore,
            webViewPool: pool
        )

        let original = try XCTUnwrap(store.profiles.first)
        try store.updateProfile(id: original.id, name: "Công việc", color: .emerald, icon: .briefcase)

        let updated = try XCTUnwrap(store.profiles.first)
        XCTAssertEqual(updated.id, original.id)
        XCTAssertEqual(updated.name, "Công việc")
        XCTAssertEqual(updated.color, .emerald)
        XCTAssertEqual(updated.icon, .briefcase)
    }

    func testDeleteProfileTearsDownWebViewBeforeRemovingDataStore() async throws {
        let persistence = InMemoryProfilePersistence()
        let dataStore = MockWebsiteDataStoreManager()
        let factory = MockWebViewFactory()
        let pool = WebViewPoolManager(factory: factory)

        var eventLog: [String] = []
        factory.onTearDown = { _ in eventLog.append("tearDown") }
        dataStore.onRemoveCalled = { _ in eventLog.append("removeDataStore") }

        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStore,
            webViewPool: pool,
            seedDefaultProfileIfEmpty: false
        )

        let first = try store.addProfile(name: "Cá nhân")
        let second = try store.addProfile(name: "Bán hàng")

        // Activate both WebViews in the pool
        _ = pool.webView(for: first.id)
        _ = pool.webView(for: second.id)

        try await store.deleteProfile(id: second.id)

        XCTAssertEqual(eventLog, ["tearDown", "removeDataStore"])
        XCTAssertFalse(pool.hasActiveWebView(for: second.id))
        XCTAssertTrue(pool.hasActiveWebView(for: first.id), "Deleting one profile must not touch other profiles")
        XCTAssertEqual(dataStore.removedIdentifiers, [second.id])
        XCTAssertEqual(store.profiles.map(\.id), [first.id])
        XCTAssertEqual(store.activeProfileID, first.id)
    }

    func testDeleteProfileDoesNotRemoveMetadataWhenDataStoreCleanupFails() async throws {
        let persistence = InMemoryProfilePersistence()
        let dataStore = MockWebsiteDataStoreManager()
        dataStore.shouldFailRemove = true
        let pool = WebViewPoolManager(factory: MockWebViewFactory())
        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStore,
            webViewPool: pool
        )

        let targetID = try XCTUnwrap(store.profiles.first?.id)

        do {
            try await store.deleteProfile(id: targetID)
            XCTFail("Expected dataStoreCleanupFailed error")
        } catch let error as ProfileStoreError {
            if case .dataStoreCleanupFailed = error {
                // Expected
            } else {
                XCTFail("Unexpected error: \(error)")
            }
        }

        XCTAssertEqual(store.profiles.count, 1)
        XCTAssertNotNil(store.lastError)
    }

    func testResetSessionForQRLoginClearsOnlyTargetProfile() async throws {
        let persistence = InMemoryProfilePersistence()
        let dataStore = MockWebsiteDataStoreManager()
        let pool = WebViewPoolManager(factory: MockWebViewFactory())
        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStore,
            webViewPool: pool,
            seedDefaultProfileIfEmpty: false
        )

        let first = try store.addProfile(name: "Zalo 1")
        let second = try store.addProfile(name: "Zalo 2")
        _ = pool.webView(for: first.id)
        _ = pool.webView(for: second.id)

        try await store.resetSessionForQRLogin(profileID: first.id)

        XCTAssertEqual(dataStore.clearedIdentifiers, [first.id])
        XCTAssertFalse(pool.hasActiveWebView(for: first.id))
        XCTAssertTrue(pool.hasActiveWebView(for: second.id))
        XCTAssertEqual(store.profiles.count, 2)
    }
}
