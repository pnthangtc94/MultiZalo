import Foundation
import Observation

/// Manages a pool of live, isolated `WebViewInstance` objects so switching between
/// Zalo accounts is instantaneous without reloading conversations.
/// Uses an LRU eviction policy and supports aggressive cleanup on iOS memory warnings.
@MainActor
@Observable
public final class WebViewPoolManager {
    @ObservationIgnored private let factory: any WebViewInstanceFactory
    private var pool: [UUID: any WebViewInstance] = [:]
    /// Ordered from least-recently-used (index 0) to most-recently-used (last).
    /// Ignored by Observation so LRU bookkeeping never triggers SwiftUI re-renders.
    @ObservationIgnored private var usageOrder: [UUID] = []

    /// Maximum number of concurrent live WebViews kept in memory.
    public var maxActiveWebViews: Int {
        didSet {
            let clamped = max(1, maxActiveWebViews)
            if maxActiveWebViews != clamped {
                maxActiveWebViews = clamped
                return
            }
            trimPoolIfNeeded(preserving: usageOrder.last)
        }
    }

    public init(
        factory: any WebViewInstanceFactory,
        maxActiveWebViews: Int = ZaloWebConfig.defaultMaxActiveWebViews
    ) {
        self.factory = factory
        self.maxActiveWebViews = max(1, maxActiveWebViews)
    }

    /// Number of currently live WebViews in the pool.
    public var activeCount: Int {
        pool.count
    }

    /// Returns whether a live WebView currently exists for the given profile ID.
    public func hasActiveWebView(for profileID: UUID) -> Bool {
        pool[profileID] != nil
    }

    /// Returns an existing live WebView for `profileID`, or creates and caches a new one.
    /// Marks `profileID` as most-recently-used and evicts LRU entries if over capacity.
    @discardableResult
    public func webView(for profileID: UUID) -> any WebViewInstance {
        if let existing = pool[profileID] {
            touch(profileID)
            return existing
        }

        let created = factory.makeWebView(for: profileID)
        pool[profileID] = created
        touch(profileID)
        trimPoolIfNeeded(preserving: profileID)
        return created
    }

    /// Returns an existing WebView without creating a new one.
    public func existingWebView(for profileID: UUID) -> (any WebViewInstance)? {
        pool[profileID]
    }

    /// Tears down and removes the WebView for `profileID` from the pool.
    /// MUST be called before `WKWebsiteDataStore.remove(forIdentifier:)` to avoid "in use" errors.
    public func evict(profileID: UUID) {
        if let instance = pool.removeValue(forKey: profileID) {
            instance.tearDown()
        }
        usageOrder.removeAll { $0 == profileID }
    }

    /// Handles iOS memory warnings by tearing down all WebViews except the currently visible profile.
    /// Persistent `WKWebsiteDataStore(forIdentifier:)` ensures sessions survive eviction.
    public func handleMemoryWarning(keeping activeProfileID: UUID?) {
        let idsToEvict = pool.keys.filter { $0 != activeProfileID }
        for id in idsToEvict {
            evict(profileID: id)
        }
    }

    /// Tears down and removes all WebViews from the pool.
    public func evictAll() {
        let allIDs = Array(pool.keys)
        for id in allIDs {
            evict(profileID: id)
        }
    }

    private func touch(_ profileID: UUID) {
        if usageOrder.last == profileID { return }
        usageOrder.removeAll { $0 == profileID }
        usageOrder.append(profileID)
    }

    private func trimPoolIfNeeded(preserving protectedID: UUID?) {
        while pool.count > maxActiveWebViews {
            guard let victimID = usageOrder.first(where: { $0 != protectedID }) else {
                break
            }
            evict(profileID: victimID)
        }
    }
}
