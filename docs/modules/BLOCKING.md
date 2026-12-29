# Blocking

## Modes (2026-12-29)

`QuietModeStore` (`Models/QuietModes.swift`) holds the modes and decides which is on: the person's choice until the next scheduled start or end, otherwise the first scheduled mode in the list. `QuietModeRunner` on RootView passes the result to `RuleStore.addsCalmFilters`, `TimePromiseStore.isOnByMode` and `FeedEndSettings.isOnByMode`, which add to the person's settings and are never saved as them. `TimePromiseGate` shows the "Not part of" cover for apps the mode leaves out, so every way in is covered. Modes are not a parental lock and never touch Approved Channels.

## Quiet limits (2026-12-28)

- **Time Promise** (`Models/TimePromise.swift`, `Screens/TimePromiseScreens.swift`): `TimePromiseGate` on `PlatformScreen` and `BrowserTabsScreen` covers every way in. Time counts only while the platform is in front; the mini-player is neither counted nor stopped. A hold uses `pauseForListeningBreak`, `holdTabMedia` and `park`, released by `unpark(isNewVisit: false)`. Focus is checked first and keeps priority.
- **A Feed That Ends** (`Models/FeedEndSettings.swift`, `Web/Scripts/FeedEnd.js`): counts distinct posts by permalink in its own content world. Closing and reopening a platform starts a new allowance; a reload does not.
- **Approved Channels** (`Models/ApprovedChannels.swift`, `Web/Scripts/ApprovedChannels.js`): fails closed until the current video's channel id or handle is known. The page can only ask; adding a channel, or turning the feature off, needs device-owner authentication. Any new `WebModel` must be given the store. The script runs in the page's world, so page code could tamper with it. Without a device passcode the settings are not protected, and the screen says so.

**Purpose:** Explain and configure QuietFeed-scoped navigation/content controls and local rule status.

**Implementation:** `BlockingScreen` in `ControlCenterScreens.swift` derives status from actual enabled rules/platforms and links to supported configuration. Rule enforcement remains in `NavigationGuard`, `RuleStore`, and `FilterEngine.js`.

**Sapphire hero:** `SapphireShieldHero` (`Theme/SapphireDimensional.swift`) shows the protection state. Its progress is 1 while active, 0.35 when enabled and 0 when disabled, the same values the old ring used. Its orbit rings animate only while active and not under Reduce Motion or Reduced effects. It is hidden from VoiceOver; the "Protection …" text carries the state.

**Flow:** stored toggles/rules → accurate status summary → WebModel enforcement/events → local counts where recorded.

**Dependencies/interfaces:** Filters, Usage/insights stores, platform registry.

**Limits:** not a VPN, DNS blocker, Safari content blocker, or system-wide protection. Activity data is only what QuietFeed records; no fabricated totals.

**Tests:** rule and navigation tests plus JS fixtures. Manual verification should include allowed auth redirects, unsafe schemes, exceptions, and disabled state.

**Pending:** final terminology/security audit and physical provider checks.
