# Next Task

## Current Phase
Phase 12 — App Store Release Readiness

## Task ID
QF-RELEASE-001

## Objective
Close the evidence-backed release checklist and identify the smallest remaining blockers for an App Store candidate.

## Relevant Files
`docs/RELEASE_CHECKLIST.md`, `docs/PROJECT_STATE.md`, `docs/TEST_STATUS.md`, target settings, entitlements, manifests, and release scheme/configuration.

## Required Changes
Audit the current release checklist against code and verified results. Validate an archive/release build where signing permits, inspect embedded extensions and manifests, and record remaining device, privacy-answer, metadata, and App Store Connect work without changing signing.

## Acceptance Criteria
Release checklist uses verified statuses; archive/build evidence is recorded; blockers have owners or exact verification steps; no unverified feature is marked ready.

## Required Tests
Release configuration build/archive validation where available, focused smoke tests, and bundle inspection.

## Known Constraints
Do not alter signing, publish, upload, or claim physical-device/App Store verification without evidence.

## Previous Task Result
Required-reason inventory completed. Three target-specific manifests validate, bundle correctly, and declare only evidenced UserDefaults reasons. Build passed; focused tests passed 14/14.

## Next Recommended Task
Resolve the highest-severity release blocker identified by this audit.
