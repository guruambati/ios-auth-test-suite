import XCTest
@testable import AuthClient

final class VPNStateTests: XCTestCase {

    private var vpn: VPNStateManager!

    override func setUp() {
        super.setUp()
        vpn = VPNStateManager()
    }

    // MARK: - Initial state

    func test_initialState_isDisconnected() {
        XCTAssertEqual(vpn.state, .disconnected)
        XCTAssertFalse(vpn.isTunnelActive)
    }

    // MARK: - Happy path: connect → connected → disconnect

    func test_fullConnectionLifecycle() {
        XCTAssertTrue(vpn.process(event: .connect(server: "vpn.example.com")))
        XCTAssertEqual(vpn.state, .connecting(server: "vpn.example.com"))

        XCTAssertTrue(vpn.process(event: .tunnelEstablished(tunnelIP: "10.8.0.2")))
        XCTAssertEqual(vpn.state, .connected(server: "vpn.example.com", tunnelIP: "10.8.0.2"))
        XCTAssertTrue(vpn.isTunnelActive)

        XCTAssertTrue(vpn.process(event: .disconnect))
        XCTAssertEqual(vpn.state, .disconnecting)

        XCTAssertTrue(vpn.process(event: .tunnelDropped))
        XCTAssertEqual(vpn.state, .disconnected)
        XCTAssertFalse(vpn.isTunnelActive)
    }

    // MARK: - Error paths

    func test_serverError_duringConnect_transitionsToError() {
        vpn.process(event: .connect(server: "vpn.example.com"))
        vpn.process(event: .serverError(code: 403, message: "Authentication rejected"))

        guard case .error(let code, let msg) = vpn.state else {
            return XCTFail("Expected .error, got \(vpn.state)")
        }
        XCTAssertEqual(code, 403)
        XCTAssertEqual(msg, "Authentication rejected")
    }

    func test_unexpectedTunnelDrop_transitionsToError() {
        vpn.process(event: .connect(server: "vpn.example.com"))
        vpn.process(event: .tunnelEstablished(tunnelIP: "10.8.0.5"))
        vpn.process(event: .tunnelDropped) // unexpected — no disconnect requested

        guard case .error(let code, _) = vpn.state else {
            return XCTFail("Expected .error, got \(vpn.state)")
        }
        XCTAssertEqual(code, 1001)
    }

    func test_retryFromError_transitionsToConnecting() {
        vpn.process(event: .connect(server: "vpn.example.com"))
        vpn.process(event: .serverError(code: 503, message: "Server overloaded"))
        XCTAssertTrue(vpn.process(event: .connect(server: "vpn-backup.example.com")))
        XCTAssertEqual(vpn.state, .connecting(server: "vpn-backup.example.com"))
    }

    func test_retryTimeout_fromError_returnToDisconnected() {
        vpn.process(event: .connect(server: "vpn.example.com"))
        vpn.process(event: .serverError(code: 500, message: "Internal server error"))
        vpn.process(event: .retryTimeout)
        XCTAssertEqual(vpn.state, .disconnected)
    }

    // MARK: - Invalid transitions

    func test_invalidEvent_returnsfalse_andPreservesState() {
        // Can't disconnect when already disconnected
        let result = vpn.process(event: .disconnect)
        XCTAssertFalse(result)
        XCTAssertEqual(vpn.state, .disconnected)
    }

    func test_tunnelEstablished_whenDisconnected_isInvalid() {
        let result = vpn.process(event: .tunnelEstablished(tunnelIP: "10.0.0.1"))
        XCTAssertFalse(result)
        XCTAssertEqual(vpn.state, .disconnected)
    }

    // MARK: - State change callbacks

    func test_stateChangeCallback_firedOnEveryTransition() {
        var observed: [VPNState] = []
        vpn.onStateChange = { observed.append($0) }

        vpn.process(event: .connect(server: "vpn.example.com"))
        vpn.process(event: .tunnelEstablished(tunnelIP: "10.8.0.1"))
        vpn.process(event: .disconnect)
        vpn.process(event: .tunnelDropped)

        XCTAssertEqual(observed.count, 4)
        XCTAssertEqual(observed.last, .disconnected)
    }

    func test_invalidEvent_doesNotFireCallback() {
        var callbackCount = 0
        vpn.onStateChange = { _ in callbackCount += 1 }

        vpn.process(event: .disconnect) // invalid from disconnected
        XCTAssertEqual(callbackCount, 0)
    }
}
