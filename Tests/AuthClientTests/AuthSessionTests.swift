import XCTest
@testable import AuthClient

final class AuthSessionTests: XCTestCase {

    // MARK: - Helpers

    private var fixedNow: Date!
    private var session: AuthSession!

    override func setUp() {
        super.setUp()
        fixedNow = Date(timeIntervalSince1970: 1_700_000_000)
        session = AuthSession(clock: { self.fixedNow })
    }

    // MARK: - Initial state

    func test_initialState_isUnauthenticated() {
        XCTAssertEqual(session.state, .unauthenticated)
        XCTAssertFalse(session.isValid)
    }

    // MARK: - Successful authentication

    func test_authenticate_withValidCredentials_transitionsToAuthenticated() {
        let result = session.authenticate(username: "alice", password: "s3cret")

        XCTAssertTrue(result)
        guard case .authenticated(let token, let expiresAt) = session.state else {
            return XCTFail("Expected .authenticated, got \(session.state)")
        }
        XCTAssertFalse(token.isEmpty)
        XCTAssertEqual(expiresAt, fixedNow.addingTimeInterval(3600))
    }

    func test_authenticate_sessionIsValid_beforeExpiry() {
        session.authenticate(username: "alice", password: "s3cret")
        XCTAssertTrue(session.isValid)
    }

    func test_authenticate_sessionIsInvalid_afterExpiry() {
        session.authenticate(username: "alice", password: "s3cret")
        fixedNow = fixedNow.addingTimeInterval(3601) // advance past TTL
        XCTAssertFalse(session.isValid)
    }

    // MARK: - Failed authentication

    func test_authenticate_withEmptyUsername_fails() {
        let result = session.authenticate(username: "", password: "s3cret")

        XCTAssertFalse(result)
        guard case .failed(let reason) = session.state else {
            return XCTFail("Expected .failed, got \(session.state)")
        }
        XCTAssertFalse(reason.isEmpty)
    }

    func test_authenticate_withEmptyPassword_fails() {
        let result = session.authenticate(username: "alice", password: "")
        XCTAssertFalse(result)
    }

    // MARK: - Session lifecycle

    func test_invalidate_clearsAuthenticatedState() {
        session.authenticate(username: "alice", password: "s3cret")
        session.invalidate()
        XCTAssertEqual(session.state, .unauthenticated)
        XCTAssertFalse(session.isValid)
    }

    func test_markExpired_transitionsFromAuthenticated() {
        session.authenticate(username: "alice", password: "s3cret")
        session.markExpired()
        XCTAssertEqual(session.state, .expired)
        XCTAssertFalse(session.isValid)
    }

    func test_markExpired_hasNoEffect_whenUnauthenticated() {
        session.markExpired()
        XCTAssertEqual(session.state, .unauthenticated)
    }

    // MARK: - Token determinism

    func test_authenticate_sameInputs_producesDifferentTokens_atDifferentTimes() {
        session.authenticate(username: "alice", password: "s3cret")
        guard case .authenticated(let token1, _) = session.state else { return XCTFail() }

        fixedNow = fixedNow.addingTimeInterval(60)
        session.authenticate(username: "alice", password: "s3cret")
        guard case .authenticated(let token2, _) = session.state else { return XCTFail() }

        XCTAssertNotEqual(token1, token2)
    }
}
