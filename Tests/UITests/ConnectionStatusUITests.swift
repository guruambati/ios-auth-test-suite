import XCTest

// MARK: - VPN Connection Status UI Tests
// Assumes the app is already authenticated when these tests run.
// Test plan: use a separate scheme or XCTestCase.setUp that bypasses login
// via launch argument --mock-authenticated.

final class ConnectionStatusUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--mock-authenticated"]
        app.launch()
    }

    override func tearDown() {
        app.terminate()
        super.tearDown()
    }

    // MARK: - Element accessors (Page Object pattern)

    private var connectButton: XCUIElement { app.buttons["vpn_connect_button"] }
    private var disconnectButton: XCUIElement { app.buttons["vpn_disconnect_button"] }
    private var statusLabel: XCUIElement { app.staticTexts["vpn_status_label"] }
    private var serverLabel: XCUIElement { app.staticTexts["vpn_server_label"] }
    private var tunnelIPLabel: XCUIElement { app.staticTexts["vpn_tunnel_ip_label"] }
    private var errorBanner: XCUIElement { app.otherElements["vpn_error_banner"] }
    private var retryButton: XCUIElement { app.buttons["vpn_retry_button"] }

    // MARK: - Initial state

    func test_initialState_showsDisconnected() {
        XCTAssertTrue(statusLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(statusLabel.label.lowercased().contains("disconnected"))
        XCTAssertTrue(connectButton.isEnabled)
        XCTAssertFalse(disconnectButton.isEnabled)
    }

    // MARK: - Connect flow

    func test_tapConnect_transitionsStatusToConnecting() {
        connectButton.tap()
        // Status should update to "Connecting" or "Connecting..."
        let predicate = NSPredicate(format: "label CONTAINS[c] 'connect'")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: statusLabel)
        wait(for: [expectation], timeout: 5)
    }

    func test_successfulConnect_showsConnectedStatus() {
        connectButton.tap()

        let predicate = NSPredicate(format: "label CONTAINS[c] 'connected'")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: statusLabel)
        wait(for: [expectation], timeout: 15)

        // Disconnect button should now be enabled
        XCTAssertTrue(disconnectButton.waitForExistence(timeout: 3))
        XCTAssertTrue(disconnectButton.isEnabled)
        XCTAssertFalse(connectButton.isEnabled)
    }

    func test_connectedState_displaysTunnelIP() {
        connectButton.tap()
        XCTAssertTrue(tunnelIPLabel.waitForExistence(timeout: 15))
        // Tunnel IP should be in 10.x.x.x range for the test environment
        XCTAssertTrue(tunnelIPLabel.label.hasPrefix("10."))
    }

    func test_connectedState_displaysServerName() {
        connectButton.tap()
        XCTAssertTrue(serverLabel.waitForExistence(timeout: 15))
        XCTAssertFalse(serverLabel.label.isEmpty)
    }

    // MARK: - Disconnect flow

    func test_tapDisconnect_afterConnect_returnsToDisconnectedState() {
        connectButton.tap()

        // Wait for connected
        let connectedPredicate = NSPredicate(format: "label CONTAINS[c] 'connected'")
        wait(for: [XCTNSPredicateExpectation(predicate: connectedPredicate, object: statusLabel)], timeout: 15)

        disconnectButton.tap()

        // Wait for disconnected
        let disconnectedPredicate = NSPredicate(format: "label CONTAINS[c] 'disconnected'")
        wait(for: [XCTNSPredicateExpectation(predicate: disconnectedPredicate, object: statusLabel)], timeout: 10)

        XCTAssertTrue(connectButton.isEnabled)
        XCTAssertFalse(disconnectButton.isEnabled)
        XCTAssertFalse(tunnelIPLabel.exists)
    }

    // MARK: - Error handling

    func test_connectionError_showsErrorBannerWithRetry() {
        // Launch with a flag that causes the mock backend to simulate failure
        app.terminate()
        app.launchArguments = ["--uitesting", "--mock-authenticated", "--mock-vpn-error"]
        app.launch()

        connectButton.tap()

        XCTAssertTrue(errorBanner.waitForExistence(timeout: 10))
        XCTAssertTrue(retryButton.exists)
        XCTAssertTrue(retryButton.isEnabled)
    }

    func test_retryAfterError_attemptsReconnect() {
        app.terminate()
        app.launchArguments = ["--uitesting", "--mock-authenticated", "--mock-vpn-error"]
        app.launch()

        connectButton.tap()
        XCTAssertTrue(retryButton.waitForExistence(timeout: 10))
        retryButton.tap()

        let predicate = NSPredicate(format: "label CONTAINS[c] 'connect'")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: statusLabel)
        wait(for: [expectation], timeout: 5)
    }

    // MARK: - Accessibility

    func test_connectButton_hasAccessibilityLabel() {
        XCTAssertFalse(connectButton.label.isEmpty)
    }

    func test_statusLabel_isAccessible() {
        XCTAssertTrue(statusLabel.isHittable || statusLabel.exists)
        XCTAssertFalse(statusLabel.label.isEmpty)
    }
}
