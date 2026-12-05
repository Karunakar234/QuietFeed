# Known Issues

| ID | Title | Severity | Module | Status / workaround | Proposed verification |
|---|---|---|---|---|---|
| QF-001 | Physical-device media capability matrix incomplete | High | Playback/platforms | UNVERIFIED; use browser/Safari fallback when provider refuses playback/PiP | Test each registry provider: sign-in, play, fullscreen, PiP, background, interruption |
| QF-002 | YouTube/WebKit long-session hangs not profiled on current build | High | Browser/performance | IN_PROGRESS; recovery/retry and bounded sessions exist | Reproduce with Instruments and Web Inspector; compare filters on/off |
| QF-003 | iPad/resizable layout not fully audited | Medium | Adaptive layout | PENDING; use iPhone layout | Verify portrait, landscape, split widths, keyboard, mini-player/tab overlap |
| QF-004 | No current live Instruments baseline | Medium | Performance | BLOCKED in CLI environment; deterministic XCTest baselines recorded, no trace produced | Capture launch, memory, CPU, JS event rate, switching, hangs, and energy through Xcode Instruments or a connected device |
| QF-005 | Enhanced Security runtime entitlement rollout incomplete | Medium | Build security | DEFERRED; compiler build setting is enabled, signed runtime keys require explicit approval | Add hardened-process keys only after compatible-device validation is planned |
| QF-008 | Privacy manifest inventory not completed | Medium | Privacy/App Store | PENDING; no registered `PrivacyInfo.xcprivacy` | Inventory required-reason APIs per target and add only evidence-backed declarations |
| QF-009 | Command-line static analysis blocked by preview macros | Low | Build tooling/widgets | BLOCKED; build-for-testing succeeds | Retry Product > Analyze in Xcode or after sandbox/toolchain macro-loading issue is resolved |
| QF-006 | Native integrations not verified on device | Medium | Widgets/App Intents | UNVERIFIED | Siri, Spotlight, widgets, Control Center, Action Button, Share Extension cold/warm routes |
| QF-007 | Provider metadata may be absent or stale | Low | Library | Expected fallback; no fabricated values | Verify canonical key before applying page metadata and test unavailable media |

Resolved items belong in `CHANGELOG.md`, not this active table.
