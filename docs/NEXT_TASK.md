# Next Task

## Current Phase
Phase 11 — Security and Stability Audit

## Task ID
QF-SEC-001

## Objective
Audit and stage the highest-value Xcode security hardening that can be enabled without changing runtime behavior or breaking extension targets.

## Relevant Files
`xcode-security-settings-plan.md`, project build settings, entitlements, privacy manifests, `NavigationGuard.swift`, `docs/SECURITY.md`.

## Required Changes
Verify the existing hardening plan against current target settings. Enable only low-risk compiler/analyzer diagnostics in a focused stage, build all affected targets, run relevant tests, and document warnings or blockers.

## Acceptance Criteria
No signing or entitlement changes; app, widget, and Share Extension build; new warnings are resolved or recorded; privacy/session behavior remains unchanged.

## Required Tests
Build-for-testing, relevant security/navigation tests, and static analysis where supported. Record exact results.

## Known Constraints
Use the staged security plan and request approval before signing, entitlement, capability, or destructive configuration changes.

## Previous Task Result
Performance benchmarks passed 3/3 with recorded simulator values. Instruments CLI could not connect to CoreSimulatorService, so live WebKit, hang, allocation, leak, and energy traces remain pending.

## Next Recommended Task
QF-RELEASE-001 release-readiness closure after security audit and pending device verification.
