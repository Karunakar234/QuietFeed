# Build Commands

Prefer Xcode MCP actions inside Xcode: `BuildProject`, `GetTestList`, `RunSomeTests`, and file diagnostics. Shell equivalents below use verified project/scheme names.

```sh
# Schemes and targets
xcodebuild -list -project QuietFeed.xcodeproj

# App build without selecting a simulator
xcodebuild -project QuietFeed.xcodeproj -scheme MyApp \
  -configuration Debug -destination 'generic/platform=iOS Simulator' build

# Build all test products
xcodebuild -project QuietFeed.xcodeproj -scheme MyApp \
  -configuration Debug -destination 'platform=iOS Simulator,name=<installed iPhone>' build-for-testing

# Swift unit/integration tests
xcodebuild -project QuietFeed.xcodeproj -scheme MyApp \
  -destination 'platform=iOS Simulator,name=<installed iPhone>' \
  -only-testing:QuietFeedTests test

# UI smoke tests
xcodebuild -project QuietFeed.xcodeproj -scheme MyApp \
  -destination 'platform=iOS Simulator,name=<installed iPhone>' \
  -only-testing:QuietFeedUITests test

# Widget extension build
xcodebuild -project QuietFeed.xcodeproj -scheme QuietFeedWidgetsExtension \
  -configuration Debug -destination 'generic/platform=iOS Simulator' build

# Share extension build
xcodebuild -project QuietFeed.xcodeproj -scheme QuietFeedShare \
  -configuration Debug -destination 'generic/platform=iOS Simulator' build

# JavaScript rules/filter fixtures
cd Tests/js && npm ci && npm test

# Static analyzer
xcodebuild -project QuietFeed.xcodeproj -scheme MyApp \
  -configuration Debug -destination 'generic/platform=iOS Simulator' analyze

# Release compile (signing still requires the configured team/profile)
xcodebuild -project QuietFeed.xcodeproj -scheme MyApp \
  -configuration Release -destination 'generic/platform=iOS' build
```

Use `xcrun simctl list devices available` to choose an installed simulator. Screenshot automation should run the UI test launch argument `--obsidian-demo`; store approved captures under `artifacts/screenshots/obsidian-glass/`. Use Instruments/Xcode or `xctrace` only after recording device, OS, scenario, and commit.

Configured shared schemes: `MyApp`, `QuietFeedShare`, `QuietFeedTV`, `QuietFeedWidgetsExtension`.
