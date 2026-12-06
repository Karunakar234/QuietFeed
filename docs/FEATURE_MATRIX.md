# Feature Matrix

| Feature | Module | Status | Build | Automated tests | Physical device | Limitation / docs |
|---|---|---|---|---|---|---|
| Obsidian Home/favorites/recents | Home | DONE | Passed | Coverage exists; latest full run pending | UNVERIFIED | [HOME](modules/HOME.md) |
| Continue Watching/Watch Later | Library | DONE | Passed | Coverage exists | UNVERIFIED | Metadata depends on provider page |
| Embedded provider browser | Browser | DONE | Passed | Guard/session fixtures exist | UNVERIFIED | Live website changes remain external |
| Content filters/presets | Filters | DONE | Passed | Swift + JS fixtures exist | UNVERIFIED | Only bundled supported rules |
| Blocking dashboard | Blocking | DONE | Passed | Partial | UNVERIFIED | App/WebView scope, not device-wide |
| Usage stats | Stats | DONE | Passed | Store tests exist | UNVERIFIED | Local QuietFeed activity only |
| Account-isolated WebKit stores | Browser/Storage | DONE | Passed | Selection/cleanup tests exist | UNVERIFIED | Multi-account implemented primarily for supported flows |
| Universal library/collections | Library | DONE | Passed | Dedupe/search/archive tests exist | UNVERIFIED | Stores references, not media files |
| Video mini-player | Playback | DONE | Passed | State/layout tests exist | UNVERIFIED | Eligibility provider-dependent |
| System PiP/background playback | Playback | UNVERIFIED | Compiles | State coverage only | UNVERIFIED | Provider/iOS restrictions apply |
| Session reuse/private sessions | Session Manager | DONE | Passed | Lifecycle/pool tests exist | UNVERIFIED | Snapshot preview coverage limited |
| Widgets/Lock Screen/control | Widgets | DONE | Passed | Serialization/router tests exist | UNVERIFIED | Refresh controlled by WidgetKit |
| Share to Watch Later | Storage | DONE | Passed | Validation/retry tests exist | UNVERIFIED | Supported HTTP(S) providers only |
| Siri/App Intents/Spotlight | App Intents | DONE | Passed | Routing/entity tests exist | UNVERIFIED | System discovery/device setup pending |
| Adaptive iPad layout | Adaptive Layout | IN_PROGRESS | Passed | 2 geometry tests passed | UNVERIFIED | Portrait/landscape/live-resize visual matrix pending |
| Per-platform enhancement audit | Browser/Playback/Filters | DONE | Passed | 34 JS fixtures passed | UNVERIFIED | [PLATFORM_ENHANCEMENTS](PLATFORM_ENHANCEMENTS.md) |
| YouTube global JSON interception removal | Filters/Performance | DONE | Passed | Native JSON and ad-state fixtures passed | UNVERIFIED | Live before/after profiling still required |
| Platform health report | Playback/Diagnostics | DONE | Passed | 28 focused tests passed; simulator relaunch and AX XXL checks passed | UNVERIFIED on device | Sanitized 12-event per-platform ledger across launches; [PLATFORM_CAPABILITIES](PLATFORM_CAPABILITIES.md) |
| Platform search history | Settings/Router | DONE (simulator) | Passed | 5 history tests passed | Simulator check passed: one entry per successful search, disabled route stores nothing, clear works | 10 per platform, no URLs; Clear control in Settings > Storage and Cache |
| Platform search routes | App Intents/Router | PARTIAL | Passed | 16 focused route, native, and widget tests passed | Simulator in-browser: YouTube and Prime Video confirmed; Spotify disabled | YouTube and Prime Video only; [PLATFORM_CAPABILITIES](PLATFORM_CAPABILITIES.md) |
| Picture in Picture claim scope | Playback | DONE | Passed | 3 tests passed | UNVERIFIED | Only YouTube has a QuietFeed start path; [PLATFORM_CAPABILITIES](PLATFORM_CAPABILITIES.md) |
| Offline provider media | Playback | NOT_APPLICABLE | — | Restriction tested | — | No DRM/provider download bypass |
