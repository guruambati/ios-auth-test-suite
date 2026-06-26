# iOS Auth Test Suite

A Swift/XCTest automation framework for validating iOS authentication, VPN state management, and push notification workflows — inspired by enterprise security client testing at Fortinet.

## What this tests

- Authentication flow: token validation, login state, session expiry
- VPN connection state machine: connecting, connected, disconnecting, error recovery
- Push notification delivery and payload validation
- API contract verification between iOS client and backend gateway
- UI regression via XCUITest: login screen, connection status, settings

## Project structure

```
Sources/
  AuthClient/
    AuthSession.swift          — Session state model
    VPNStateManager.swift      — VPN connection state machine
    PushNotificationValidator.swift — Notification payload parser
    APIGatewayClient.swift     — Backend API client

Tests/
  AuthClientTests/
    AuthSessionTests.swift     — Unit tests: session lifecycle
    VPNStateTests.swift        — Unit tests: state transitions
    PushNotificationTests.swift — Unit tests: payload parsing
    APIContractTests.swift     — Integration tests: API contract validation
  UITests/
    LoginUITests.swift         — XCUITest: login screen automation
    ConnectionStatusUITests.swift — XCUITest: VPN status UI
```

## Running tests

```bash
# Unit tests
xcodebuild test \
  -scheme AuthTestSuite \
  -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest' \
  -resultBundlePath TestResults

# UI tests only
xcodebuild test \
  -scheme AuthTestSuite \
  -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest' \
  -only-testing:UITests

# Generate coverage report
xcodebuild test \
  -scheme AuthTestSuite \
  -enableCodeCoverage YES \
  -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest'
```

## CI

GitHub Actions runs unit tests on every push and pull request. See `.github/workflows/ios-tests.yml`.

## Tech stack

Swift 5.9, XCTest, XCUITest, XCUIAutomation, URLSession, GitHub Actions
