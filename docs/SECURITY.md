# Security and Privacy

## Implemented controls

- `NavigationGuard` permits platform hosts/auth redirects and rejects dangerous top-level schemes and lookalike origins.
- JavaScript messages are origin-validated before privileged native handling; injected scripts are bundled, not remotely supplied.
- Provider credentials are entered only on provider websites. QuietFeed does not read passwords or export cookies.
- Accounts use UUID-backed persistent WebKit data stores; private sessions use nonpersistent stores and are excluded from restoration/recent data.
- `WebsiteDataCleaner` releases sessions, retries failed store removal, and records incomplete cleanup.
- Deep links use typed `QuietFeedDeepLink` parsing with validated identifiers and encoded queries.
- Share links are HTTP(S), provider-validated, canonicalized, and queued durably.
- Widget/App Group snapshots exclude cookies/tokens/private sessions and apply user privacy preferences.
- App lock uses device authentication; lifecycle cover hides app-switcher content when enabled.
- Diagnostics are bounded and must omit full URLs, titles, accounts, cookies, and credentials.

## Storage and logging

SwiftData stores app-owned preferences, media references, and history. UserDefaults stores nonsensitive preferences/recovery metadata. Do not add secrets to either. Avoid logging URLs, titles, account identifiers, bridge payloads, or provider errors containing private content.

## Required-reason API inventory

Audited 2026-12-04 against Apple's current required-reason API categories.

| Target | Evidence | Manifest declaration |
|---|---|---|
| `QuietFeed` | App-local `UserDefaults`/`@AppStorage` plus App Group snapshot and Watch Later handoff storage | `NSPrivacyAccessedAPICategoryUserDefaults`: `CA92.1`, `1C8F.1` |
| `QuietFeedWidgetsExtension` | App Group `UserDefaults` for widget snapshots, preferences, and routes | `NSPrivacyAccessedAPICategoryUserDefaults`: `1C8F.1` |
| `QuietFeedShare` | App Group `UserDefaults` for durable Watch Later handoff | `NSPrivacyAccessedAPICategoryUserDefaults`: `1C8F.1` |
| `QuietFeedTV` | No required-reason API use found | No manifest required by current source inventory |

No source use was found for the file timestamp, system boot time, disk space, or active keyboard required-reason categories. Each manifest contains only `NSPrivacyAccessedAPITypes`; data-collection and tracking declarations remain an App Store privacy review item rather than an unsupported code inference. The three manifests pass `plutil -lint` and the build log confirms each is copied into its intended executable bundle.

## Pending checks

- Enhanced Security compiler protection is enabled for the main target. Runtime hardened-process entitlements remain deferred because they change signed capabilities and require explicit approval plus compatible-device testing; see `xcode-security-settings.md`.
- Re-audit required-reason API use whenever a new Apple API or dependency is added.
- Run static analysis and dependency/license review.
- Recheck ATS, entitlements, background modes, privacy manifest/App Store privacy answers, file protection, and Spotlight/widget exposure.
- Physical-device verification of lock snapshots, account deletion, private sessions, Share Extension, and system integrations.

No currently confirmed Critical vulnerability is recorded. Existing `AUDIT_REPORT.md` is historical; verify findings against current code before reopening them.

Latest focused validation (2026-12-04): build-for-testing passed, all three privacy manifests were bundled, and 14 shared-storage/privacy tests passed. Command-line static analysis was previously blocked by WidgetKit preview-macro loading under the sandbox; no analyzer result is claimed.
