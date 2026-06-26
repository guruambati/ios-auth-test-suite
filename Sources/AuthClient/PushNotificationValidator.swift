import Foundation

// MARK: - Notification Types

enum NotificationType: String {
    case authChallenge   = "AUTH_CHALLENGE"
    case policyUpdate    = "POLICY_UPDATE"
    case sessionExpiry   = "SESSION_EXPIRY"
    case forceLogout     = "FORCE_LOGOUT"
    case unknown
}

struct PushPayload {
    let type: NotificationType
    let sessionID: String?
    let timestamp: Date?
    let metadata: [String: String]
}

// MARK: - Validation Result

enum PayloadValidationResult {
    case valid(PushPayload)
    case invalid(reason: String)
}

// MARK: - Push Notification Validator

struct PushNotificationValidator {

    private static let requiredKeys: Set<String> = ["type", "session_id", "ts"]
    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    // Parse and validate an APNs userInfo dictionary.
    func validate(userInfo: [AnyHashable: Any]) -> PayloadValidationResult {
        guard let dict = userInfo as? [String: Any] else {
            return .invalid(reason: "Payload must be a string-keyed dictionary")
        }

        // Check required keys
        let missing = Self.requiredKeys.subtracting(dict.keys)
        if !missing.isEmpty {
            return .invalid(reason: "Missing required keys: \(missing.sorted().joined(separator: ", "))")
        }

        // Parse type
        let rawType = dict["type"] as? String ?? ""
        let type = NotificationType(rawValue: rawType) ?? .unknown
        if type == .unknown {
            return .invalid(reason: "Unrecognised notification type: \(rawType)")
        }

        // Parse session ID
        guard let sessionID = dict["session_id"] as? String, !sessionID.isEmpty else {
            return .invalid(reason: "session_id must be a non-empty string")
        }

        // Parse timestamp
        guard let tsString = dict["ts"] as? String,
              let timestamp = Self.isoFormatter.date(from: tsString) else {
            return .invalid(reason: "ts must be a valid ISO-8601 timestamp")
        }

        // Reject stale notifications (older than 5 minutes)
        if Date().timeIntervalSince(timestamp) > 300 {
            return .invalid(reason: "Notification is stale (older than 5 minutes)")
        }

        // Collect optional metadata
        var metadata: [String: String] = [:]
        if let meta = dict["metadata"] as? [String: String] {
            metadata = meta
        }

        return .valid(PushPayload(
            type: type,
            sessionID: sessionID,
            timestamp: timestamp,
            metadata: metadata
        ))
    }
}
