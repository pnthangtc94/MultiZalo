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
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = ZaloWebConfig.desktopUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = false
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
}
