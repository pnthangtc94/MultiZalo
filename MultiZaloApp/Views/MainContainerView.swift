import MultiZaloCore
import SwiftUI
import UIKit

/// Wrapper so `URL` can drive SwiftUI `.sheet(item:)`.
private struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}

/// Root container screen combining top controls, isolated Zalo `WKWebView`,
/// status/error banners, and the bottom one-handed profile switcher.
struct MainContainerView: View {
    let profileStore: ProfileStore
    let webViewPool: WebViewPoolManager
    let lockManager: AppLockManager

    @State private var isShowingManageProfiles = false
    @State private var isShowingAddProfile = false
    @State private var isShowingSettings = false
    @State private var isShowingLoginHelp = false
    @State private var isConfirmingQRReset = false
    @State private var qrKeepAlive = QRBackgroundKeepAliveManager()

    /// Pure read-only lookup so evaluating `body` never mutates `WebViewPoolManager`.
    private var activePooledWebView: PooledWKWebView? {
        guard let activeID = profileStore.activeProfileID else { return nil }
        return webViewPool.existingWebView(for: activeID) as? PooledWKWebView
    }

    private func ensureActiveWebViewLoaded() {
        guard let activeID = profileStore.activeProfileID else { return }
        _ = webViewPool.webView(for: activeID)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            if qrKeepAlive.isActive {
                qrKeepAliveBanner
            }

            if let pageState = activePooledWebView?.state {
                if pageState.isLoading && pageState.estimatedProgress < 1.0 {
                    ProgressView(value: pageState.estimatedProgress)
                        .progressViewStyle(.linear)
                        .tint(profileStore.activeProfile?.color.swiftUIColor ?? .accentColor)
                }

                if let errorMessage = pageState.errorMessage {
                    errorBanner(message: errorMessage)
                }
            }

            ZStack {
                if let pooled = activePooledWebView {
                    IsolatedWebViewHost(webView: pooled.webView)
                } else if profileStore.activeProfileID != nil {
                    ProgressView("Đang khởi tạo phiên Zalo...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.systemBackground))
                } else {
                    emptyStateView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            ProfileSwitcherBar(
                profiles: profileStore.profiles,
                activeProfileID: profileStore.activeProfileID,
                onSelect: { id in
                    profileStore.selectProfile(id: id)
                },
                onManageProfiles: {
                    isShowingManageProfiles = true
                },
                onAddProfile: {
                    isShowingAddProfile = true
                }
            )
        }
        .onAppear {
            ensureActiveWebViewLoaded()
        }
        .onChange(of: profileStore.activeProfileID) { _, _ in
            ensureActiveWebViewLoaded()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            webViewPool.handleMemoryWarning(keeping: profileStore.activeProfileID)
        }
        .sheet(isPresented: $isShowingManageProfiles) {
            ProfileManagementSheet(profileStore: profileStore)
        }
        .sheet(isPresented: $isShowingAddProfile) {
            ProfileEditorView(title: "Thêm tài khoản Zalo") { name, color, icon in
                _ = try? profileStore.addProfile(name: name, color: color, icon: icon)
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsSheetView(
                lockManager: lockManager,
                webViewPool: webViewPool,
                activeProfileID: profileStore.activeProfileID
            )
        }
        .sheet(
            item: Binding<IdentifiableURL?>(
                get: {
                    activePooledWebView?.state.externalURLToOpen.map(IdentifiableURL.init)
                },
                set: { newValue in
                    if newValue == nil {
                        activePooledWebView?.state.externalURLToOpen = nil
                    }
                }
            )
        ) { item in
            SafariSheetView(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(
            item: Binding<IdentifiableURL?>(
                get: {
                    activePooledWebView?.state.downloadedFileURL.map(IdentifiableURL.init)
                },
                set: { newValue in
                    if newValue == nil {
                        activePooledWebView?.state.downloadedFileURL = nil
                    }
                }
            )
        ) { item in
            ShareSheetView(fileURL: item.url)
        }
        .alert("Trợ giúp đăng nhập Zalo", isPresented: $isShowingLoginHelp) {
            Button("Đã hiểu", role: .cancel) {}
        } message: {
            Text("Bạn có thể thử mục ☰ → Đăng nhập với mật khẩu trên trang Zalo. Nếu Zalo yêu cầu mã QR vì lý do bảo mật, hãy dùng camera trong ứng dụng Zalo để quét mã đang hiển thị trên màn hình khác. Cách dùng ảnh QR đã lưu trên cùng iPhone chưa được xác nhận cho luồng này.")
        }
        .confirmationDialog(
            "Đăng nhập lại bằng mã QR?",
            isPresented: $isConfirmingQRReset,
            titleVisibility: .visible
        ) {
            Button("Xóa phiên hiện tại & hiện mã QR mới", role: .destructive) {
                guard let activeID = profileStore.activeProfileID else { return }
                Task {
                    try? await profileStore.resetSessionForQRLogin(profileID: activeID)
                    _ = webViewPool.webView(for: activeID)
                }
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Chỉ đăng xuất tài khoản \"\(profileStore.activeProfile?.sanitizedName ?? "")\" để quét mã QR mới. Các tài khoản Zalo khác vẫn giữ nguyên.")
        }
    }

    @ViewBuilder
    private var topBar: some View {
        let isDesktopMode = activePooledWebView?.state.isDesktopLayout ?? false
        HStack(spacing: 12) {
            if let active = profileStore.activeProfile {
                HStack(spacing: 8) {
                    Circle()
                        .fill(active.color.swiftUIColor)
                        .frame(width: 10, height: 10)
                    Text(active.sanitizedName)
                        .font(.headline)
                        .lineLimit(1)
                }
            } else {
                Text("MultiZalo")
                    .font(.headline)
            }

            Spacer()

            Button {
                activePooledWebView?.toggleLayoutMode()
            } label: {
                Image(systemName: isDesktopMode ? "desktopcomputer" : "iphone")
            }
            .disabled(activePooledWebView == nil)
            .accessibilityLabel("Chuyển giao diện Mobile / PC")
            .accessibilityValue(isDesktopMode ? "PC" : "Điện thoại")

            Button {
                activePooledWebView?.reloadPage()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .disabled(activePooledWebView == nil)
            .accessibilityLabel("Tải lại trang")

            Menu {
                Button {
                    guard let pooled = activePooledWebView else { return }
                    qrKeepAlive.startKeepAlive(durationSeconds: 60)
                    Task {
                        do {
                            try await qrKeepAlive.captureAndSaveQRToPhotos(from: pooled.webView)
                        } catch {
                            pooled.state.errorMessage = error.localizedDescription
                        }
                    }
                } label: {
                    Label("Lưu QR & Giữ nền 60s", systemImage: "qrcode.viewfinder")
                }
                .disabled(activePooledWebView == nil)

                Button("Trợ giúp đăng nhập") {
                    isShowingLoginHelp = true
                }
                Button("Đăng nhập lại bằng mã QR") {
                    isConfirmingQRReset = true
                }
            } label: {
                Image(systemName: qrKeepAlive.isActive ? "qrcode.viewfinder" : "qrcode")
                    .foregroundStyle(qrKeepAlive.isActive ? Color.green : Color.accentColor)
            }
            .disabled(profileStore.activeProfileID == nil)
            .accessibilityLabel("Tùy chọn đăng nhập Zalo")

            Button {
                isShowingSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("Cài đặt")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var qrKeepAliveBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .foregroundStyle(.white)
            Text(qrKeepAlive.statusMessage ?? "Đang giữ phiên QR chạy nền (\(qrKeepAlive.remainingSeconds)s) — hãy mở Zalo quét ảnh ngay!")
                .font(.caption.weight(.medium))
                .foregroundStyle(.white)
                .lineLimit(2)
            Spacer()
            Text("\(qrKeepAlive.remainingSeconds)s")
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(.white.opacity(0.9))
            Button("Dừng") {
                qrKeepAlive.stopKeepAlive()
                qrKeepAlive.clearStatusMessage()
            }
            .font(.caption.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.white.opacity(0.22), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.green.gradient)
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundStyle(.white)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.white)
                .lineLimit(2)
            Spacer()
            Button("Thử lại") {
                activePooledWebView?.reloadPage()
            }
            .font(.footnote.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.white.opacity(0.22), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.red.gradient)
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("Chưa có tài khoản Zalo nào", systemImage: "person.2.slash")
        } description: {
            Text("Thêm tài khoản đầu tiên để bắt đầu đăng nhập Zalo Web độc lập.")
        } actions: {
            Button("Thêm tài khoản Zalo") {
                isShowingAddProfile = true
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
