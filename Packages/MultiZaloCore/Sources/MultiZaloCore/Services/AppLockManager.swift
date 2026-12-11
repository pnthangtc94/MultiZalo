import Foundation
import Observation

/// Manages Face ID / Touch ID / Passcode app lock state and persists the lock preference in Keychain.
@MainActor
@Observable
public final class AppLockManager {
    public static let lockEnabledKeychainKey = "com.multizalo.security.applock.enabled"

    public private(set) var isLockEnabled: Bool
    public private(set) var isLocked: Bool
    public private(set) var lastAuthError: String?

    private let authenticator: any BiometricAuthenticating
    private let keychain: any KeychainStoring

    public init(
        authenticator: any BiometricAuthenticating,
        keychain: any KeychainStoring
    ) {
        self.authenticator = authenticator
        self.keychain = keychain

        let savedEnabled = Self.readBool(from: keychain, key: Self.lockEnabledKeychainKey)
        self.isLockEnabled = savedEnabled
        // Start locked immediately on launch when lock is enabled.
        self.isLocked = savedEnabled
    }

    /// Returns the device's available biometric type (Face ID, Touch ID, Optic ID, or none).
    public var biometryKind: BiometryKind {
        authenticator.availableBiometry()
    }

    /// Whether the device supports biometric or passcode authentication.
    public var canUseDeviceAuthentication: Bool {
        authenticator.canEvaluateDeviceOwnerAuthentication()
    }

    /// Enables or disables App Lock.
    /// Enabling requires a successful device authentication check first so the user cannot lock themselves out.
    @discardableResult
    public func setLockEnabled(_ enabled: Bool) async -> Bool {
        if enabled == isLockEnabled {
            return true
        }

        if enabled {
            guard authenticator.canEvaluateDeviceOwnerAuthentication() else {
                lastAuthError = "Thiết bị chưa bật Face ID, Touch ID hoặc mật mã."
                return false
            }

            let result = await authenticator.authenticate(
                reason: "Xác thực để bật khóa bảo mật MultiZalo"
            )
            switch result {
            case .success:
                saveLockEnabled(true)
                isLocked = false
                lastAuthError = nil
                return true
            case .cancelled:
                lastAuthError = nil
                return false
            case .failed(let message):
                lastAuthError = message
                return false
            }
        } else {
            let result = await authenticator.authenticate(
                reason: "Xác thực để tắt khóa bảo mật MultiZalo"
            )
            switch result {
            case .success:
                saveLockEnabled(false)
                isLocked = false
                lastAuthError = nil
                return true
            case .cancelled:
                lastAuthError = nil
                return false
            case .failed(let message):
                lastAuthError = message
                return false
            }
        }
    }

    /// Locks the app when moving to background if lock is enabled.
    public func lockIfNeeded() {
        if isLockEnabled {
            isLocked = true
        }
    }

    /// Prompts the user to unlock using Face ID / Touch ID / Passcode.
    @discardableResult
    public func unlock() async -> Bool {
        guard isLocked else { return true }

        let result = await authenticator.authenticate(
            reason: "Mở khóa MultiZalo để xem các tài khoản Zalo của bạn"
        )
        switch result {
        case .success:
            isLocked = false
            lastAuthError = nil
            return true
        case .cancelled:
            lastAuthError = nil
            return false
        case .failed(let message):
            lastAuthError = message
            return false
        }
    }

    private func saveLockEnabled(_ enabled: Bool) {
        isLockEnabled = enabled
        let byte: UInt8 = enabled ? 1 : 0
        try? keychain.saveData(Data([byte]), forKey: Self.lockEnabledKeychainKey)
    }

    private static func readBool(from keychain: any KeychainStoring, key: String) -> Bool {
        guard let data = try? keychain.readData(forKey: key),
              let first = data.first else {
            return false
        }
        return first == 1
    }
}
