# Fullscreen provider coverage

## Local movies and compatible web player gestures (2026-12-30)

The iPhone YouTube panel now shows chapters and labeled HTML caption and audio choices when exposed. Other iOS providers with standard HTML fullscreen can use opt-in side double-tap and hold on a directly touched, eligible video. This is capability-based coverage, pending device verification for each service. Local movie previews and frame stepping are limited to compatible user-selected files.

## Fullscreen playback tools (2026-12-30)

Only iPhone YouTube watch pages receive the new Playback panel and native gesture arbitration. Other HTML fullscreen pages get expanded seek-track recognition where the main frame exposes a matching control. System players and cross-origin controls keep their own interaction policy.

This table describes code paths. All rows require live verification. System fullscreen is observed on iPhone. HTML indicates explicit element API enablement. CSS indicates an extra provider-specific signal. Outer gesture protection applies whenever fullscreen is recognized. Native controls, video zoom and orientation remain with the provider and OS. PiP and resume follow the existing capability registry.

| Provider ID | HTML enabled | CSS signal | PiP policy | Resume policy |
|---|---|---|---|---|
| instagram | Default | None | Unavailable in registry | Provider |
| youtube | Yes; iPhone uses in-window fullscreen (no AVKit) | YouTube faux | Provider | App and provider |
| youtube_music | Yes | YouTube faux | Provider | App and provider |
| netflix | Yes | None | Unavailable in registry | Provider |
| amazon_prime | Yes | None | Unavailable in registry | Provider |
| spotify | Default | None | Unavailable in registry | Provider |
| hbo_max | Yes | None | Unavailable in registry | Provider |
| disney_plus | Yes | None | Unavailable in registry | Provider |
| hulu | Yes | None | Unavailable in registry | Provider |
| paramount_plus | Yes | None | Unavailable in registry | Provider |
| peacock | Yes | None | Unavailable in registry | Provider |
| aha | Yes | None | Unavailable in registry | Provider |
| etv_win | Yes | None | Unavailable in registry | Provider |
| sun_nxt | Yes | None | Unavailable in registry | Provider |
| apple_tv | Yes | None | Unavailable in registry | Provider |
| tubi | Yes | None | Provider | Provider |
| pluto_tv | Yes | None | Provider | Provider |
| zee5 | Yes | None | Unavailable in registry | Provider |
| pandora | Default | None | Unavailable in registry | Provider |
| amazon_music | Default | None | Unavailable in registry | Provider |
| twitch | Yes | None | Provider | Provider |
| crunchyroll | Yes | None | Unavailable in registry | Provider |
| facebook | Default | None | Unavailable in registry | Provider |
| x | Default | None | Unavailable in registry | Provider |
| reddit | Default | None | Unavailable in registry | Provider |
| threads | Default | None | Unavailable in registry | Provider |
| tiktok | Default | None | Unavailable in registry | Provider |
| linkedin | Default | None | Unavailable in registry | Provider |

Facebook and Instagram include Reels. YouTube includes Shorts. The music registry does not advertise fullscreen as a user command. Observing a presentation does not grant that capability. Plex has no entry in the inspected provider registry. No account or service was added.
