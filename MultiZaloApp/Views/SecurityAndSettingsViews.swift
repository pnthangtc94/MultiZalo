import MultiZaloCore
import SwiftUI

/// Full-screen Face ID / Touch ID / Passcode lock overlay.
struct AppLockOverlayView: View {
    let lockManager: AppLockManager

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Image(systemName: biometryIconName)
                    .font(.system(size: 56))
                    .foregroundStyle(Color.accentColor)

                VStack(spacing: 8) {
                    Text("MultiZalo đang được khóa")
                        .font(.title2.bold())

                    Text("Xác thực để truy cập các phiên Zalo cá nhân của bạn.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                if let error = lockManager.lastAuthError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                Button {
                    Task {
                        await lockManager.unlock()
                    }
                } label: {
                    Label("Mở khóa ngay", systemImage: biometryIconName)
                        .font(.headline)
                        .frame(maxWidth: 240)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .task {
            await lockManager.unlock()
        }
    }

    private var biometryIconName: String {
        switch lockManager.biometryKind {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        case .none: return "lock.fill"
        }
    }
}

/// Privacy blur overlay displayed when the app enters inactive/background state (App Switcher).
struct PrivacyBlurOverlayView: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.secondary)
                Text("MultiZalo")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Settings sheet for security lock, WebView memory pool management, and privacy info.
struct SettingsSheetView: View {
    @Environment(\.dismiss) private var dismiss

    let lockManager: AppLockManager
    let webViewPool: WebViewPoolManager
    let activeProfileID: UUID?

    @State private var maxPoolSize: Int
    @State private var statusNotice: String?

    init(
        lockManager: AppLockManager,
        webViewPool: WebViewPoolManager,
        activeProfileID: UUID?
    ) {
        self.lockManager = lockManager
        self.webViewPool = webViewPool
        self.activeProfileID = activeProfileID
        _maxPoolSize = State(initialValue: webViewPool.maxActiveWebViews)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Bảo mật") {
                    Toggle(
                        isOn: Binding(
                            get: { lockManager.isLockEnabled },
                            set: { newValue in
                                Task {
                                    await lockManager.setLockEnabled(newValue)
                                }
                            }
                        )
                    ) {
                        Label("Khóa ứng dụng bằng Face ID / Mật mã", systemImage: "faceid")
                    }
                    .disabled(!lockManager.canUseDeviceAuthentication)

                    if let error = lockManager.lastAuthError {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Stepper(
                        "Số tab giữ sống tối đa: \(maxPoolSize)",
                        value: $maxPoolSize,
                        in: 2...8
                    )
                    .onChange(of: maxPoolSize) { _, newValue in
                        webViewPool.maxActiveWebViews = newValue
                    }

                    HStack {
                        Text("Đang chạy trong RAM")
                        Spacer()
                        Text("\(webViewPool.activeCount) phiên")
                            .foregroundStyle(.secondary)
                    }

                    Button("Giải phóng bộ nhớ các tab nền") {
                        webViewPool.handleMemoryWarning(keeping: activeProfileID)
                        statusNotice = "Đã giải phóng các tab nền. Phiên đăng nhập vẫn được lưu an toàn."
                    }

                    if let statusNotice {
                        Text(statusNotice)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Quản lý bộ nhớ")
                } footer: {
                    Text("Khi giải phóng tab nền, phiên Zalo vẫn được giữ nguyên trong WKWebsiteDataStore riêng trên máy.")
                }

                Section("Quyền riêng tư") {
                    Label(
                        "Toàn bộ cookie và tin nhắn chỉ lưu cục bộ trên iPhone. Không gửi dữ liệu tới máy chủ bên thứ ba.",
                        systemImage: "checkmark.shield.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
        }
    }
}
