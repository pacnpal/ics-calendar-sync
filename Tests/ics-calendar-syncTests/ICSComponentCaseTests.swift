import Foundation
import XCTest
@testable import ics_calendar_sync

enum ComponentCaseFixture {
    static let firstUID = "KeepCase-A@example.invalid"
    static let secondUID = "KeepCase-a@example.invalid"

    static func calendar(mixedEvents: Bool = false, mixedEnvelope: Bool = false,
                         includeSecond: Bool = true) -> String {
        var lines = [
            mixedEnvelope ? "Begin:VCalendar" : "BEGIN:VCALENDAR",
            "VERSION:2.0", "PRODID:-//Example//MixedCase//EN",
            mixedEnvelope ? "begin:vevent" : "BEGIN:VEVENT",
            "UID:\(firstUID)", "DTSTAMP:20261231T000000Z", "DTSTART:20270101T140000Z",
            "SUMMARY:Keep My Case", "LOCATION:Main Hall", "URL:https://example.invalid/MixedPath?key=MiXeD",
            mixedEnvelope ? "end:vevent" : "END:VEVENT",
        ]
        if includeSecond {
            lines += [
                mixedEvents ? "Begin:VEvent" : "BEGIN:VEVENT",
                "UID:\(secondUID)", "DTSTAMP:20261231T000000Z", "DTSTART:20270101T150000Z",
                "SUMMARY:Second Event", "DESCRIPTION:Literal Begin:VEvent and End:VAlarm",
                "LOCATION:Room aB", "URL:https://example.invalid/SecondPath?key=Case",
                mixedEvents ? "End:vEvent" : "END:VEVENT",
            ]
        }
        lines += [mixedEnvelope ? "eNd:vCaLeNdAr" : "END:VCALENDAR", ""]
        return lines.joined(separator: "\r\n")
    }

    static let alarm = [
        "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Example//MixedCase//EN", "BEGIN:VEVENT",
        "UID:AlarmCase@example.invalid", "DTSTAMP:20261231T000000Z", "DTSTART:20270101T140000Z",
        "SUMMARY:Case Matters", "Begin:VAlarm", "ACTION:DISPLAY",
        "TRIGGER:-PT15M", "DESCRIPTION:Keep Reminder Case", "END:vAlarm",
        "END:VEVENT", "END:VCALENDAR", "",
    ].joined(separator: "\r\n")
}

final class ICSComponentCaseTests: XCTestCase {
    func testMixedEventBoundariesKeepBothCaseSensitiveUIDs() async throws {
        let parser = ICSParser()
        let upper = try await parser.parse(ComponentCaseFixture.calendar())
        let mixed = try await parser.parse(ComponentCaseFixture.calendar(mixedEvents: true))
        XCTAssertEqual(upper.count, 2)
        XCTAssertEqual(mixed.map(\.uid), [ComponentCaseFixture.firstUID, ComponentCaseFixture.secondUID])
        XCTAssertEqual(mixed.map(\.summary), upper.map(\.summary))
        let first = try XCTUnwrap(mixed.first)
        XCTAssertEqual(first.summary, "Keep My Case")
        XCTAssertEqual(first.location, "Main Hall")
        XCTAssertEqual(first.url?.absoluteString, "https://example.invalid/MixedPath?key=MiXeD")
        XCTAssertTrue(first.rawData.contains("UID:\(ComponentCaseFixture.firstUID)"))
        let second = try XCTUnwrap(mixed.dropFirst().first)
        XCTAssertEqual(second.summary, "Second Event")
        XCTAssertEqual(second.description, "Literal Begin:VEvent and End:VAlarm")
        XCTAssertEqual(second.location, "Room aB")
        XCTAssertEqual(second.url?.absoluteString, "https://example.invalid/SecondPath?key=Case")
        XCTAssertTrue(second.rawData.contains("UID:\(ComponentCaseFixture.secondUID)"))
    }

    func testMixedAlarmBoundariesKeepAlarmPropertiesSeparate() async throws {
        let events = try await ICSParser().parse(ComponentCaseFixture.alarm)
        let event = try XCTUnwrap(events.first)
        XCTAssertEqual(event.summary, "Case Matters")
        XCTAssertNil(event.description)
        XCTAssertEqual(event.alarms.count, 1)
        let alarm = try XCTUnwrap(event.alarms.first)
        XCTAssertEqual(alarm.action, .display)
        XCTAssertEqual(alarm.trigger, -900)
        XCTAssertEqual(alarm.description, "Keep Reminder Case")
    }

    func testFetchAcceptsMixedEnvelopeAndReturnsOriginalText() async throws {
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [ComponentCaseURLProtocol.self]
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }
        let fetcher = ICSFetcher(session: session)
        var config = ICSFetcher.FetchConfig()
        config.maxRetries = 1

        let url = try XCTUnwrap(URL(string: "https://fixture.invalid/calendar"))
        let content = try await fetcher.fetch(from: url, config: config)
        XCTAssertEqual(content, ComponentCaseFixture.calendar(mixedEvents: true, mixedEnvelope: true))
        let events = try await ICSParser().parse(content)
        XCTAssertEqual(events.map(\.uid), [ComponentCaseFixture.firstUID, ComponentCaseFixture.secondUID])
    }

    func testFetchRetainsStandaloneEventSupport() async throws {
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [ComponentCaseURLProtocol.self]
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }
        let fetcher = ICSFetcher(session: session)
        var config = ICSFetcher.FetchConfig()
        config.maxRetries = 1

        let standalone = try XCTUnwrap(URL(string: "https://fixture.invalid/event"))
        let content = try await fetcher.fetch(from: standalone, config: config)
        let events = try await ICSParser().parse(content)
        XCTAssertEqual(events.map(\.uid), ["Standalone@example.invalid"])
    }

    func testFetchKeepsRejectingNonCalendar() async throws {
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [ComponentCaseURLProtocol.self]
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }
        let fetcher = ICSFetcher(session: session)
        var config = ICSFetcher.FetchConfig()
        config.maxRetries = 1
        let invalid = try XCTUnwrap(URL(string: "https://fixture.invalid/invalid"))
        do {
            _ = try await fetcher.fetch(from: invalid, config: config)
            XCTFail("Expected non-calendar response to be refused")
        } catch ICSError.parseError(_) {
            // Existing non-calendar rejection remains in place.
        }
    }
}

private final class ComponentCaseURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let body: String
        switch url.path {
        case "/calendar":
            body = ComponentCaseFixture.calendar(mixedEvents: true, mixedEnvelope: true)
        case "/event":
            body = [
                "begin:vevent", "UID:Standalone@example.invalid", "DTSTAMP:20261231T000000Z",
                "DTSTART:20270101T140000Z", "end:vevent", "",
            ].joined(separator: "\r\n")
        default:
            body = "<html>Not a calendar</html>"
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                       headerFields: ["Content-Type": "text/plain"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
