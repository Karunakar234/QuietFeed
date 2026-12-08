# Platform Capabilities

Legend: **I** implemented in QuietFeed, **P** partial/provider-dependent, **U** unverified on device, **—** unsupported/not implemented. All authentication and media behavior ultimately depends on provider websites.

| Platform | Browser | Auth/session | Metadata/progress | Continue/Watch Later | Inline/fullscreen | Mini/PiP | Background/Lock Screen | Bluetooth/AirPlay | Filters |
|---|---|---|---|---|---|---|---|---|---|
| YouTube | I | I/U | I/P | I | I/U | I/P/U | P/U | P/U | I |
| YouTube Music | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I |
| Spotify | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Instagram | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I |
| Netflix | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (2 switches) |
| Prime Video | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (4 switches) |
| HBO Max | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (1 switch) |
| Disney+ | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (1 switch) |
| Hulu | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (1 switch) |
| Paramount+ | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (1 switch) |
| Peacock | I | I/U | P | I/P | P/U | P/U (PiP —) | — | P/U | I (1 switch) |
| aha | I | U | P | I/P | U | U | — | U | — |
| ETV Win | I | U | P | I/P | U | U | — | U | — |
| Sun NXT | I | U | P | I/P | U | U | — | U | — |
| Apple TV | I | U (Apple Account in app) | P | I/P | U | U | — | U | — |
| Tubi | I | U (Google in app) | P | I/P | U | U | — | U | — |
| Pluto TV | I | U | P | I/P | U | U | — | U | — |
| ZEE5 | I | U | P | I/P | U | U | — | U | — |
| Pandora | I | U | P | I/P | — | U | U | U | — |
| Amazon Music | I | U | P | I/P | — | U | U | U | — |
| Twitch | I | U | P | I/P | U | U | — | U | — |
| Crunchyroll | I | U | P | I/P | U | U | — | U | — |

Added 2026-12-08 (QF-STREAMING-EXPANSION-001), registry version 15, 22 platforms:
- Each official URL was fetched first; ZEE5 and Crunchyroll answer 403 to command-line fetches.
- All 11 were opened inside QuietFeed on the simulator, signed out, and each home page loaded (screenshots in `artifacts/screenshots/obsidian-glass/new-platforms/`).
- No sign-in, playback, PiP, background audio, or filter rule has been checked for them yet. "I" under Browser means the home page loads; it does not mean streaming works.
- Regional availability:
  - aha, ETV Win, Sun NXT, and ZEE5 opened their home pages from the simulator's US network.
  - Subscription availability in the US is not verified.
  - No geographic restriction is bypassed.


Current bundled registry contains exactly the eleven platforms above (`Filtering/rules.json`, version 14, 39 rules, verified 2026-12-05). The in-app capability sheet (`Web/PlatformCapabilities.swift`) derives its Picture in Picture row from `PlatformPlaybackCapabilities`, so only YouTube reports PiP as available. Facebook, Reddit, and Pandora have design/capability fallbacks in some components but are not currently registry platforms; do not present them as enabled support without updating and validating the registry.

Search history: successful platform searches are kept locally, up to 10 per platform, without URLs, and can be cleared in Settings > Storage and Cache.

Search: a single route table (`PlatformSearchRoute`) backs the search deep link and App Intent. YouTube, YouTube Music, and Prime Video are enabled. Confirmed in the simulator's in-app browser on 2026-12-05: YouTube and YouTube Music apply the query and show results; Prime Video shows results. Spotify was disabled: its search page opened empty and never applied the query. Other platforms report search as unavailable: HBO Max, Disney+, and Peacock returned 404 for their `?q=` pages, Netflix and Instagram require sign-in, and Paramount+, Hulu, and YouTube Music were inconclusive (server-side checks).

QuietFeed stores app-owned references and optional page-exposed metadata. It does not promise provider APIs, offline downloads, external media controls, PiP, background playback, Bluetooth, or AirPlay until verified per service on a physical device.

The current explicit system-PiP request path is YouTube-only. “Mini/PiP” for other video services means the common in-app eligibility path may observe a playable video; it does not mean system PiP is implemented. See [PLATFORM_ENHANCEMENTS](PLATFORM_ENHANCEMENTS.md) for the verified backlog.

## Ad handling

See `docs/modules/AD_HANDLING.md` for the capability matrix, selector strategy, and diagnostics.

| Platform | Ad skipping (shipped rules) | Skip-button only | Seeks or changes speed | Live verification |
|---|---|---|---|---|
| YouTube | Skip-button, fast-forward fallback, visual ad hiding | No | Only with no Skip Ad control | Pending |
| YouTube Music | Skip-button, fast-forward fallback, visual ad hiding | No | Only with no Skip Ad control | Pending |
| Spotify | Generic + labels | No | Seek and mute | Pending (QF-019; cannot move to skip-button mode without a verified indicator) |
| Prime Video | Generic, skip UI for media | Yes | No | Pending |
| Instagram | None | — | — | Capture pending |
| Netflix | None | — | — | Capture pending |
| HBO Max | None | — | — | Capture pending |
| Disney+ | None | — | — | Capture pending |
| Hulu | None | — | — | Capture pending |
| Paramount+ | None | — | — | Capture pending |
| Peacock | None | — | — | Capture pending |

