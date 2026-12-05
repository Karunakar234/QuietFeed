# Next Task

## Current Phase
Phase 11 — Security and Stability Audit

## Task ID
QF-PRIV-001

## Objective
Inventory required-reason APIs and determine whether each app/extension target needs a PrivacyInfo.xcprivacy manifest.

## Relevant Files
`QuietFeed`, `QuietFeedWidgets`, `QuietFeedShare`, App Group storage helpers, target privacy manifests, `docs/SECURITY.md`.

## Required Changes
Search for Apple's required-reason API categories in each target, map every use to an approved reason, and prepare the smallest accurate manifest changes. Do not add declarations without code evidence.

## Acceptance Criteria
Every required-reason API use is mapped to a target and reason; manifests contain no speculative declarations; all affected targets build.

## Required Tests
Build-for-testing and focused shared-storage/privacy tests. Validate plist syntax and target membership.

## Known Constraints
Privacy declarations must reflect actual code and Apple documentation. Do not include credentials, browsing data, or unsupported collection claims.

## Previous Task Result
Security settings audit completed without build-setting or entitlement changes. Build passed; focused tests passed 40/40. Static analysis was blocked by preview-macro sandbox loading.

## Next Recommended Task
QF-RELEASE-001 release-readiness closure after privacy-manifest work and pending device verification.
