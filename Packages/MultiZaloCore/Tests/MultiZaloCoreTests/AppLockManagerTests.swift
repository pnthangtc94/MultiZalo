import XCTest
@testable import MultiZaloCore

@MainActor
final class AppLockManagerTests: XCTestCase {
    func testStartsUnlockedWhenDisabledInKeychain() {
        let auth = MockBiometricAuthenticator()
        let keychain = InMemoryKeychainStore()

        let manager = AppLockManager(authenticator: auth, keychain: keychain)

        XCTAssertFalse(manager.isLockEnabled)
        XCTAssertFalse(manager.isLocked)
    }

    func testStartsLockedOnRelaunchWhenEnabledInKeychain() throws {
        let auth = MockBiometricAuthenticator()
        let keychain = InMemoryKeychainStore()
        try keychain.saveData(Data([1]), forKey: AppLockManager.lockEnabledKeychainKey)

        let manager = AppLockManager(authenticator: auth, keychain: keychain)

        XCTAssertTrue(manager.isLockEnabled)
        XCTAssertTrue(manager.isLocked)
    }

    func testEnableLockRequiresSuccessfulAuthentication() async {
        let auth = MockBiometricAuthenticator()
        auth.nextResult = .success
        let keychain = InMemoryKeychainStore()
        let manager = AppLockManager(authenticator: auth, keychain: keychain)

        let enabled = await manager.setLockEnabled(true)

        XCTAssertTrue(enabled)
        XCTAssertTrue(manager.isLockEnabled)
        XCTAssertFalse(manager.isLocked)
        XCTAssertEqual(auth.authenticateCallCount, 1)
    }

    func testEnableLockFailsWhenDeviceHasNoPasscodeOrBiometry() async {
        let auth = MockBiometricAuthenticator()
        auth.canEvaluate = false
        let keychain = InMemoryKeychainStore()
        let manager = AppLockManager(authenticator: auth, keychain: keychain)

        let enabled = await manager.setLockEnabled(true)

        XCTAssertFalse(enabled)
        XCTAssertFalse(manager.isLockEnabled)
        XCTAssertNotNil(manager.lastAuthError)
    }

    func testLockIfNeededAndUnlockFlow() async {
        let auth = MockBiometricAuthenticator()
        let keychain = InMemoryKeychainStore()
        let manager = AppLockManager(authenticator: auth, keychain: keychain)

        _ = await manager.setLockEnabled(true)
        manager.lockIfNeeded()
        XCTAssertTrue(manager.isLocked)

        auth.nextResult = .cancelled
        let cancelledResult = await manager.unlock()
        XCTAssertFalse(cancelledResult)
        XCTAssertTrue(manager.isLocked)

        auth.nextResult = .success
        let unlockedResult = await manager.unlock()
        XCTAssertTrue(unlockedResult)
        XCTAssertFalse(manager.isLocked)
    }
}
