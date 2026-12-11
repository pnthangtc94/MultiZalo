import Foundation
import MultiZaloCore
import WebKit

/// Live `WKWebView` wrapper conforming to `WebViewInstance` with strict lifecycle cleanup.
@MainActor
final class PooledWKWebView: WebViewInstance {
    let profileID: UUID
    let webView: WKWebView
    let state: WebPageState
    private let coordinator: ZaloWebViewCoordinator
    private var progressObservation: NSKeyValueObservation?
    private var loadingObservation: NSKeyValueObservation?
    private(set) var isDesktopLayout: Bool = false

    init(
        profileID: UUID,
        webView: WKWebView,
        state: WebPageState,
        coordinator: ZaloWebViewCoordinator
    ) {
        self.profileID = profileID
        self.webView = webView
        self.state = state
        self.coordinator = coordinator

        self.progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak state] view, _ in
            Task { @MainActor in
                state?.estimatedProgress = view.estimatedProgress
            }
        }

        self.loadingObservation = webView.observe(\.isLoading, options: [.new]) { [weak state] view, _ in
            Task { @MainActor in
                state?.isLoading = view.isLoading
            }
        }
    }

    func reloadPage() {
        state.errorMessage = nil
        if webView.url == nil {
            loadHomeURL()
        } else {
            webView.reload()
        }
    }

    func loadHomeURL() {
        state.errorMessage = nil
        webView.load(URLRequest(url: ZaloWebConfig.chatURL))
    }

    /// Toggles between mobile-scaled viewport (default for iPhone) and full PC desktop viewport.
    func toggleLayoutMode() {
        isDesktopLayout.toggle()
        webView.configuration.defaultWebpagePreferences.preferredContentMode = isDesktopLayout ? .desktop : .mobile
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.addUserScript(ZaloWebViewFactory.makeQRVisibilityKeepAliveScript())
        if !isDesktopLayout {
            controller.addUserScript(ZaloWebViewFactory.makeMobileViewportScript())
        }
        webView.reload()
    }

    func tearDown() {
        progressObservation?.invalidate()
        progressObservation = nil
        loadingObservation?.invalidate()
        loadingObservation = nil

        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.removeFromSuperview()
    }
}

/// Factory that constructs completely isolated `WKWebView` instances backed by
/// iOS 17+ `WKWebsiteDataStore(forIdentifier:)`.
@MainActor
final class ZaloWebViewFactory: WebViewInstanceFactory {
    init() {}

    func makeWebView(for profileID: UUID) -> any WebViewInstance {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: profileID)
        // Use mobile content mode for crisp iPhone-sized rendering while keeping desktop User-Agent
        // so chat.zalo.me does not redirect to the App Store.
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let userContentController = WKUserContentController()
        userContentController.addUserScript(Self.makeMobileViewportScript())
        userContentController.addUserScript(Self.makeQRVisibilityKeepAliveScript())
        configuration.userContentController = userContentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = ZaloWebConfig.desktopUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        let state = WebPageState()
        let coordinator = ZaloWebViewCoordinator(state: state)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator

        let pooled = PooledWKWebView(
            profileID: profileID,
            webView: webView,
            state: state,
            coordinator: coordinator
        )
        pooled.loadHomeURL()
        return pooled
    }

    /// Forces mobile device-width viewport so Zalo Web renders at comfortable iPhone scale.
    static func makeMobileViewportScript() -> WKUserScript {
        let source = """
        (function() {
            function applyMobileViewport() {
                var head = document.head || document.getElementsByTagName('head')[0];
                if (!head) return;
                var meta = document.querySelector('meta[name="viewport"]');
                if (!meta) {
                    meta = document.createElement('meta');
                    meta.name = 'viewport';
                    head.appendChild(meta);
                }
                meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=2.0, viewport-fit=cover';
            }
            if (document.readyState === 'loading') {
                document.addEventListener('DOMContentLoaded', applyMobileViewport);
            } else {
                applyMobileViewport();
            }
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
    }

    /// Prevents Zalo's login page from resetting the QR code when the user temporarily switches
    /// to the official Zalo app on the same iPhone to scan a QR screenshot.
    static func makeQRVisibilityKeepAliveScript() -> WKUserScript {
        let source = """
        (function() {
            try {
                Object.defineProperty(document, 'hidden', {
                    get: function() { return false; },
                    configurable: true
                });
                Object.defineProperty(document, 'visibilityState', {
                    get: function() { return 'visible'; },
                    configurable: true
                });
                document.addEventListener('visibilitychange', function(e) {
                    var host = window.location.hostname || '';
                    var path = window.location.pathname || '';
                    if (host.indexOf('id.zalo.me') !== -1 || path.indexOf('login') !== -1) {
                        e.stopImmediatePropagation();
                    }
                }, true);
            } catch (err) {}
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }
}
