# Project State archive (2026-12-22)

## Search reliability follow-up — 2026-12-22

Following QF-246, the native Search action now submits independently of autocomplete, reuses the active provider WebView where available, and tracks search navigation for local history. Cancellation is request-scoped; the bridge rejects replaced fields and stale requests, retries transient unavailable/stale replies once, and uses text plus row identity to detect refreshed suggestions. Unchanged rows after a changed query are conservatively rejected. The YouTube skin recognizes current and legacy search-box markup, and recommendation shelf filtering protects /results as well as /search.

Regression fixtures cover multilingual URL encoding, empty/unavailable suggestions, late cancellation, search-route protection, identical refreshed rows and replaced search fields. Implementation commits include 072453b, d46699e, 282fbea, 5934101, 5fc7669, 7563666 and dffc96f. Builds and test execution were deferred during this implementation sequence; these changes are not a release-readiness claim.

### Verification gate

- On signed-in iPhone and simulator, test English, Telugu, Hindi and punctuation queries on both providers; confirm suggestions, direct results even when suggestions are empty, filters and pagination.
- Exercise rapid typing, retry, cancel, provider handoff, Back navigation, portrait/landscape, keyboard and VoiceOver.
- Confirm account isolation, local history preferences, no persisted suggestion text, and no unexpected navigation or playback resets. Continuous playback across provider navigation is provider-dependent.
- Run the existing JavaScript suite and Swift tests on a supported Xcode host; investigate failures before declaring search complete.
- DOM identity is a heuristic, not proof of response-query association; identical reused rows may be rejected. Signed-in WKWebView behavior remains unverified.
