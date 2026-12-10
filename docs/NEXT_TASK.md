# Next Task

## QF-PRIME-STALL-012 — user-controlled recovery

Added Prime Debug launch argument `-QFPrimeNoPlaybackBridge` to omit native playbackStatus injection, including metadata DOM reads and five-second progress messages. Filter engine, play hook, Skip detection, network configuration and account store remain unchanged. Use a fresh app launch, compare separately from the network-rule argument. During isolation native playback state/history/progress can be incomplete; this is not a production mode. Other providers and Release unchanged. No native compile or device validation performed.

Review existing recovery UI and provide explicit user-controlled recovery for stalled Prime playback without automatic seeking, speed changes or reload loops. Native/device validation pending.
