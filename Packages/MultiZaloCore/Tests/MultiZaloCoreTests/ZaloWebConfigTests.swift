import XCTest
@testable import MultiZaloCore

final class ZaloWebConfigTests: XCTestCase {
    func testInternalZaloURLsAreAllowed() {
        let internalURLs = [
            "https://chat.zalo.me",
            "https://id.zalo.me/account?continue=https://chat.zalo.me",
            "https://zalo.me/pc",
            "https://stc-zaloprofile.zdn.vn/image.jpg",
            "https://s120-ava-talk.zadn.vn/avatar.jpg",
            "https://zaloapp.com/auth",
            "about:blank",
            "blob:https://chat.zalo.me/1234-5678"
        ]

        for raw in internalURLs {
            let url = URL(string: raw)!
            XCTAssertTrue(ZaloWebConfig.isInternalZaloURL(url), "Expected \(raw) to be internal")
        }
    }

    func testExternalURLsAreRoutedOutsideWebView() {
        let externalURLs = [
            "https://google.com",
            "https://youtube.com/watch?v=123",
            "https://evil-zalo.me.attacker.com/phish",
            "https://notzalo.me/login",
            "mailto:user@example.com"
        ]

        for raw in externalURLs {
            let url = URL(string: raw)!
            XCTAssertFalse(ZaloWebConfig.isInternalZaloURL(url), "Expected \(raw) to be external")
        }
    }
}
