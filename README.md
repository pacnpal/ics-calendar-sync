# ICS Calendar Sync

A robust, enterprise-quality Swift tool that synchronizes events from ICS calendar subscriptions to your macOS Calendar via EventKit, with full support for delta and incremental updates.

**Now available as both a native macOS menu bar app and a powerful command-line tool.**

## What's New in v2.0

- **Native macOS Menu Bar App**: A beautiful SwiftUI-based GUI for managing multiple calendar feeds
- **Multi-Feed Support**: Sync multiple ICS calendars with independent settings
- **Per-Feed Notifications**: Control notifications for each feed individually
- **Calendar Picker**: Browse and select from your system calendars via EventKit
- **Default Calendar Setting**: Pre-select your preferred calendar for new feeds
- **Native Notifications**: Uses macOS UserNotifications framework (no AppleScript)
- **Calendar Access Detection**: Warns you if calendar permissions are missing

## Features

### Core Features
- **Zero Authentication Hassle**: Uses native macOS calendar permissions with no app-specific passwords or OAuth required
- **Automatic iCloud Sync**: Events sync to all your Apple devices via iCloud
- **Smart Delta Sync**: Only creates, updates, or deletes events that have changed
- **Feed ownership**: Each feed tracks its own calendar items, including when several feeds use the same calendar and UID
- **Full ICS Support**: Handles recurring events, timezones, alarms, and all standard iCalendar properties

### GUI App Features (New in v2.0)
- **Menu Bar App**: Lives in your menu bar for quick access
- **Standalone Operation**: Works independently without requiring CLI installation
- **Auto-Service Install**: Background service installs automatically on first launch
- **Multi-Feed Management**: Add, edit, delete, and toggle multiple ICS feeds
- **Visual Calendar Picker**: Select target calendars from a dropdown showing all your calendars
- **Per-Feed Settings**: Independent sync intervals, notifications, and orphan deletion settings
- **Service Control**: Install/uninstall, enable/disable background sync service from the GUI
- **Status Overview**: See sync status, event counts, and last sync time at a glance
- **Calendar Access Warning**: Alerts you if calendar permissions need to be granted
- **Import/Export Configs**: Export your configuration to JSON or import from file (backwards compatible with CLI configs)
- **View Logs**: Quick access to log files for troubleshooting
- **Reset Sync State**: Clear sync state to start fresh without losing calendar events

### CLI Features
- **Background Sync**: Run as a daemon or install as a launchd service
- **Interactive Setup**: User-friendly setup wizard guides you through configuration
- **Non-Interactive Mode**: Scriptable setup for automation and CI/CD pipelines
- **Robust State Tracking**: SQLite-based state ensures reliable sync across runs
- **Secure Credential Storage**: Optional macOS Keychain integration for sensitive data
- **Flexible Output**: Text or JSON output formats for scripting and monitoring

## Requirements

- macOS 14.0 (Sonoma) or later for both the CLI and menu-bar app

## Installation

### GUI App (Recommended for Most Users)

#### Option 1: Download Pre-built App

