import XCTest
@testable import MultiZaloCore

@MainActor
final class WebViewPoolManagerTests: XCTestCase {
    func testReusesExistingWebViewWithoutRecreating() {
        let factory = MockWebViewFactory()
        let pool = WebViewPoolManager(factory: factory, maxActiveWebViews: 5)
        let profileID = UUID()

        let first = pool.webView(for: profileID)
        let second = pool.webView(for: profileID)

        XCTAssertTrue(first === second)
        XCTAssertEqual(factory.createdIDs.count, 1)
        XCTAssertEqual(pool.activeCount, 1)
    }

    func testEvictsLeastRecentlyUsedWhenCapacityExceeded() {
        let factory = MockWebViewFactory()
        let pool = WebViewPoolManager(factory: factory, maxActiveWebViews: 2)

        let id1 = UUID()
        let id2 = UUID()
        let id3 = UUID()

        let view1 = pool.webView(for: id1) as! MockWebViewInstance
        _ = pool.webView(for: id2)
        // Touch id1 so id2 becomes LRU
        _ = pool.webView(for: id1)
        _ = pool.webView(for: id3)

        XCTAssertEqual(pool.activeCount, 2)
        XCTAssertTrue(pool.hasActiveWebView(for: id1))
        XCTAssertTrue(pool.hasActiveWebView(for: id3))
        XCTAssertFalse(pool.hasActiveWebView(for: id2))
        XCTAssertEqual(view1.tearDownCount, 0)
        XCTAssertEqual(factory.instances[1].tearDownCount, 1)
    }

    func testHandleMemoryWarningEvictsAllInactiveWebViews() {
        let factory = MockWebViewFactory()
        let pool = WebViewPoolManager(factory: factory, maxActiveWebViews: 5)

        let ids = (0..<5).map { _ in UUID() }
        for id in ids {
            _ = pool.webView(for: id)
        }
        XCTAssertEqual(pool.activeCount, 5)

        let activeID = ids[2]
        pool.handleMemoryWarning(keeping: activeID)

        XCTAssertEqual(pool.activeCount, 1)
        XCTAssertTrue(pool.hasActiveWebView(for: activeID))
        for (index, instance) in factory.instances.enumerated() {
            if index == 2 {
                XCTAssertEqual(instance.tearDownCount, 0)
            } else {
                XCTAssertEqual(instance.tearDownCount, 1)
            }
        }
    }

    func testEvictCallsTearDownAndRemovesInstance() {
        let factory = MockWebViewFactory()
        let pool = WebViewPoolManager(factory: factory)
        let id = UUID()

        let instance = pool.webView(for: id) as! MockWebViewInstance
        pool.evict(profileID: id)

        XCTAssertEqual(instance.tearDownCount, 1)
        XCTAssertFalse(pool.hasActiveWebView(for: id))
        XCTAssertEqual(pool.activeCount, 0)
    }

    func testExistingWebViewIsPureReadAndDoesNotTriggerCreation() {
        let factory = MockWebViewFactory()
        let pool = WebViewPoolManager(factory: factory)
        let id = UUID()

        XCTAssertNil(pool.existingWebView(for: id))
        XCTAssertEqual(factory.createdIDs.count, 0)

        let created = pool.webView(for: id)
        let readBack = pool.existingWebView(for: id)
        XCTAssertTrue(created === readBack)
        XCTAssertEqual(factory.createdIDs.count, 1)
    }
}
