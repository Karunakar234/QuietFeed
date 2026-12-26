# Verification boundaries

- No Xcode, Apple SDK, physical iPhone or authenticated provider sessions were available for this change. Actual displacement, touch latency, frame rate, playback continuity and individual provider behavior remain unverified.
- Only a confirmed YouTube faux-fullscreen attribute plus player video enables CSS-specific detection. Other CSS-only players without native or HTML signals need provider evidence before enabling a lock. Ordinary Reels, Shorts and vertical feeds must remain scrollable.
- Cross-origin player internals and native scrubbers are opaque. WebKit presentation state and top-level fullscreen signals can still protect the outer browser. A provider's internal swipe handler can still move its own content.
- Provider controls determine zoom, fit/fill, playback speed, subtitles, audio, chapters, thumbnails, cumulative skip, screen lock, AirPlay, PiP and live seeking. No replacement interface or unsupported actions are added. CSS restrictions and changed selectors can limit styling.
- The existing YouTube exit-resume heuristic and system interruption paths need pause-intent testing on a phone. The new presentation observer never starts playback.
- The local HTML fixture supports a user-selected clip. The DEBUG iOS fixture uses a range and a video surface without a media source. It tests interaction geometry separately from media decoding.
