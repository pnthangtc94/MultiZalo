import MultiZaloCore
import SwiftUI

@main
struct MultiZaloApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @State private var webViewPool: WebViewPoolManager
    @State private var profileStore: ProfileStore
    @State private var lockManager: AppLockManager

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
                if newPhase == .background {
                    lockManager.lockIfNeeded()
                }
            }
        }
    }
}