Download the macOS App from the [Releases page](https://github.com/pacnpal/ics-calendar-sync/releases):

| Your Mac | Download |
|----------|----------|
| Apple Silicon (M1/M2/M3/M4) | `ICS-Calendar-Sync-macOS-App-arm64-v2.1.1.zip` |
| Intel | `ICS-Calendar-Sync-macOS-App-x86_64-v2.1.1.zip` |
| **Not sure** | `ICS-Calendar-Sync-macOS-App-universal-v2.1.1.zip` |

1. Extract the zip file
2. Drag **ICS Calendar Sync.app** to your Applications folder
3. Launch the app - it will appear in your menu bar
4. On first launch, grant calendar access when prompted
5. The background sync service installs automatically

#### Option 2: Build from Source

Requires Xcode 15.0+ with Swift 5.9+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
# Clone the repository
git clone https://github.com/pacnpal/ics-calendar-sync.git
cd ics-calendar-sync

# Install XcodeGen if needed
brew install xcodegen

# Build CLI first (will be embedded in the app)
swift build -c release

# Generate Xcode project
xcodegen generate

# Build the app (CLI will be automatically embedded)
xcodebuild -project ICSCalendarSyncGUI.xcodeproj -scheme "ICS Calendar Sync" -configuration Release build

# The app will be in DerivedData. To copy to Applications:
cp -R ~/Library/Developer/Xcode/DerivedData/ICSCalendarSyncGUI-*/Build/Products/Release/"ICS Calendar Sync.app" /Applications/
```

Or use the convenience script:
```bash
./scripts/build-app.sh
```

> **Note:** The GUI app is fully standalone - it includes an embedded CLI binary and will automatically install the background sync service on first launch. No separate CLI installation required.

### CLI Tool

#### Pre-built Binary

Download the latest release from the [Releases page](https://github.com/pacnpal/ics-calendar-sync/releases).

| Your Mac | Download | How to check |
|----------|----------|--------------|
| Apple Silicon | `ics-calendar-sync-cli-arm64-v2.1.1.zip` | Apple menu > About This Mac shows "Chip: Apple M1/M2/M3/M4" |
| Intel | `ics-calendar-sync-cli-x86_64-v2.1.1.zip` | Apple menu > About This Mac shows "Processor: Intel" |
| **Not sure** | `ics-calendar-sync-cli-universal-v2.1.1.zip` | Apple Silicon and Intel Macs running macOS 14.0 or later |

Download `checksums-v2.1.1.txt` from the same release and put it in Downloads
alongside the ZIP. Only the ZIP you pick is checked, so the other release files
need not be present. Set `arch` to `arm64`, `x86_64`, or `universal` below.

```bash
(
  set -euo pipefail
  cd "$HOME/Downloads"
  arch=arm64
  version=v2.1.1
  binary="ics-calendar-sync-cli-$arch"
  archive="$binary-$version.zip"

  awk -v name="$archive" '$2 == name' "checksums-$version.txt" | shasum -a 256 -c -

  work=$(mktemp -d)
  trap 'rm -f "$work/$binary"; rmdir "$work"' EXIT
  unzip -q "$archive" "$binary" -d "$work"

  [ -d /usr/local/bin ] || sudo install -d /usr/local/bin
  sudo install -m 755 "$work/$binary" /usr/local/bin/ics-calendar-sync
  /usr/local/bin/ics-calendar-sync --version
)
```

#### From Source

```bash
# Clone the repository
git clone https://github.com/pacnpal/ics-calendar-sync.git
cd ics-calendar-sync

# Build the release binary
swift build -c release

# Install to your local bin
sudo install -m 755 .build/release/ics-calendar-sync /usr/local/bin/

# Verify installation
ics-calendar-sync --version
```

#### macOS Security Warning

If macOS blocks the downloaded executable, first check that the archive passed
the checksum verification above. To allow only that executable:

1. Open **System Settings** then **Privacy & Security**
2. Scroll down to find the blocked app message
3. Click **Allow Anyway**
4. Run the command again and click **Open** when prompted

## Quick Start

### GUI App

1. **Launch the app** - Click the calendar icon in your menu bar
2. **Open Settings** - Click "Settings..." in the dropdown menu
3. **Add a feed** - Click "Add Feed" and enter:
   - A name for the feed (optional)
   - The ICS URL
   - Select a target calendar from the dropdown
   - Configure sync interval and options
4. **Enable notifications** (optional) - Toggle global notifications and per-feed settings
5. **Start syncing** - Click "Sync All Feeds" or enable the background service

### CLI

```bash
# Run the setup wizard
ics-calendar-sync setup

# Manual sync
ics-calendar-sync sync

# Enable background sync
ics-calendar-sync install
```

## GUI App Guide

### Menu Bar

Click the calendar icon in your menu bar to see:

- **Status**: Current sync status and last sync time
- **Event count**: Total number of synced events
- **Feed list**: Quick view of your configured feeds (up to 5)
- **Actions**:
  - Sync All Feeds (Cmd+R)
  - Refresh Status
  - **Service Status**: Shows if service is installed and running
  - Enable/Disable Service (when installed)
  - Install/Uninstall Service
  - Settings... (Cmd+,)
  - View Logs...
  - Quit (Cmd+Q)

### Settings Window

The settings window has three sections:

#### 1. Calendar Feeds

A list of all your configured feeds showing:
- Enable/disable toggle
- Feed name and target calendar
- Sync interval
- Edit and delete buttons

**Actions:**
- **Import**: Load a configuration from a JSON file (compatible with v1.x CLI configs)
- **Export**: Save your current configuration to a JSON file
- **Add Feed**: Create a new feed configuration

#### 2. Global Settings

- **Notifications**: Master toggle for all notifications (overrides per-feed settings when off)
- **Default Calendar**: Pre-selects this calendar when adding new feeds
- **Service Status**: Shows if the background sync service is running
- **View Logs**: Opens the logs folder in Finder
- **Reset Sync State**: Clears all sync state (events in calendars are not affected)

#### 3. Status Bar

Shows at-a-glance information:
- Number of feeds (total and enabled)
- Total event count
- Last sync time
- App version

### Feed Editor

When adding or editing a feed:

| Field | Description |
|-------|-------------|
| Name | Optional nickname for the feed |
| ICS URL | The calendar subscription URL |
| Calendar | Target calendar (dropdown of all system calendars) |
| Interval | How often to sync (5, 15, 30, or 60 minutes) |
| Delete orphaned events | Remove events that are no longer in the ICS |
| Show notifications | Send notifications for this feed's sync results |
| Enabled | Whether this feed should be synced |

### Calendar Access

The app needs permission to access your calendars. If access is not granted:

1. An orange warning banner appears in Settings
2. Click **Open Settings** to go directly to System Settings > Privacy & Security > Calendars
3. Enable access for **ICS Calendar Sync**
4. Return to the app - the calendar list will populate automatically

### Configuration Storage

The GUI app stores its configuration at:
```
~/.config/ics-calendar-sync/gui-config.json
```

This is separate from the CLI configuration to allow both to operate independently.

### CLI and GUI Compatibility

The GUI app and CLI tool are **100% feature compatible** and share the same core sync engine:

| Feature | GUI | CLI |
|---------|-----|-----|
| Sync calendar feeds | ✅ | ✅ |
| Background service | ✅ | ✅ |
| Multiple feeds | ✅ Native support | Use multiple config files |
| Notifications | ✅ Native | ✅ macOS notifications |
| Import/Export configs | ✅ | Manual JSON editing |
| View logs | ✅ One-click | `tail -f ~/Library/Logs/...` |
| Reset sync state | ✅ One-click | `ics-calendar-sync reset --force` |
| Migrate UID markers | Via CLI | `ics-calendar-sync migrate` |
| List tracked events | Via CLI | `ics-calendar-sync list` |
| Dry run mode | Via CLI | `ics-calendar-sync sync --dry-run` |

**Config Migration:** The GUI can import configurations from both v2.0 GUI format and v1.x CLI format. When importing a CLI config, it automatically converts the single-feed format to a GUI feed entry.

The GUI and CLI share the configured SQLite file (default `~/.local/share/ics-calendar-sync/state.db`). Events, metadata, history and resets are scoped to the source URL and destination calendar name. Explicit `state.path` settings continue to work, including when several feeds point to the same file.

## CLI Usage

### Commands

| Command | Description |
|---------|-------------|
| `setup` | Interactive setup wizard |
| `sync` | Run a single sync operation (default command) |
| `daemon` | Run in daemon mode (continuous sync) |
| `status` | Show sync status and statistics |
| `validate` | Validate configuration file |
| `list` | List events currently tracked |
| `calendars` | List available calendars |
| `reset` | Reset sync state (requires `--force`) |
| `migrate` | Review legacy calendar items and assign a selected item to a feed |
| `install` | Install as launchd background service |
| `uninstall` | Remove launchd background service |

### Global Options

```
-c, --config <path>    Config file path [default: ~/.config/ics-calendar-sync/config.json]
-v, --verbose          Increase verbosity (can repeat: -v, -vv)
-q, --quiet            Suppress non-error output
--dry-run              Show what would happen without making changes
--json                 Output in JSON format
--version              Show version
-h, --help             Show help
```

### Examples

```bash
# Run sync with verbose output
ics-calendar-sync sync -v

# Dry run to see what would change
ics-calendar-sync sync --dry-run

# Force full resync
ics-calendar-sync sync --full

# Run daemon with custom interval
ics-calendar-sync daemon --interval 30

# Check sync status as JSON
ics-calendar-sync status --json

# List available calendars
ics-calendar-sync calendars

# Non-interactive setup
ics-calendar-sync setup --non-interactive \
  --ics-url "https://example.com/calendar.ics" \
  --calendar "Work Events"
```

## Configuration

### GUI Configuration

The GUI stores multi-feed configuration in `~/.config/ics-calendar-sync/gui-config.json`:

```json
{
  "feeds": [
    {
      "id": "uuid-here",
      "name": "Work Calendar",
      "icsURL": "https://example.com/work.ics",
      "calendarName": "Work",
      "syncInterval": 15,
      "deleteOrphans": true,
      "isEnabled": true,
      "notificationsEnabled": true
    }
  ],
  "notifications_enabled": true,
  "default_calendar": "Personal",
  "global_sync_interval": 15
}
```

### CLI Configuration

The CLI uses `~/.config/ics-calendar-sync/config.json`:

```json
{
  "source": {
    "url": "https://example.com/calendar.ics",
    "headers": {
      "Authorization": "Bearer ${ICS_AUTH_TOKEN}"
    },
    "timeout": 30,
    "verify_ssl": true
  },
  "destination": {
    "calendar_name": "Subscribed Events",
    "create_if_missing": true,
    "source_preference": "icloud"
  },
  "sync": {
    "delete_orphans": true,
    "summary_prefix": "",
    "window_days_past": 30,
    "window_days_future": 365,
    "sync_alarms": true
  },
  "daemon": {
    "interval_minutes": 15
  },
  "notifications": {
    "enabled": false,
    "on_success": false,
    "on_failure": true
  }
}
```

### Configuration Reference

#### source

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `url` | string | (required) | ICS subscription URL |
| `headers` | object | `{}` | HTTP headers to send with requests |
| `timeout` | integer | `30` | Request timeout in seconds (1-300) |
| `verify_ssl` | boolean | `true` | Verify SSL certificates |

#### destination

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `calendar_name` | string | `"Subscribed Events"` | Target calendar name |
| `create_if_missing` | boolean | `true` | Create calendar if it does not exist |
| `source_preference` | string | `"icloud"` | Preferred calendar source: `icloud`, `local`, or `any` |

#### sync

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `delete_orphans` | boolean | `true` | Delete events removed from source |
| `summary_prefix` | string | `""` | Prefix to add to event titles |
| `window_days_past` | integer | `30` | Sync events this many days in the past |
| `window_days_future` | integer | `365` | Sync events this many days in the future |
| `sync_alarms` | boolean | `true` | Sync event alarms/reminders |

With `sync_alarms` enabled, a fixed UTC `VALARM` keeps its absolute date. For
`RELATED=END`, the sync adds the event's elapsed duration to the trigger offset.
For example, five minutes before the end of a one-hour event becomes 55 minutes
after its start. All-day events use their exclusive end date.

EventKit stores one start-relative offset on a recurring series. If an
occurrence has a different elapsed duration (for example, an all-day occurrence
spanning a daylight-saving change), its reminder can differ from the requested
end-relative time. Day- and week-based triggers have the same limitation when a
later occurrence crosses a clock change. Reading an end-relative alarm back
yields the converted start offset.

Normal sync uses the source event's content and sequence to decide whether an
already tracked event needs updating. Changing only `summary_prefix` or enabling
`sync_alarms` does not reapply those settings to otherwise unchanged events.
When `sync_alarms` is disabled, the mapper does not modify event alarms;
it is not a way to remove existing calendar alarms.

To reapply the mapping, use the CLI configuration for the intended feed and
calendar (not a combined multi-feed GUI configuration). Back up your calendar
and state first. Use an explicit configuration path to preview the operation:

```bash
ics-calendar-sync sync --config /path/to/intended-feed.json --full --dry-run
```

The preview reports counts, not a per-field diff. If the scope is correct,
repeat the command without `--dry-run`.

Full sync reapplies mapped properties to matching events within the sync
window, and may create new events. It skips orphan and duplicate removal,
but is not a preview and can overwrite existing mapped fields. Dry run does
not write calendar events, though it may initialize a state database. There
is no need to reset sync state.

#### daemon

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `interval_minutes` | integer | `15` | Minutes between sync cycles (minimum 1) |

#### notifications

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `enabled` | boolean | `false` | Enable macOS notifications |
| `on_success` | boolean | `false` | Notify on successful sync |
| `on_failure` | boolean | `true` | Notify when sync fails |

### Environment Variables

Use environment variables in CLI configuration with `${VAR_NAME}` syntax:

```json
{
  "source": {
    "headers": {
      "Authorization": "Bearer ${ICS_AUTH_TOKEN}"
    }
  }
}
```

## Authentication

### Bearer Token

```json
{
  "source": {
    "url": "https://example.com/calendar.ics",
    "headers": {
      "Authorization": "Bearer your-token-here"
    }
  }
}
```

### Basic Authentication

```json
{
  "source": {
    "headers": {
      "Authorization": "Basic base64-encoded-credentials"
    }
  }
}
```

Generate base64 credentials:
```bash
echo -n "username:password" | base64
```

## Background Service

### Using the GUI

1. Open the menu bar dropdown
2. Click **Start Service** to begin background sync
3. Click **Stop Service** to pause background sync

The service status is shown in the Settings window.

### Using the CLI

```bash
# Install as launchd service
ics-calendar-sync install

# Check if running
launchctl list | grep ics-calendar-sync

# View logs
tail -f ~/Library/Logs/ics-calendar-sync/stdout.log

# Remove service
ics-calendar-sync uninstall
```

Daemon, CLI, and GUI-started syncs append each log record to `stdout.log` or
`stderr.log`. Concurrent processes can interleave records, and timestamps can
therefore appear out of order. `ics-calendar-sync logs --clear` clears both
files in place so running writers and `tail -f` continue using the same files.
If an external tool renames a log, existing writers keep writing to the renamed
file until they reopen it.

## How It Works

### Delta Sync Algorithm

1. **Fetch**: Download ICS feed from source URL
2. **Parse**: Extract all VEVENT components
3. **Deduplicate**: Remove duplicate UIDs (keeps highest sequence number)
4. **Hash**: Calculate content hash using SHA-256
5. **Compare**: Match against stored state to detect changes
6. **Apply**: Execute creates, updates, and deletes via EventKit
7. **Persist**: Store new state to SQLite database

### Matching events on a shared calendar

The sync stores a digest of the expanded source URL and calendar name alongside each UID. It also writes that identity to the event notes. Updates and deletes require a matching feed, UID and destination calendar, including when EventKit returns multiple items for a stored external identifier. Changing the URL or destination name starts a new feed identity.

The calendar scan covers five years on either side of today in three-year queries, with additional lookups around incoming dates outside that range. A date change can be recovered via the stored identifiers or the marker. When a tracked event cannot be located, sync reports an error and retains its state for retry.

With orphan deletion enabled, sync can remove confirmed non-recurring copies after choosing and recording the item to keep. An empty feed, a suspicious mass deletion or a full sync suppresses cleanup. A recurring series counts as one calendar item for matching. Conflicting series and detached copies require review. A detached ICS override cannot replace the series master.

### Upgrading from v2.1.0

> [!IMPORTANT]
> The feed-ownership safeguards and migration steps below apply to v2.1.1 and later, not the [v2.1.0 download](https://github.com/pacnpal/ics-calendar-sync/releases/tag/v2.1.0). Avoid `migrate --cleanup-duplicates` on v2.1.0: without verifying feed ownership, it can remove any unmarked event in the target calendar whose title overlaps a feed event's title (for example, `Standup` and `Team Standup`) and whose start and end are within an hour of that event.
>
> On v2.1.1 and later, `migrate --dry-run` does not modify calendar events, but it can create or initialize the configured SQLite state database.

Stop older daemons and use the same updated CLI and GUI before resuming sync. The new tables are created alongside the original tables in the configured database. The original event rows and history stay available for inspection. Reports and resets use the new scoped tables.

1. Preview each feed with `ics-calendar-sync sync --config feed.json --dry-run`. A current UID with only legacy matches is held for review, so running the preview or repeating the sync does not add another copy.
2. Run `ics-calendar-sync migrate --config feed.json --dry-run` to see the UID, local item ID, date and title of legacy candidates for this source. Compare them with the source and the destination calendar. A legacy row in a custom database can also locate an older event without a UID marker.
3. Assign one verified item with `ics-calendar-sync migrate --config feed.json --uid 'UID' --adopt-event 'ITEM-ID'`. Add `--dry-run` to preview the assignment. Adoption applies the current feed data to the selected item. Sync can then follow it when its date changes. Repeat only for items whose ownership you can confirm.
4. Review leftover UID-only copies, unmarked events and UIDs that have disappeared from every feed manually. If the same UID occurs in two sources, assign each verified legacy item under the appropriate config. Once any remaining ambiguous copies have been reviewed, a feed with no prior item can create its own copy.

The old shared database alone cannot identify a feed owner. The migration report only lists candidates for incoming UIDs that it can locate. Back up the calendar and database before manual cleanup. The existing `migrate --cleanup-duplicates` flag now requires a tracked, feed-owned keeper and skips legacy and recurring copies.

Thanks to fboundp for diagnosing the interacting state, identifier and query-window defects and proposing a correction in [issue #2](https://github.com/pacnpal/ics-calendar-sync/issues/2).

### State Tracking

State is stored in SQLite containing:
- Source UID (from ICS)
- Calendar item identifiers (from EventKit)
- Content hash (for change detection)
- Sequence number (from ICS)
- Last sync timestamp

## Troubleshooting

### Calendar Access

#### GUI App

If you see the orange "Calendar Access Required" banner:

1. Click **Open Settings** in the banner
2. Enable **ICS Calendar Sync** in the Calendars list
3. Return to the app

#### CLI Tool

If you see "Calendar access denied":

1. Open **System Settings** > **Privacy & Security** > **Calendars**
2. Enable your terminal app (Terminal, iTerm, etc.)
3. Restart your terminal and run the command again

### Events Not Appearing

1. Check sync status: `ics-calendar-sync status` or view in GUI
2. Verify calendar exists: `ics-calendar-sync calendars`
3. Run with verbose output: `ics-calendar-sync sync -vv`
4. Check if events are within the date window

### Reset and Start Fresh

```bash
# Reset sync state
ics-calendar-sync reset --force

# Run full sync
ics-calendar-sync sync --full
```

## Development

### Building

```bash
# Build CLI (debug)
swift build

# Build CLI (release)
swift build -c release

# Build GUI app (requires XcodeGen)
brew install xcodegen       # Install XcodeGen if needed
xcodegen generate           # Generate Xcode project
xcodebuild -project ICSCalendarSyncGUI.xcodeproj -scheme "ICS Calendar Sync" -configuration Release build

# Or use the convenience script
./scripts/build-app.sh

# Run tests
swift test
```

### Project Structure

```
ics-calendar-sync/
├── Package.swift
├── project.yml                    # XcodeGen spec for GUI
├── scripts/
│   └── build-app.sh              # GUI build script
├── Resources/
│   ├── Info.plist                # GUI app info
│   └── ICSCalendarSyncGUI.entitlements
├── Sources/
│   ├── ics-calendar-sync/        # CLI source
│   │   ├── CLI/
│   │   ├── ICS/
│   │   ├── Calendar/
│   │   ├── Sync/
│   │   ├── Config/
│   │   └── Utilities/
│   └── ICSCalendarSyncGUI/       # GUI source
│       ├── App.swift             # Main app entry
│       ├── SyncViewModel.swift   # State management
│       ├── MenuBarView.swift     # Menu bar UI
│       └── SettingsView.swift    # Settings window
└── Tests/
    ├── ics-calendar-syncTests/   # CLI tests
    └── ICSCalendarSyncGUITests/  # GUI tests
```

### Running Tests

```bash
# All tests
swift test

# CLI tests only
swift test --filter ics-calendar-syncTests

# GUI tests only
swift test --filter ICSCalendarSyncGUITests

# Specific test
swift test --filter SyncViewModelTests/testAddFeed
```

### Dependencies

- [Swift Argument Parser](https://github.com/apple/swift-argument-parser) (1.3.0+): CLI interface
- [SQLite.swift](https://github.com/stephencelis/SQLite.swift) (0.15.0+): State persistence
- EventKit (system): Calendar integration
- UserNotifications (system): Native notifications
- SwiftUI (system): GUI framework

## Version

Current version: **2.1.1**

### Changelog

#### v2.1.1

- Scope sync state and event matching to the source feed and destination calendar; protect detached and conflicting recurring series from duplicate cleanup.
- Add migration preview and explicit adoption of verified legacy events. Review [upgrading from v2.1.0](#upgrading-from-v210) before resuming sync with an existing calendar.
- Preserve absolute UTC alarms and convert end-relative alarms to start-relative offsets, subject to EventKit's existing recurrence limitations.
- Preserve log records across concurrent writers and keep private subscription addresses out of routine sync diagnostics.
- Correct parsing of repeated EXDATE/RDATE properties with different timezones. This does not implement EventKit application of explicit recurrence additions or exclusions.
- Correct prebuilt CLI installation instructions, macOS requirements, and release artifact references.

#### v2.1.0
- **Bulletproof Robustness**: Comprehensive protection against data loss and corruption
- **Empty Feed Protection**: Won't delete all events if ICS feed returns 0 events
- **Mass Deletion Guard**: Prevents deletion of >90% of events in a single sync
- **Concurrent Sync Prevention**: File-based lock prevents multiple sync operations
- **Calendar Access Verification**: Re-checks calendar permissions during sync
- **Network Error Handling**: Improved retry logic for HTTP 429/503/5xx errors
- **ICS Format Validation**: Verifies response is valid ICS before processing
- **Graceful Shutdown**: Proper database cleanup on termination
- **Unified Config Format**: CLI now supports GUI config format automatically
- **13 New Tests**: Comprehensive test coverage for robustness features

#### v2.0.1
- **Standalone GUI App**: GUI app now works independently without requiring CLI installation
- **Auto-Service Install**: Background sync service installs automatically on first app launch
- **Embedded CLI**: CLI binary is now embedded in the GUI app bundle
- **Enhanced Service Control**: Menu bar now shows service install status with install/uninstall options
- **Direct Launchd Management**: Service control uses direct launchctl instead of CLI commands

#### v2.0.0
- Added native macOS menu bar GUI app
- Multi-feed support with independent settings
- Per-feed notification controls
- Calendar picker using EventKit
- Default calendar setting
- Native UserNotifications framework
- Calendar access detection and warning UI
- Import/export configuration (backwards compatible with v1.x CLI configs)
- View logs from GUI
- Reset sync state from GUI
- 100% feature compatibility between CLI and GUI
- Comprehensive test suite for GUI (150+ tests)

#### v1.1.2
- Fixed EventKit date range queries
- Improved duplicate cleanup in migrate command

#### v1.1.1
- Added migrate command for UID marker migration

#### v1.1.0
- Bulletproof deduplication system
- Embedded UID markers in event notes

## License

MIT License. See [LICENSE](LICENSE) for details.

## Contributing

Contributions are welcome!

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Acknowledgments

- Built with [Swift Argument Parser](https://github.com/apple/swift-argument-parser)
- SQLite handling via [SQLite.swift](https://github.com/stephencelis/SQLite.swift)
- Calendar integration via Apple EventKit framework
- GUI built with SwiftUI and generated via [XcodeGen](https://github.com/yonaskolb/XcodeGen)
