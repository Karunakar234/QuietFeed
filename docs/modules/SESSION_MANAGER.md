# Session Manager

**Purpose:** Reuse a bounded number of provider/account WebViews while preserving safe restoration and protecting active media.

**Implementation:** `PlayerSession` owns cached `WebModel` instances and summaries. `BrowserSessionEngine.swift` supplies lifecycle states, generation checks, pool policy, and preferences. `BrowserSessionScreens.swift` provides switcher/settings. Default cache is 2, configurable 1–5; eviction excludes pinned/playing/private candidates as policy dictates.

**Flow:** platform/account key → reuse or create → active/background state → persist sanitized restoration summary → LRU eviction/shutdown on limit or memory warning.

**Dependencies/interfaces:** account UUID data stores, playback owner, UserDefaults, WebModel shutdown, memory notifications.

**Limits:** terminated WebViews restore by safe URL/metadata, not full internal state. Snapshot previews are limited. Memory savings are not yet measured.

**Tests:** `BrowserSessionEngineTests` covers transitions, eviction, bounds, sanitized restoration, and 100 deterministic switches.

**Pending:** physical switching stress, memory pressure, snapshot privacy, current Instruments measurements.
