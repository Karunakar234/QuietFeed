# Architecture Decisions

| ID | Decision | Rationale | Affected modules |
|---|---|---|---|
| ADR-001 | Obsidian Glass is the only appearance | Prevent visual/theme divergence; retain accessibility adaptations | All UI/widgets |
| ADR-002 | `PlayerSession` is the authoritative browser/playback owner | Prevent duplicate WebViews, audio, observers, and state | Browser, playback, root |
| ADR-003 | One intended active playback owner | Preserve position and prevent duplicate audio across full/mini/PiP | Playback/library |
| ADR-004 | Use native PiP only where provider/WebKit allows | Public APIs and provider restrictions are non-negotiable | Playback |
| ADR-005 | Never fabricate media metadata or metrics | Accurate UX and reporting | Library, widgets, stats, docs |
| ADR-006 | Bounded caches with memory-pressure cleanup | WKWebView and artwork are resource intensive | Sessions, images, widgets |
| ADR-007 | Store app-owned references, not provider media | Privacy, DRM, storage, and policy compliance | Library/share |
| ADR-008 | Typed centralized routes | Validate external inputs and avoid duplicate navigation systems | Root, widgets, intents, quick actions |
| ADR-009 | Versioned sanitized App Group payloads | Extensions need small offline data without credentials | Widgets/share |
| ADR-010 | Code is authoritative when docs drift | Persistent context must accelerate, not replace, source inspection | Development workflow |
