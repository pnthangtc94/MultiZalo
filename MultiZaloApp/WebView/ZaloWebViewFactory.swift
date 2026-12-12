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
        state.isDesktopLayout.toggle()
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.addUserScript(ZaloWebViewFactory.makeViewportScript(isMobileLayout: !state.isDesktopLayout))
        reloadPage()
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
        configuration.ignoresViewportScaleLimits = true
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let userContentController = WKUserContentController()
        userContentController.addUserScript(Self.makeViewportScript(isMobileLayout: true))
        configuration.userContentController = userContentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        // Keep the desktop User-Agent in both layouts so Zalo serves the web app.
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

    static func makeViewportScript(isMobileLayout: Bool) -> WKUserScript {
        let source = """
        (function() {
            function applyViewport() {
                var head = document.head;
                if (!head) return;
                if (\(isMobileLayout)) {
                    var meta = document.querySelector('meta[name="viewport"]');
                    if (!meta) {
                        meta = document.createElement('meta');
                        meta.name = 'viewport';
                        head.appendChild(meta);
                    }
                    meta.content = 'width=device-width, initial-scale=1, viewport-fit=cover';
                }

                if (location.origin !== 'https://id.zalo.me') return;
                var style = document.createElement('style');
                // shortcut: Zalo's login card selectors can change, update them if the form overflows again.
                style.textContent = `
                    @media (max-width: 550px) {
                        .body .body-container.show-pc-banner {
                            min-width: 0 !important;
                        }
                        .show-pc-banner .zcard-body > div:has(> div > a.btn-primary) {
                            display: none;
                        }
                        .body .form-signin input {
                            font-size: 16px !important;
                        }
                    }
                `;
                head.appendChild(style);
            }
            if (document.readyState === 'loading') {
                document.addEventListener('DOMContentLoaded', applyViewport);
            } else {
                applyViewport();
            }
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
    }
}
