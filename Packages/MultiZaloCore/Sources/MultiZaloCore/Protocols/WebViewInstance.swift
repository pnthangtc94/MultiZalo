import Foundation

/// Abstraction over a pooled `WKWebView` instance so `WebViewPoolManager`
/// can be thoroughly unit-tested without instantiating WebKit UI views.
@MainActor
public protocol WebViewInstance: AnyObject {
    var profileID: UUID { get }
    func reloadPage()
    func loadHomeURL()
    func tearDown()
}

/// Factory creating isolated `WebViewInstance` objects for a given profile UUID.
@MainActor
public protocol WebViewInstanceFactory: AnyObject {
    func makeWebView(for profileID: UUID) -> any WebViewInstance
}
