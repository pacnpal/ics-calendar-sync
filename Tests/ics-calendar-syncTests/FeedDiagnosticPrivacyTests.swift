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
        let runID = UUID().uuidString
        config.headers["X-Fixture-Run"] = runID
        defer { PrivateFeedFixture.counts.remove(runID: runID) }

        // The fixture returns 200 only for the exact unredacted path, query
        // and header. URL credentials are not needed for the happy path.
        let base = "https://fixture.invalid/"
        let success = try XCTUnwrap(URL(string: base + "success-path-sentinel?token=query-sentinel"))
        let content = try await fetcher.fetch(from: success, config: config)
        XCTAssertTrue(content.contains("BEGIN:VCALENDAR"))
        XCTAssertEqual(PrivateFeedFixture.counts.count(runID: runID, category: .success), 1)

        let notFound = try XCTUnwrap(URL(string: base + "notfound-path-sentinel?token=query-sentinel"))
        do {
            _ = try await fetcher.fetch(from: notFound, config: config)
            XCTFail("Expected HTTP 404")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("HTTP 404"))
            XCTAssertFalse(error.localizedDescription.contains("sentinel"))
        }

        XCTAssertEqual(PrivateFeedFixture.counts.count(runID: runID, category: .notFound), 2)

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

        XCTAssertEqual(PrivateFeedFixture.counts.count(runID: runID, category: .transport), 2)

        let auth = try XCTUnwrap(URL(string: base + "auth-path-sentinel?token=query-sentinel"))
        do {
            _ = try await fetcher.fetch(from: auth, config: config)
            XCTFail("Expected authentication failure")
        } catch ICSError.authenticationRequired {
            // The setup wizard relies on this specific error case.
        }

        XCTAssertEqual(PrivateFeedFixture.counts.count(runID: runID, category: .auth), 2)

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

/// URLProtocol callbacks can run on different threads. Scope counts to a
/// synthetic test run and record only a generated run ID and a fixed category, not feed addresses.
private final class FixtureRequestCounts: @unchecked Sendable {
    enum Category: Hashable { case success, notFound, transport, auth }

    private let lock = NSLock()
    private var counts: [String: [Category: Int]] = [:]

    func record(runID: String, category: Category) {
        lock.lock()
        defer { lock.unlock() }
        counts[runID, default: [:]][category, default: 0] += 1
    }

    func count(runID: String, category: Category) -> Int {
        lock.lock()
        defer { lock.unlock() }
        return counts[runID]?[category] ?? 0
    }

    func remove(runID: String) {
        lock.lock()
        defer { lock.unlock() }
        counts.removeValue(forKey: runID)
    }
}

private final class PrivateFeedFixture: URLProtocol {
    static let counts = FixtureRequestCounts()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let runID = request.value(forHTTPHeaderField: "X-Fixture-Run"),
              UUID(uuidString: runID) != nil else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let code: Int
        switch (url.host, url.path, url.query, request.value(forHTTPHeaderField: "X-Fixture")) {
        case ("fixture.invalid", "/success-path-sentinel", "token=query-sentinel", "unchanged"):
            Self.counts.record(runID: runID, category: .success)
            code = 200
        case ("fixture.invalid", "/notfound-path-sentinel", "token=query-sentinel", "unchanged"):
            Self.counts.record(runID: runID, category: .notFound)
            code = 404
        case ("fixture.invalid", "/auth-path-sentinel", "token=query-sentinel", "unchanged"):
            Self.counts.record(runID: runID, category: .auth)
            code = 401
        case ("fixture.invalid", "/transport-path-sentinel", "token=query-sentinel", "unchanged"):
            Self.counts.record(runID: runID, category: .transport)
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
