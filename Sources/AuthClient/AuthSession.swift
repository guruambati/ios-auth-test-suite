import Foundation

// MARK: - Session State

enum AuthState: Equatable {
    case unauthenticated
    case authenticating
    case authenticated(token: String, expiresAt: Date)
    case expired
    case failed(reason: String)
}

// MARK: - Auth Session

final class AuthSession {

    private(set) var state: AuthState = .unauthenticated
    private let clock: () -> Date

    init(clock: @escaping () -> Date = Date.init) {
        self.clock = clock
    }

    // Attempt to authenticate with the given credentials.
    // Returns true if the session transitioned to .authenticated.
    @discardableResult
    func authenticate(username: String, password: String) -> Bool {
        guard !username.isEmpty, !password.isEmpty else {
            state = .failed(reason: "Credentials must not be empty")
            return false
        }
        state = .authenticating

        // Simulate token issuance (replace with real URLSession call in production)
        let token = generateToken(for: username)
        let expiry = clock().addingTimeInterval(3600) // 1 hour
        state = .authenticated(token: token, expiresAt: expiry)
        return true
    }

    // Check whether the current session is still valid.
    var isValid: Bool {
        guard case .authenticated(_, let expiresAt) = state else { return false }
        return clock() < expiresAt
    }

    // Invalidate the session explicitly (user logout or server-side revocation).
    func invalidate() {
        state = .unauthenticated
    }

    // Mark the session as expired (called by background refresh when TTL elapses).
    func markExpired() {
        guard case .authenticated = state else { return }
        state = .expired
    }

    // MARK: Private

    private func generateToken(for username: String) -> String {
        // Deterministic stub for testing — real implementation uses server response
        let base = "\(username)-\(Int(clock().timeIntervalSince1970))"
        return Data(base.utf8).base64EncodedString()
    }
}
