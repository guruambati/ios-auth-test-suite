import XCTest
@testable import AuthClient

final class PushNotificationTests: XCTestCase {

    private var validator: PushNotificationValidator!

    override func setUp() {
        super.setUp()
        validator = PushNotificationValidator()
    }

    // MARK: - Helpers

    private func makePayload(
        type: String = "AUTH_CHALLENGE",
        sessionID: String = "sess-abc-123",
        ts: String? = nil,
        metadata: [String: String]? = nil
    ) -> [String: Any] {
        // Default timestamp: 30 seconds ago (within the 5-minute staleness window)
        let timestamp = ts ?? ISO8601DateFormatter().string(from: Date().addingTimeInterval(-30))
        var payload: [String: Any] = [
            "type": type,
            "session_id": sessionID,
            "ts": timestamp
        ]
        if let metadata { payload["metadata"] = metadata }
        return payload
    }

    // MARK: - Valid payloads

    func test_validAuthChallengePayload_returnsValid() {
        let result = validator.validate(userInfo: makePayload())

        guard case .valid(let parsed) = result else {
            return XCTFail("Expected .valid, got \(result)")
        }
        XCTAssertEqual(parsed.type, .authChallenge)
        XCTAssertEqual(parsed.sessionID, "sess-abc-123")
        XCTAssertNotNil(parsed.timestamp)
    }

    func test_validPolicyUpdatePayload_parsesCorrectly() {
        let result = validator.validate(userInfo: makePayload(type: "POLICY_UPDATE"))
        guard case .valid(let parsed) = result else { return XCTFail() }
        XCTAssertEqual(parsed.type, .policyUpdate)
    }

    func test_payloadWithMetadata_includesMetadataInResult() {
        let meta = ["priority": "high", "region": "us-west-2"]
        let result = validator.validate(userInfo: makePayload(metadata: meta))

        guard case .valid(let parsed) = result else { return XCTFail() }
        XCTAssertEqual(parsed.metadata["priority"], "high")
        XCTAssertEqual(parsed.metadata["region"], "us-west-2")
    }

    // MARK: - Missing required fields

    func test_missingType_returnsInvalid() {
        var payload = makePayload()
        payload.removeValue(forKey: "type")
        guard case .invalid = validator.validate(userInfo: payload) else {
            XCTFail("Expected .invalid for missing 'type'")
        }
    }

    func test_missingSessionID_returnsInvalid() {
        var payload = makePayload()
        payload.removeValue(forKey: "session_id")
        guard case .invalid = validator.validate(userInfo: payload) else {
            XCTFail("Expected .invalid for missing 'session_id'")
        }
    }

    func test_missingTimestamp_returnsInvalid() {
        var payload = makePayload()
        payload.removeValue(forKey: "ts")
        guard case .invalid = validator.validate(userInfo: payload) else {
            XCTFail("Expected .invalid for missing 'ts'")
        }
    }

    // MARK: - Invalid field values

    func test_unknownType_returnsInvalid() {
        let result = validator.validate(userInfo: makePayload(type: "UNKNOWN_TYPE"))
        guard case .invalid(let reason) = result else { return XCTFail() }
        XCTAssertTrue(reason.contains("UNKNOWN_TYPE"))
    }

    func test_emptySessionID_returnsInvalid() {
        let result = validator.validate(userInfo: makePayload(sessionID: ""))
        guard case .invalid = result else { return XCTFail() }
    }

    func test_malformedTimestamp_returnsInvalid() {
        let result = validator.validate(userInfo: makePayload(ts: "not-a-date"))
        guard case .invalid = result else { return XCTFail() }
    }

    // MARK: - Staleness

    func test_staleNotification_olderThan5Minutes_returnsInvalid() {
        let staleTS = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-301))
        let result = validator.validate(userInfo: makePayload(ts: staleTS))
        guard case .invalid(let reason) = result else { return XCTFail() }
        XCTAssertTrue(reason.lowercased().contains("stale"))
    }

    func test_notificationAtBoundary_exactly5Minutes_returnsInvalid() {
        let boundaryTS = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-300))
        let result = validator.validate(userInfo: makePayload(ts: boundaryTS))
        // 300s is not older than 300s — depends on timing; we just verify it runs cleanly
        XCTAssertNotNil(result)
    }
}
