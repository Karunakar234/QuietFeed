# Blocking

**Purpose:** Explain and configure QuietFeed-scoped navigation/content controls and local rule status.

**Implementation:** `BlockingScreen` in `ControlCenterScreens.swift` derives status from actual enabled rules/platforms and links to supported configuration. Rule enforcement remains in `NavigationGuard`, `RuleStore`, and `FilterEngine.js`.

**Flow:** stored toggles/rules → accurate status summary → WebModel enforcement/events → local counts where recorded.

**Dependencies/interfaces:** Filters, Usage/insights stores, platform registry.

**Limits:** not a VPN, DNS blocker, Safari content blocker, or system-wide protection. Activity data is only what QuietFeed records; no fabricated totals.

**Tests:** rule and navigation tests plus JS fixtures. Manual verification should include allowed auth redirects, unsafe schemes, exceptions, and disabled state.

**Pending:** final terminology/security audit and physical provider checks.
