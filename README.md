# MultiZalo (iOS 17+ / Swift 6 / SwiftUI)

Ứng dụng iOS cho iPhone cho phép đăng nhập và sử dụng đồng thời nhiều tài khoản Zalo cá nhân trong cùng một ứng dụng, theo kiến trúc **Multi-Profile `WKWebView` Container** truy cập `https://chat.zalo.me`.

## Tính năng chính (MVP)

- **Cô lập phiên tuyệt đối (iOS 17+):** Mỗi tài khoản sở hữu một `UUID` riêng ánh xạ trực tiếp sang `WKWebsiteDataStore(forIdentifier:)`, tách biệt hoàn toàn Cookies, `localStorage`, IndexedDB và cache.
- **Quản lý nhiều tài khoản (5+ tài khoản độc lập):** Thêm mới, đổi tên gợi nhớ, gán màu & biểu tượng phân biệt, xóa tài khoản kèm dọn sạch phiên bằng `WKWebsiteDataStore.remove(forIdentifier:)`.
- **Chuyển đổi mượt mà không reload:** `WebViewPoolManager` giữ các `WKWebView` đang hoạt động theo chính sách LRU, tự động giải phóng tab nền khi iOS phát cảnh báo bộ nhớ (`didReceiveMemoryWarningNotification`).
- **Tối ưu cho Zalo Web trên iPhone:** Dùng `preferredContentMode = .desktop` + macOS Safari `customUserAgent`, hỗ trợ gửi ảnh/tệp tin, tải tệp về máy (Share Sheet), mở liên kết ngoài qua `SFSafariViewController`, tải lại trang, đăng nhập lại bằng mã QR và báo lỗi mất mạng rõ ràng.
- **Bảo mật & Quyền riêng tư:** Khóa ứng dụng bằng Face ID / Touch ID / Passcode (`LocalAuthentication`, lưu cấu hình trong Keychain), tự động làm mờ màn hình khi vào App Switcher, hoàn toàn không dùng backend trung gian.

---

## Cách 1: Build `.ipa` và cài lên iPhone từ Windows (Không cần máy Mac)

Dự án đã tích hợp sẵn GitHub Actions workflow `.github/workflows/ios-ci.yml` chạy trên máy ảo `macos-15`.

### Bước 1: Đẩy mã nguồn lên GitHub
```powershell
cd d:\Project
git init
git add .
git commit -m "Initial MultiZalo iOS app"
git branch -M main
git remote add origin https://github.com/<tai-khoan-cua-ban>/MultiZalo.git
git push -u origin main
```

### Bước 2: Tải file `MultiZalo.ipa` từ GitHub Actions
1. Mở repository trên GitHub → chọn tab **Actions**.
2. Chọn workflow **iOS Build & Export IPA** (chạy tự động khi push, hoặc bấm **Run workflow** để chạy thủ công).
3. Chờ workflow chạy xong (tự động chạy unit test `MultiZaloCoreTests` và đóng gói `MultiZalo.ipa`).
4. Kéo xuống mục **Artifacts** → tải **`MultiZalo-ipa`** về máy Windows và giải nén để lấy file `MultiZalo.ipa`.

### Bước 3: Cài `MultiZalo.ipa` lên iPhone bằng Sideloadly / AltStore (trên Windows)
1. Cài **Sideloadly** (hoặc **AltStore / SideStore**) và iTunes (bản tải từ Apple, không phải Microsoft Store) trên Windows.
2. Cắm iPhone vào máy tính bằng cáp USB và bấm **Tin cậy máy tính này** trên iPhone.
3. Kéo thả file `MultiZalo.ipa` vào Sideloadly, nhập Apple ID thường (miễn phí) và bấm **Start** để ký & cài lên iPhone.
4. Trên iPhone, vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn Apple ID của bạn → bấm **Tin cậy**. *(Nếu iOS yêu cầu, bật thêm **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển**).*

*(Lưu ý với Apple ID miễn phí: chứng chỉ sideload có hiệu lực 7 ngày; bạn chỉ cần cắm lại hoặc dùng SideStore/AltStore tự gia hạn mà không mất dữ liệu phiên Zalo đã đăng nhập.)*

---

## Cách 2: Build & chạy trực tiếp trên macOS / Xcode

1. Cài đặt [XcodeGen](https://github.com/yonaskolb/XcodeGen) (nếu chưa có):
   ```bash
   brew install xcodegen
   ```
2. Sinh dự án Xcode từ `project.yml`:
   ```bash
   xcodegen generate
   ```
3. Mở dự án trong Xcode:
   ```bash
   open MultiZalo.xcodeproj
   ```
4. Chọn **iPhone Simulator (iOS 17.0+)** và nhấn `Cmd + R` để chạy.
5. Chạy unit test tầng Core:
   ```bash
   cd Packages/MultiZaloCore
   xcodebuild test -scheme MultiZaloCore -destination 'platform=iOS Simulator,name=iPhone 16,OS=latest' -enableCodeCoverage YES
   ```

## Cấu trúc dự án

- [docs/architecture.md](docs/architecture.md) — Tài liệu thiết kế kiến trúc & quy tắc quản lý bộ nhớ / xóa store an toàn.
- [Packages/MultiZaloCore](Packages/MultiZaloCore) — Swift Package chứa toàn bộ logic cốt lõi (`ProfileStore`, `WebViewPoolManager`, `AppLockManager`, `ZaloWebConfig`) và bộ unit test.
- [MultiZaloApp](MultiZaloApp) — Ứng dụng SwiftUI, lớp `WKWebView` cô lập và các màn hình bảo mật.
- [project.yml](project.yml) — Cấu hình XcodeGen.
- [.github/workflows/ios-ci.yml](.github/workflows/ios-ci.yml) — Workflow CI tự động test, build và xuất `MultiZalo.ipa` trên `macos-15`.
