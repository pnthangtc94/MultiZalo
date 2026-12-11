import SafariServices
import SwiftUI
import UIKit
import WebKit

/// Persistent `UIViewController` container that swaps visible `WKWebView` instances
/// without destroying or reloading inactive WebViews kept in `WebViewPoolManager`.
final class WebViewContainerViewController: UIViewController {
    private weak var displayedWebView: WKWebView?

    func display(_ webView: WKWebView?) {
        guard displayedWebView !== webView else { return }

        displayedWebView?.removeFromSuperview()
        displayedWebView = webView

        guard let webView else { return }
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }
}

/// SwiftUI bridge hosting the currently active pooled `WKWebView`.
struct IsolatedWebViewHost: UIViewControllerRepresentable {
    let webView: WKWebView?

    func makeUIViewController(context: Context) -> WebViewContainerViewController {
        let controller = WebViewContainerViewController()
        controller.view.backgroundColor = .systemBackground
        controller.display(webView)
        return controller
    }

    func updateUIViewController(_ uiViewController: WebViewContainerViewController, context: Context) {
        uiViewController.display(webView)
    }
}

/// Presents external non-Zalo links in an isolated `SFSafariViewController`.
struct SafariSheetView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .done
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

/// Presents the system Share Sheet so users can save downloaded Zalo files to Files/Photos.
struct ShareSheetView: UIViewControllerRepresentable {
    let fileURL: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
