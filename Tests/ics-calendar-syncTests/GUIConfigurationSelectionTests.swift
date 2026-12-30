import Foundation
import XCTest
@testable import ics_calendar_sync

final class GUIConfigurationSelectionTests: XCTestCase {
    // One-shot sync and migrate use this loader. Keep the fixture completely
    // synthetic: loading a config must not request calendar access or fetch a feed.
    func testOneFeedCopiesPreserveDestinationAndState() async throws {
        let feeds: [[String: Any]] = [
            [
                "icsURL": "https://fixture.invalid/disabled.ics",
                "calendarName": "Other Calendar",
                "statePath": "/tmp/fixture-a.db",
                "isEnabled": false
            ],
            [
                "icsURL": "https://fixture.invalid/work.ics",
                "calendarName": "Shared Calendar",
                "statePath": "/tmp/fixture-b.db",
                "isEnabled": true
            ],
            [
                "icsURL": "https://fixture.invalid/team.ics",
                "calendarName": "Shared Calendar",
                "statePath": "/tmp/fixture-c.db",
                "isEnabled": true,
                "deleteOrphans": false
            ]
        ]

        let combined = try await load(feeds)
        XCTAssertEqual(combined.source.url, "https://fixture.invalid/work.ics")
        XCTAssertEqual(combined.destination.calendarName, "Shared Calendar")
        XCTAssertEqual(combined.state.path, "/tmp/fixture-b.db")

        let oneFeed = try await load([feeds[2]])
        XCTAssertEqual(oneFeed.source.url, "https://fixture.invalid/team.ics")
        XCTAssertEqual(oneFeed.destination.calendarName, "Shared Calendar")
        XCTAssertEqual(oneFeed.state.path, "/tmp/fixture-c.db")
        XCTAssertFalse(oneFeed.sync.deleteOrphans)

        let allDisabled = feeds.map { feed -> [String: Any] in
            var copy = feed
            copy["isEnabled"] = false
            return copy
        }
        let fallback = try await load(allDisabled)
        XCTAssertEqual(fallback.source.url, "https://fixture.invalid/disabled.ics")
        XCTAssertEqual(fallback.destination.calendarName, "Other Calendar")
        XCTAssertEqual(fallback.state.path, "/tmp/fixture-a.db")
    }

    private func load(_ feeds: [[String: Any]]) async throws -> Configuration {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("gui-config.json")
        let data = try JSONSerialization.data(withJSONObject: ["feeds": feeds])
        try data.write(to: file)
        return try await ConfigurationManager.shared.load(from: file.path)
    }
}
