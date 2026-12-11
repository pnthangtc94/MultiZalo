import Foundation
import LocalAuthentication
import MultiZaloCore

/// Live `LocalAuthentication` implementation supporting Face ID, Touch ID, Optic ID, and device Passcode.
final class LiveBiometricAuthenticator: BiometricAuthenticating, Sendable {
    init() {}

    func availableBiometry() -> BiometryKind {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID:
            return .faceID
        case .touchID:
            return .touchID
        case .opticID:
            return .opticID
        case .none:
            return .none
        @unknown default:
            return .none
        }
    }

    func canEvaluateDeviceOwnerAuthentication() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    func authenticate(reason: String) async -> AuthenticationResult {
        let context = LAContext()
        context.localizedFallbackTitle = "Nhập mật mã"

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: reason
            )
            return success ? .success : .failed("Xác thực không thành công.")
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .systemCancel, .appCancel:
                return .cancelled
            default:
                return .failed(error.localizedDescription)
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
