import Foundation

/// Central configuration for Zalo Web container behavior and host allow-listing.
public enum ZaloWebConfig {
    /// Entry URL for Zalo Web personal accounts.
    public static let chatURL = URL(string: "https://chat.zalo.me")!

    /// macOS Safari desktop User-Agent to prevent chat.zalo.me from redirecting to the iOS App Store.
    public static let desktopUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"

    /// Default minimum supported concurrent profiles in the WebView pool.
    public static let defaultMaxActiveWebViews = 5

    /// Allowed Zalo-owned domain suffixes that should stay inside the isolated WKWebView.
    public static let allowedInternalDomainSuffixes: [String] = [
        "zalo.me",
        "zalo.vn",
        "zaloapp.com",
        "zadn.vn",
        "zdn.vn",
        "zing.vn"
    ]

    /// Determines whether a URL belongs to the Zalo web ecosystem and should load in-place
    /// rather than opening in an external SFSafariViewController.
    public static func isInternalZaloURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else {
            return false
        }

        // Allow internal browser schemes used by web apps (about:blank, blob:, data:)
        if scheme == "about" || scheme == "blob" || scheme == "data" {
            return true
        }

        guard scheme == "https" || scheme == "http",
              let host = url.host?.lowercased() else {
            return false
        }

        return allowedInternalDomainSuffixes.contains { suffix in
            host == suffix || host.hasSuffix(".\(suffix)")
        }
    }
}
