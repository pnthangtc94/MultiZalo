# Kiến trúc MultiZalo (iOS 17+ / Swift 6 / SwiftUI)

## 1. Tổng quan giải pháp

Ứng dụng cho phép người dùng đăng nhập và sử dụng đồng thời nhiều tài khoản Zalo cá nhân trên iPhone bằng kiến trúc **Multi-Profile `WKWebView` Container** kết nối tới `https://chat.zalo.me`.

- **Cô lập phiên đăng nhập tuyệt đối:** Mỗi `ZaloProfile` sở hữu một `UUID` cố định được lưu bền vững. Khi khởi tạo `WKWebView`, ứng dụng gắn `WKWebsiteDataStore(forIdentifier: profile.id)` (API chuẩn từ iOS 17+), giúp tách biệt hoàn toàn Cookies, `localStorage`, `sessionStorage`, IndexedDB và Cache giữa các tài khoản.
- **Tương thích Zalo Web trên iPhone:** Kết hợp `preferredContentMode = .desktop` và `customUserAgent` của macOS Safari để tránh `chat.zalo.me` ép chuyển hướng sang App Store.
- **Không dùng backend trung gian:** Mọi dữ liệu phiên chỉ nằm cục bộ trong sandbox iOS của thiết bị; không reverse-engineer giao thức Zalo và không clone/re-sign IPA.

## 2. Cấu trúc mô-đun

```text
MultiZalo/
├── Packages/MultiZaloCore/       # Tầng logic cốt lõi, độc lập UI, dễ unit test (Swift 6)
│   ├── Models/                   # ZaloProfile, ProfileAppearance
│   ├── Protocols/                # Protocol DI cho Persistence, DataStore, Biometrics, Keychain, WebViewPool
│   ├── Services/                 # ProfileStore, WebViewPoolManager, AppLockManager, KeychainStore
│   └── Config/                   # ZaloWebConfig (URL, Desktop UA, danh sách host Zalo hợp lệ)
├── MultiZaloApp/                 # Ứng dụng iOS SwiftUI
│   ├── Adapters/                 # Triển khai thật cho WKWebsiteDataStore, LAContext, PooledWKWebView
│   ├── WebView/                  # ZaloWebViewFactory, Coordinator (Upload/Download/External Link), Host
│   └── Views/                    # MainContainerView, ProfileSwitcherBar, ProfileManagement, AppLock, PrivacyBlur
└── project.yml                   # Cấu hình XcodeGen sinh .xcodeproj chuẩn cho Xcode
```

## 3. Vòng đời bộ nhớ `WKWebView` & Quy tắc xóa an toàn

1. **Giữ trạng thái khi chuyển tài khoản:** `WebViewPoolManager` lưu giữ các `WKWebView` đang hoạt động theo chiến lược LRU (`maxActiveWebViews`, mặc định 5). `IsolatedWebViewHost` chỉ hoán đổi subview đang hiển thị mà không hủy `WKWebView`, nên chuyển tab không bị reload cuộc trò chuyện.
2. **Xử lý cảnh báo bộ nhớ (`didReceiveMemoryWarningNotification`):** Tự động giải phóng (`evictInactive`) tất cả `WKWebView` không phải tài khoản đang mở. Phiên đăng nhập vẫn an toàn vì dữ liệu đã nằm trong `WKWebsiteDataStore(forIdentifier:)` trên đĩa.
3. **Quy tắc bắt buộc khi xóa tài khoản:**
   - Bước 1: Giải phóng và hủy `WKWebView` tương ứng khỏi `WebViewPoolManager` trước (gọi `stopLoading()`, gỡ delegate, xóa khỏi view hierarchy).
   - Bước 2: Gọi `try await WKWebsiteDataStore.remove(forIdentifier: profile.id)` để tránh lỗi *"data store is in use"* của WebKit.
   - Bước 3: Xóa metadata khỏi `ProfileStore` và tự động chuyển sang tài khoản khả dụng khác (nếu có).

## 4. Bảo mật & Quyền riêng tư

- **App Lock:** Hỗ trợ Face ID / Touch ID / Passcode qua `LocalAuthentication` (`deviceOwnerAuthentication`), lưu trạng thái bật/tắt trong Keychain. Tự động khóa lại khi ứng dụng quay về từ background nếu bật khóa.
- **Privacy Blur:** Hiển thị lớp phủ làm mờ ngay khi `scenePhase != .active` để che nội dung tin nhắn trong App Switcher.
- **Liên kết ngoài:** Mọi link ngoài hệ sinh thái Zalo mở bằng `SFSafariViewController` độc lập, không làm lộ phiên Zalo.
