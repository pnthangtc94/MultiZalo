import Foundation
import MultiZaloCore
import Observation
import UIKit
import WebKit

/// Observable UI state for an individual isolated Zalo `WKWebView`.
@MainActor
@Observable
final class WebPageState {
    var isDesktopLayout = false
    var isLoading: Bool = false
    var estimatedProgress: Double = 0
    var errorMessage: String?
    var externalURLToOpen: URL?
    var downloadedFileURL: URL?
}

/// Handles navigation, external link routing, file downloads, JS dialogs,
/// and media capture permissions for a single isolated Zalo `WKWebView`.
@MainActor
final class ZaloWebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    let state: WebPageState
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    init(state: WebPageState) {
        self.state = state
        super.init()
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        preferences: WKWebpagePreferences
    ) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        if navigationAction.targetFrame?.isMainFrame == true {
            preferences.preferredContentMode = state.isDesktopLayout ? .desktop : .mobile
        }

        guard let url = navigationAction.request.url else {
            return (.allow, preferences)
        }

        // Handle phone/email links via system handler
        if let scheme = url.scheme?.lowercased(), scheme == "tel" || scheme == "mailto" {
            await UIApplication.shared.open(url)
            return (.cancel, preferences)
        }

        // Open non-Zalo links clicked by the user in SFSafariViewController
        if navigationAction.navigationType == .linkActivated,
           !ZaloWebConfig.isInternalZaloURL(url) {
            state.externalURLToOpen = url
            return (.cancel, preferences)
        }

        // Download explicit attachment links
        if navigationAction.shouldPerformDownload {
            return (.download, preferences)
        }

        return (.allow, preferences)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        if !navigationResponse.canShowMIMEType {
            return .download
        }

        if let httpResponse = navigationResponse.response as? HTTPURLResponse,
           let disposition = httpResponse.value(forHTTPHeaderField: "Content-Disposition")?.lowercased(),
           disposition.contains("attachment") {
            return .download
        }

        return .allow
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        state.errorMessage = nil
        state.isLoading = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        state.isLoading = false
        state.estimatedProgress = 1.0
        state.errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // Recover automatically if iOS terminates the WebContent process under memory pressure
        webView.reload()
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        // Ignore user/redirect cancellations (-999) and WebKit frame load interruptions (102)
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 {
            return
        }

        state.isLoading = false
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorNotConnectedToInternet {
            state.errorMessage = "Không có kết nối Internet. Vui lòng kiểm tra mạng và thử lại."
        } else {
            state.errorMessage = "Không thể tải Zalo Web: \(error.localizedDescription)"
        }
    }

    // MARK: - WKUIDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let url = navigationAction.request.url else {
            return nil
        }

        if ZaloWebConfig.isInternalZaloURL(url) {
            webView.load(navigationAction.request)
        } else {
            state.externalURLToOpen = url
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType
    ) async -> WKPermissionDecision {
        var components = URLComponents()
        components.scheme = origin.protocol
        components.host = origin.host
        if let url = components.url, ZaloWebConfig.isInternalZaloURL(url) {
            return .grant
        }
        return .prompt
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async {
        await withCheckedContinuation { continuation in
            guard let presenter = Self.topViewController() else {
                continuation.resume()
                return
            }
            let alert = UIAlertController(title: "Zalo", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Đồng ý", style: .default) { _ in
                continuation.resume()
            })
            presenter.present(alert, animated: true)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async -> Bool {
        await withCheckedContinuation { continuation in
            guard let presenter = Self.topViewController() else {
                continuation.resume(returning: false)
                return
            }
            let alert = UIAlertController(title: "Zalo", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in
                continuation.resume(returning: false)
            })
            alert.addAction(UIAlertAction(title: "Đồng ý", style: .default) { _ in
                continuation.resume(returning: true)
            })
            presenter.present(alert, animated: true)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo
    ) async -> String? {
        await withCheckedContinuation { continuation in
            guard let presenter = Self.topViewController() else {
                continuation.resume(returning: nil)
                return
            }
            let alert = UIAlertController(title: "Zalo", message: prompt, preferredStyle: .alert)
            alert.addTextField { textField in
                textField.text = defaultText
            }
            alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in
                continuation.resume(returning: nil)
            })
            alert.addAction(UIAlertAction(title: "Đồng ý", style: .default) { _ in
                continuation.resume(returning: alert.textFields?.first?.text)
            })
            presenter.present(alert, animated: true)
        }
    }

    // MARK: - WKDownloadDelegate

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String
    ) async -> URL? {
        let safeFilename = suggestedFilename.isEmpty ? "zalo-file-\(UUID().uuidString.prefix(8))" : suggestedFilename
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("MultiZaloDownloads", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = folder.appendingPathComponent(safeFilename)
        downloadDestinations[ObjectIdentifier(download)] = destination
        return destination
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let destination = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) {
            state.downloadedFileURL = destination
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        state.errorMessage = "Tải tệp thất bại: \(error.localizedDescription)"
    }

    // MARK: - Helper

    private static func topViewController() -> UIViewController? {
        let activeScene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var controller = activeScene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }
}
