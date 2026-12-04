# Release Checklist

Statuses: DONE, PENDING, BLOCKED, UNVERIFIED, NOT_APPLICABLE.

| Area | Status | Requirement |
|---|---|---|
| Debug build | DONE | Latest Xcode build passed 2026-12-04 at `bb3b0fd` |
| Release/archive build | PENDING | Build/archive with distribution configuration; do not alter signing without approval |
| Swift/JS full suites | PENDING | Record exact totals on release candidate |
| UI regression suite | PENDING | Launch smoke passed earlier; complete navigation/accessibility suite |
| Physical iPhone | BLOCKED | Playback, PiP, interruptions, background, routes, widgets, Share, Siri |
| iPad/adaptive layout | PENDING | Portrait/landscape/resizable widths and keyboard |
| Provider authentication | UNVERIFIED | Sign in/out and persistence per enabled provider |
| Session cleanup/data deletion | UNVERIFIED | Retry, relaunch, other-account/session preservation |
| Widgets/Lock Screen/Control Center | UNVERIFIED | Add/edit/tint/offline/deep-link behavior |
| Accessibility | PENDING | VoiceOver, Dynamic Type, contrast, Reduce Motion/Transparency |
| Performance/energy | PENDING | Comparable Instruments baseline/post-check |
| Security/static analysis | PENDING | Analyzer, Enhanced Security rollout, URL/bridge/ATS/entitlement review |
| Privacy | PENDING | Privacy manifest/labels, Spotlight/widget/diagnostic exposure, data deletion/export |
| App Store policy | PENDING | Provider branding, web content, background modes, subscriptions/DRM claims |
| Screenshots | PENDING | Current device-size set with no personal content |
| Release notes/version | PENDING | Confirm marketing/build versions and concise notes |

Release readiness: **BLOCKED** until physical-device, security/privacy, release-build, full-test, and App Store checks complete.
