# Platform Capabilities

Legend: **I** implemented in QuietFeed, **P** partial/provider-dependent, **U** unverified on device, **—** unsupported/not implemented. All authentication and media behavior ultimately depends on provider websites.

| Platform | Browser | Auth/session | Metadata/progress | Continue/Watch Later | Inline/fullscreen | Mini/PiP | Background/Lock Screen | Bluetooth/AirPlay | Filters |
|---|---|---|---|---|---|---|---|---|---|
| YouTube | I | I/U | I/P | I | I/U | I/P/U | P/U | P/U | I |
| YouTube Music | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I |
| Spotify | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Instagram | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I |
| Netflix | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Prime Video | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| HBO Max | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Disney+ | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Hulu | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Paramount+ | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |
| Peacock | I | I/U | P | I/P | P/U | P/U | P/U | P/U | I where bundled |

Current bundled registry contains exactly the eleven platforms above (`Filtering/rules.json`, 39 rules at context creation). Facebook, Reddit, and Pandora have design/capability fallbacks in some components but are not currently registry platforms; do not present them as enabled support without updating and validating the registry.

QuietFeed stores app-owned references and optional page-exposed metadata. It does not promise provider APIs, offline downloads, external media controls, PiP, background playback, Bluetooth, or AirPlay until verified per service on a physical device.
