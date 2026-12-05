# QuietFeed Xcode Security Settings Plan

Status: Superseded by the verified decision record in `xcode-security-settings.md`. This file preserves the earlier rollout history.

## Scope

- `QuietFeed` application target (Enabled: `YES`)
- `QuietFeedTV` application target (Enabled: `YES`)
- `QuietFeedTests` is excluded from Enhanced Security because it is a test bundle (`NO`).

The project contains Swift source only. The earlier statement that no entitlement files existed is no longer current: the app, widget, and Share Extension now have App Group entitlement files. See `xcode-security-settings.md` for the current assessment.

## Current state

| Target | Setting | Current value | Assessment |
|---|---|---:|---|
| QuietFeed | Enhanced Security | `YES` | Enabled and verified with clean build |
| QuietFeedTV | Enhanced Security | `YES` | Enabled and verified with clean build |
| QuietFeedTests | Enhanced Security | `NO` | Unchanged (standard for test bundles) |
| All targets | User Script Sandboxing | `YES` | Enabled |
| App/widget/share | Code-signing entitlements | App Group files exist | Enhanced Security runtime keys remain deferred for the eligible app target |
| All targets | Swift strict concurrency | `minimal` | Review separately; not part of this security-settings rollout |

## Rollout execution

### Phase 1 — QuietFeedTV
- `ENABLE_ENHANCED_SECURITY = YES` applied.
- Target compiled successfully with 0 errors and 0 warnings.

### Phase 2 — QuietFeed
- `ENABLE_ENHANCED_SECURITY = YES` applied.
- Target compiled successfully with 0 errors and 0 warnings.
- Full test suite passed (40/40 tests).

## Validation and rollback

1. Settings configured in Xcode project build settings.
2. Verified compilation clean across all configurations.
3. Automated test suite executed and passing.
4. Rollback procedure: set `ENABLE_ENHANCED_SECURITY = NO` in project build settings if compatibility issues arise.
