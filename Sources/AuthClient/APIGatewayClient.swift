import Foundation

// MARK: - API Errors

enum APIError: Error, Equatable {
    case invalidResponse
    case unauthorized
    case serverError(statusCode: Int)
    case contractViolation(field: String, reason: String)
    case networkFailure(underlying: String)
}

// MARK: - API Response Models

struct UserPermissionsResponse: Decodable {
    let userID: String
    let roles: [String]
    let permissions: [String]
    let issuedAt: String

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case roles, permissions
        case issuedAt = "issued_at"
    }
}

struct EntitlementsResponse: Decodable {
    let userID: String
    let products: [String]
    let licenseType: String
    let expiresAt: String

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case products
        case licenseType = "license_type"
        case expiresAt = "expires_at"
    }
}

// MARK: - API Gateway Client

final class APIGatewayClient {

    private let session: URLSession
    private let baseURL: URL
    private var authToken: String?

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func setAuthToken(_ token: String) {
        self.authToken = token
    }

    // GET /api/v1/users/{userID}/permissions
    func getUserPermissions(userID: String) async throws -> UserPermissionsResponse {
        let url = baseURL.appendingPathComponent("api/v1/users/\(userID)/permissions")
        let data = try await performRequest(url: url)
        return try validateAndDecode(UserPermissionsResponse.self, from: data,
                                     requiredFields: ["user_id", "roles", "permissions", "issued_at"])
    }

    // GET /api/v1/users/{userID}/entitlements
    func getEntitlements(userID: String) async throws -> EntitlementsResponse {
        let url = baseURL.appendingPathComponent("api/v1/users/\(userID)/entitlements")
        let data = try await performRequest(url: url)
        return try validateAndDecode(EntitlementsResponse.self, from: data,
                                     requiredFields: ["user_id", "products", "license_type", "expires_at"])
    }

    // POST /api/v1/users/{userID}/accept-agreement
    func acceptAgreement(userID: String, agreementID: String) async throws {
        let url = baseURL.appendingPathComponent("api/v1/users/\(userID)/accept-agreement")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["agreement_id": agreementID])
        _ = try await performRequest(request: request, expectingStatus: 204)
    }

    // MARK: Private

    private func performRequest(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        if let token = authToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return try await performRequest(request: request, expectingStatus: 200)
    }

    private func performRequest(request: URLRequest, expectingStatus: Int) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        switch http.statusCode {
        case expectingStatus:
            return data
        case 401:
            throw APIError.unauthorized
        default:
            throw APIError.serverError(statusCode: http.statusCode)
        }
    }

    private func validateAndDecode<T: Decodable>(_ type: T.Type,
                                                  from data: Data,
                                                  requiredFields: [String]) throws -> T {
        // Verify required fields exist in raw JSON before decoding
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw APIError.contractViolation(field: "root", reason: "Response is not a JSON object")
        }
        for field in requiredFields {
            if json[field] == nil {
                throw APIError.contractViolation(field: field, reason: "Required field missing from response")
            }
        }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw APIError.contractViolation(field: "schema", reason: "Decoding failed: \(error.localizedDescription)")
        }
    }
}
