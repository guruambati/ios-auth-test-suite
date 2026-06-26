import XCTest

// MARK: - Login Screen UI Tests
// Uses XCUIApplication and XCUIAutomation to drive the login UI end-to-end.
// Accessibility identifiers are defined in the app source (not shown here).

final class LoginUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset-keychain"]
        app.launch()
    }

    override func tearDown() {
        app.terminate()
        super.tearDown()
    }

    // MARK: - Element accessors (Page Object pattern)

    private var usernameField: XCUIElement { app.textFields["login_username_field"] }
    private var passwordField: XCUIElement { app.secureTextFields["login_password_field"] }
    private var loginButton: XCUIElement { app.buttons["login_submit_button"] }
    private var errorLabel: XCUIElement { app.staticTexts["login_error_label"] }
    private var spinner: XCUIElement { app.activityIndicators["login_spinner"] }
    private var homeScreen: XCUIElement { app.otherElements["home_screen_container"] }
    private var connectionStatusLabel: XCUIElement { app.staticTexts["connection_status_label"] }

    // MARK: - Helpers

    private func enterCredentials(username: String, password: String) {
        usernameField.tap()
        usernameField.typeText(username)
        passwordField.tap()
        passwordField.typeText(password)
    }

    // MARK: - Screen presence

    func test_loginScreen_isDisplayedOnLaunch() {
        XCTAssertTrue(usernameField.waitForExistence(timeout: 5))
        XCTAssertTrue(passwordField.exists)
        XCTAssertTrue(loginButton.exists)
    }

    func test_loginButton_isDisabled_whenFieldsAreEmpty() {
        XCTAssertFalse(loginButton.isEnabled)
    }

    func test_loginButton_isEnabled_whenBothFieldsHaveInput() {
        enterCredentials(username: "alice", password: "pass")
        XCTAssertTrue(loginButton.isEnabled)
    }

    // MARK: - Successful login flow

    func test_login_withValidCredentials_navigatesToHomeScreen() {
        enterCredentials(username: "testuser@example.com", password: "ValidPass123!")
        loginButton.tap()

        // Spinner should appear during authentication
        XCTAssertTrue(spinner.waitForExistence(timeout: 2))

        // Home screen should appear after authentication completes
        XCTAssertTrue(homeScreen.waitForExistence(timeout: 10))
        XCTAssertFalse(usernameField.exists)
    }

    // MARK: - Failed login flow

    func test_login_withInvalidCredentials_showsErrorMessage() {
        enterCredentials(username: "baduser", password: "wrongpass")
        loginButton.tap()

        XCTAssertTrue(errorLabel.waitForExistence(timeout: 10))
        XCTAssertFalse(errorLabel.label.isEmpty)
    }

    func test_login_withEmptyUsername_showsValidationError() {
        passwordField.tap()
        passwordField.typeText("somepassword")
        loginButton.tap()
        XCTAssertTrue(errorLabel.waitForExistence(timeout: 5))
    }

    // MARK: - Session state after login

    func test_loginSuccess_displaysAuthenticatedConnectionStatus() {
        enterCredentials(username: "testuser@example.com", password: "ValidPass123!")
        loginButton.tap()

        XCTAssertTrue(homeScreen.waitForExistence(timeout: 10))
        XCTAssertTrue(connectionStatusLabel.waitForExistence(timeout: 5))
        // Connection status should reflect authenticated, not connected-to-VPN yet
        XCTAssertNotEqual(connectionStatusLabel.label.lowercased(), "connected")
    }

    // MARK: - Accessibility

    func test_loginFields_haveAccessibilityLabels() {
        XCTAssertFalse(usernameField.label.isEmpty)
        XCTAssertFalse(passwordField.label.isEmpty)
        XCTAssertFalse(loginButton.label.isEmpty)
    }

    // MARK: - Keyboard and focus

    func test_returnKey_onUsernameField_movesFocusToPassword() {
        usernameField.tap()
        usernameField.typeText("alice\n") // \n triggers return key
        XCTAssertTrue(passwordField.hasFocus || passwordField.isSelected)
    }

    func test_passwordField_isSecureTextEntry() {
        // Secure text fields appear as XCUIElementType.secureTextField
        XCTAssertEqual(passwordField.elementType, .secureTextField)
    }
}
