import Foundation
import LocalAuthentication

/// Face ID / Touch ID gate. The app locks on launch and when backgrounded.
/// No fallback password is stored by Leftledger — device passcode is the
/// only fallback, handled by the system LAContext itself.
@MainActor
final class BiometricAuthService: ObservableObject {
    @Published var isUnlocked = false
    @Published var biometryType: String = "Face ID"
    @Published var lastError: String?

    func biometryAvailable() -> Bool {
        let ctx = LAContext()
        var err: NSError?
        return ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
    }

    func refreshBiometryType() {
        let ctx = LAContext()
        var err: NSError?
        if ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) {
            biometryType = ctx.biometryType == .faceID ? "Face ID" : ctx.biometryType == .touchID ? "Touch ID" : "Biometrics"
        } else {
            biometryType = "device passcode"
        }
    }

    func authenticate(reason: String = "Unlock Leftledger") async -> Bool {
        let ctx = LAContext()
        ctx.localizedCancelTitle = "Cancel"
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) else {
            // Device without biometrics: fall back to device passcode, never a Leftledger password.
            return await authenticateWithPasscode()
        }
        do {
            let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
            isUnlocked = ok
            if ok { lastError = nil }
            return ok
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private func authenticateWithPasscode() async -> Bool {
        let ctx = LAContext()
        do {
            let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Leftledger with device passcode")
            isUnlocked = ok
            if ok { lastError = nil }
            return ok
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func lock() { isUnlocked = false }
}
