import Foundation

/// Represents the available biometric type on the device.
public enum BiometryKind: Sendable, Equatable {
    case none
    case faceID
    case touchID
    case opticID
}

/// Result of an authentication attempt.
public enum AuthenticationResult: Sendable, Equatable {
    case success
    case cancelled
    case failed(String)
}

/// Abstraction over `LocalAuthentication.LAContext`.
public protocol BiometricAuthenticating: Sendable {
    func availableBiometry() -> BiometryKind
    func canEvaluateDeviceOwnerAuthentication() -> Bool
    func authenticate(reason: String) async -> AuthenticationResult
}

/// Abstraction over iOS Keychain storage for security-sensitive settings.
public protocol KeychainStoring: Sendable {
    func readData(forKey key: String) throws -> Data?
    func saveData(_ data: Data, forKey key: String) throws
    func deleteData(forKey key: String) throws
}
