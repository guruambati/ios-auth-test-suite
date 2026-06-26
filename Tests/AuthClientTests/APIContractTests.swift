import XCTest
@testable import AuthClient

// MARK: - Mock URLProtocol

final class MockURLProtocol: URLProtocol {

    static var handler: ((URLRequest) -> (Data?, HTTPURLResponse?, Error?))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = MockURLProtocol.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        let (data, response, error) = handler(request)
        if let error {
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            if let response { client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed) }
            if let data { client?.urlProtocol(self, didLoad: data) }
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}

// MARK: - Test Setup

final class APIContractTests: XCTestCase {

    private var client: APIGatewayClient!
    private let baseURL = URL(string: "https://api.test.example.com")!

    override func setUp() {
        super.setUp()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: config)
        client = APIGatewayClient(baseURL: baseURL, session: session)
        client.setAuthToken("test-bearer-token")
    }

    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func stub(json: [String: Any], status: Int = 200) {
        MockURLProtocol.handler = { request in
            let data = try? JSONSerialization.data(withJSONObject: json)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )
            return (data, response, nil)
        }
    }

    // MARK: - GetUserPermissions

    func test_getUserPermissions_validResponse_decodesCorrectly() async throws {
        stub(json: [
            "user_id": "u-001",
            "roles": ["admin", "vpn_user"],
            "permissions": ["vpn:connect", "policy:read"],
            "issued_at": "2024-01-01T00:00:00Z"
        ])

        let result = try await client.getUserPermissions(userID: "u-001")
        XCTAssertEqual(result.userID, "u-001")
        XCTAssertTrue(result.roles.contains("admin"))
        XCTAssertTrue(result.permissions.contains("vpn:connect"))
    }

    func test_getUserPermissions_missingRequiredField_throwsContractViolation() async {
        stub(json: [
            "user_id": "u-001",
            "roles": ["admin"]
            // missing "permissions" and "issued_at"
        ])

        do {
            _ = try await client.getUserPermissions(userID: "u-001")
            XCTFail("Expected contract violation error")
        } catch APIError.contractViolation(let field, _) {
            XCTAssertFalse(field.isEmpty)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    func test_getUserPermissions_unauthorizedResponse_throwsUnauthorized() async {
        stub(json: ["error": "unauthorized"], status: 401)

        do {
            _ = try await client.getUserPermissions(userID: "u-001")
            XCTFail("Expected .unauthorized error")
        } catch APIError.unauthorized {
            // correct
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - GetEntitlements

    func test_getEntitlements_validResponse_decodesProductList() async throws {
        stub(json: [
            "user_id": "u-002",
            "products": ["forticlient", "fortisase"],
            "license_type": "enterprise",
            "expires_at": "2025-12-31T23:59:59Z"
        ])

        let result = try await client.getEntitlements(userID: "u-002")
        XCTAssertEqual(result.licenseType, "enterprise")
        XCTAssertEqual(result.products.count, 2)
        XCTAssertTrue(result.products.contains("forticlient"))
    }

    func test_getEntitlements_serverError_throwsServerError() async {
        stub(json: ["error": "internal server error"], status: 500)

        do {
            _ = try await client.getEntitlements(userID: "u-003")
            XCTFail("Expected server error")
        } catch APIError.serverError(let code) {
            XCTAssertEqual(code, 500)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - AcceptAgreement

    func test_acceptAgreement_204Response_succeeds() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 204,
                httpVersion: nil,
                headerFields: nil
            )
            return (nil, response, nil)
        }
        // Should not throw
        try await client.acceptAgreement(userID: "u-001", agreementID: "tos-v3")
    }

    func test_acceptAgreement_sendsBearerToken() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.handler = { request in
            capturedRequest = request
            let response = HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: nil, headerFields: nil)
            return (nil, response, nil)
        }
        try await client.acceptAgreement(userID: "u-001", agreementID: "tos-v3")
        XCTAssertEqual(capturedRequest?.value(forHTTPHeaderField: "Authorization"), "Bearer test-bearer-token")
    }
}
