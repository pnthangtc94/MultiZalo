import MultiZaloCore
import SwiftUI
import UIKit

/// Requests a short iOS background execution window (~25-30s) when the user temporarily
/// switches to the official Zalo app on the same iPhone to scan a QR login screenshot,
/// keeping the WebView QR session alive instead of letting iOS suspend the socket immediately.
@MainActor
final class BackgroundTaskKeeper {
    private var taskID: UIBackgroundTaskIdentifier = .invalid

    func begin() {
        end()
        taskID = UIApplication.shared.beginBackgroundTask(withName: "MultiZaloQRKeepAlive") { [weak self] in
            Task { @MainActor in
                self?.end()
            }
        }
    }

    func end() {
        guard taskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(taskID)
        taskID = .invalid
    }
}

@main
struct MultiZaloApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @State private var webViewPool: WebViewPoolManager
    @State private var profileStore: ProfileStore
    @State private var lockManager: AppLockManager
    private let backgroundKeeper = BackgroundTaskKeeper()

    init() {
        let factory = ZaloWebViewFactory()
        let pool = WebViewPoolManager(factory: factory)
        let persistence = UserDefaultsProfilePersistence()
        let dataStoreManager = LiveWebsiteDataStoreManager()
        let store = ProfileStore(
            persistence: persistence,
            dataStoreManager: dataStoreManager,
            webViewPool: pool
        )
        let lock = AppLockManager(
            authenticator: LiveBiometricAuthenticator(),
            keychain: KeychainStore()
        )

        _webViewPool = State(initialValue: pool)
        _profileStore = State(initialValue: store)
        _lockManager = State(initialValue: lock)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                MainContainerView(
                    profileStore: profileStore,
                    webViewPool: webViewPool,
                    lockManager: lockManager
                )

                if scenePhase != .active && !lockManager.isLocked {
                    PrivacyBlurOverlayView()
                        .transition(.opacity)
                }

                if lockManager.isLocked {
                    AppLockOverlayView(lockManager: lockManager)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: lockManager.isLocked)
            .animation(.easeInOut(duration: 0.15), value: scenePhase)
            .onChange(of: scenePhase) { _, newPhase in
                switch newPhase {
                case .background:
                    backgroundKeeper.begin()
                    lockManager.lockIfNeeded()
                case .active:
                    backgroundKeeper.end()
                case .inactive:
                    break
                @unknown default:
                    break
                }
            }
        }
    }
}
