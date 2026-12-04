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

## Pending checks

- Complete Enhanced Security rollout for the main target (`xcode-security-settings-plan.md`).
- Run static analysis and dependency/license review.
- Recheck ATS, entitlements, background modes, privacy manifest/App Store privacy answers, file protection, and Spotlight/widget exposure.
- Physical-device verification of lock snapshots, account deletion, private sessions, Share Extension, and system integrations.

No currently confirmed Critical vulnerability is recorded. Existing `AUDIT_REPORT.md` is historical; verify findings against current code before reopening them.
