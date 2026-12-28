import Foundation
import XCTest
@testable import ics_calendar_sync

/// All requests use an in-process fixture protocol; no external calendar
/// service, real feed address, or EventKit permission is needed.
final class FeedDiagnosticPrivacyTests: XCTestCase {
    func testFetchDiagnosticsPreserveRequestButNotPrivateAddress() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let logger = Logger(logDirectory: dir)
        logger.level = .debug
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [PrivateFeedFixture.self]
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }

        let fetcher = ICSFetcher(session: session, logger: logger)
        var config = ICSFetcher.FetchConfig()
        config.retryDelay = 0
        config.maxRetries = 2
        config.headers["X-Fixture"] = "unchanged"

        // The fixture returns 200 only for the exact unredacted path, query
        // and header. URL credentials are not needed for the happy path.
        let base = "https://fixture.invalid/"
        let success = try XCTUnwrap(URL(string: base + "success-path-sentinel?token=query-sentinel"))
        let content = try await fetcher.fetch(from: success, config: config)
        XCTAssertTrue(content.contains("BEGIN:VCALENDAR"))

        let notFound = try XCTUnwrap(URL(string: base + "notfound-path-sentinel?token=query-sentinel"))
        do {
            _ = try await fetcher.fetch(from: notFound, config: config)
            XCTFail("Expected HTTP 404")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("HTTP 404"))
            XCTAssertFalse(error.localizedDescription.contains("sentinel"))
        }

        let transport = try XCTUnwrap(URL(string: base + "transport-path-sentinel?token=query-sentinel"))
        do {
            _ = try await fetcher.fetch(from: transport, config: config)
            XCTFail("Expected transport failure")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("network error code -1001"))
            XCTAssertFalse(error.localizedDescription.contains("sentinel"))
            // The propagated error must not carry the underlying NSError
            // or its failing URL, which can reappear in callers' diagnostics.
            XCTAssertFalse(String(reflecting: error).contains("sentinel"))
        }

        let auth = try XCTUnwrap(URL(string: base + "auth-path-sentinel?token=query-sentinel"))
        do {
            _ = try await fetcher.fetch(from: auth, config: config)
            XCTFail("Expected authentication failure")
        } catch ICSError.authenticationRequired {
            // The setup wizard relies on this specific error case.
        }

        let logs = try ["stdout.log", "stderr.log"].map {
            try String(contentsOf: dir.appendingPathComponent($0), encoding: .utf8)
        }.joined()
        XCTAssertTrue(logs.contains("attempt 2/2"))
        XCTAssertTrue(logs.contains("HTTP 404"))
        XCTAssertTrue(logs.contains("network error code -1001"))
        for sentinel in ["path-sentinel", "query-sentinel", "user-sentinel", "password-sentinel", "redirect-sentinel", "fixture.invalid"] {
            XCTAssertFalse(logs.contains(sentinel), "Feed address component leaked into diagnostics")
        }
    }

    func testMalformedSourceConfigurationDoesNotEchoInput() async throws {
        var config = Configuration()
        config.source.url = "invalid-source-path-sentinel?token=query-sentinel"
        do {
            try await ConfigurationManager.shared.validate(config)
            XCTFail("Expected invalid source URL")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("source.url"))
            XCTAssertFalse(error.localizedDescription.contains("sentinel"))
        }
    }
}

private final class PrivateFeedFixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let code: Int
        switch (url.host, url.path, url.query, request.value(forHTTPHeaderField: "X-Fixture")) {
        case ("fixture.invalid", "/success-path-sentinel", "token=query-sentinel", "unchanged"):
            code = 200
        case ("fixture.invalid", "/notfound-path-sentinel", "token=query-sentinel", "unchanged"):
            code = 404
        case ("fixture.invalid", "/auth-path-sentinel", "token=query-sentinel", "unchanged"):
            code = 401
        case ("fixture.invalid", "/transport-path-sentinel", "token=query-sentinel", "unchanged"):
            let redirect = "https://user-sentinel:password-sentinel@fixture.invalid/redirect-sentinel?token=query-sentinel"
            let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [
                NSLocalizedDescriptionKey: "Synthetic failing address: \(redirect)",
                NSURLErrorFailingURLStringErrorKey: redirect
            ])
            client?.urlProtocol(self, didFailWithError: error)
            return
        default:
            code = 400
        }
        let response = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nEND:VCALENDAR\r\n".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
