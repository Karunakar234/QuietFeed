# QuietFeed

QuietFeed is a personal Apple-platform media hub that opens supported provider websites inside a controlled WebKit experience, with local filters, saved media, playback history, widgets, and native system integrations.

The iPhone app uses one Obsidian Glass appearance and preserves provider authentication and playback restrictions. It does not download protected provider media or bypass DRM.

## Developer quick start

- Start with [AI context](docs/AI_CONTEXT.md), [project state](docs/PROJECT_STATE.md), and [next task](docs/NEXT_TASK.md).
- Use [file index](docs/FILE_INDEX.md) to locate code.
- See [build commands](docs/BUILD_COMMANDS.md) and [test status](docs/TEST_STATUS.md).
- Architecture details: [ARCHITECTURE.md](docs/ARCHITECTURE.md).
- Existing audit history remains in [AUDIT_REPORT.md](AUDIT_REPORT.md) and [xcode-security-settings-plan.md](xcode-security-settings-plan.md).

## Targets

- `QuietFeed`: SwiftUI application.
- `QuietFeedWidgetsExtension`: WidgetKit, App Intent, Lock Screen, Live Activity, and supported Control Center surfaces.
- `QuietFeedShare`: Save supported shared links to the local Watch Later inbox.
- `QuietFeedTests` / `QuietFeedUITests`: unit, integration, performance-smoke, and UI tests.
- `QuietFeedTV`, `QuietFeedFireTV` and `QuietFeedSamsungTizen`: separate television clients (Apple TV, Fire TV, Samsung TV); not covered by every iPhone phase.

No credentials or website session data should be committed to this repository.
