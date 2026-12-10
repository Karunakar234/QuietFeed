# Next Task

## QF-GLOBAL-SKIPPER-004 — generic player lifecycle and performance review

Phase 002 regression fixtures `605125d` cover scoped player discovery and enabled controls. Phase 003 source `d70996b` bounds generic press-only Skip attempts to one per observed break, resets tracking when the ad ends or scoped media disappears, and leaves Prime and dedicated YouTube paths unchanged. Fixtures `663bc95` cover persistent ads, replacement controls and reuse after a detected boundary. No builds or tests manually executed; live behavior remains unverified. A continuous multi-ad pod may receive only one attempt by design.

Next: inspect repeated generic player discovery and stale references, then review app-wide WebView/session lifecycle, memory, accessibility, navigation and Fire TV backlog. Implement only confirmed bounded improvements. Preserve Obsidian Glass, authentication, Prime DEBUG-only experimental mode and YouTube/YouTube Music. No builds, test execution or manual CI until authorized; automatic CI may run on pushes. Do not claim universal ad removal.
