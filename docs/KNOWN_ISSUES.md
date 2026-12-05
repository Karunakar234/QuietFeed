# Known Issues

| ID | Title | Severity | Module | Status / workaround | Proposed verification |
|---|---|---|---|---|---|
| QF-001 | Physical-device media capability matrix incomplete | High | Playback/platforms | UNVERIFIED; use browser/Safari fallback when provider refuses playback/PiP | Test each registry provider: sign-in, play, fullscreen, PiP, background, interruption |
| QF-002 | YouTube/WebKit long-session hangs not profiled on current build | High | Browser/performance | IN_PROGRESS; document-wide JSON interception removed, recovery/retry and bounded sessions remain | Reproduce with Instruments and Web Inspector; compare filters on/off and record before/after latency, hangs, bridge rate, and memory |
| QF-003 | iPad/resizable layout not fully audited | Medium | Adaptive layout | PENDING; use iPhone layout | Verify portrait, landscape, split widths, keyboard, mini-player/tab overlap |
| QF-004 | No current live Instruments baseline | Medium | Performance | BLOCKED in CLI environment; deterministic XCTest baselines recorded, no trace produced | Capture launch, memory, CPU, JS event rate, switching, hangs, and energy through Xcode Instruments or a connected device |
| QF-005 | Enhanced Security runtime entitlement rollout incomplete | Medium | Build security | DEFERRED; compiler build setting is enabled, signed runtime keys require explicit approval | Add hardened-process keys only after compatible-device validation is planned |
| QF-009 | Command-line static analysis blocked by preview macros | Low | Build tooling/widgets | BLOCKED; build-for-testing succeeds | Retry Product > Analyze in Xcode or after sandbox/toolchain macro-loading issue is resolved |
| QF-006 | Native integrations not verified on device | Medium | Widgets/App Intents | UNVERIFIED | Siri, Spotlight, widgets, Control Center, Action Button, Share Extension cold/warm routes |
| QF-007 | Provider metadata may be absent or stale | Low | Library | Expected fallback; no fabricated values | Verify canonical key before applying page metadata and test unavailable media |
| QF-010 | Subscription-video compatibility is not verified per provider | High | Browser/playback | UNVERIFIED; website-first launch with explicit official-app fallback metadata | Test sign-in, DRM playback, fullscreen, errors, close/reopen, and handoff for Netflix, Prime Video, HBO Max, Disney+, Hulu, Paramount+, and Peacock |
| QF-011 | Provider-specific filter coverage is uneven | Medium | Filters | Conservative generic banner rules on five subscription-video providers | Add only fixture-backed selectors and verify search, sign-in, navigation, and playback controls remain usable |

Resolved items belong in `CHANGELOG.md`, not this active table.
