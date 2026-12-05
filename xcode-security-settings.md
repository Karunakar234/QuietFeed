# Xcode Security Settings

Security build-setting decisions for QuietFeed, verified 2026-12-04 from commit `d596fad`.

## Enabled settings

- `ENABLE_ENHANCED_SECURITY` is enabled on the QuietFeed application target. Compiler-driven protections are active.
- `ENABLE_ENHANCED_SECURITY` is enabled on QuietFeedTV. Its platform configuration needs separate release-destination verification.
- `ENABLE_ENHANCED_SECURITY` is enabled on QuietFeedWidgetsExtension at build-setting level. App extensions are not eligible for the Enhanced Security runtime entitlement family.
- `ENABLE_POINTER_AUTHENTICATION` evaluates to `YES` where Enhanced Security is enabled and the active platform supports it.
- Existing return-type, uninitialized-variable, and narrowing-conversion diagnostics remain enabled. QuietFeed currently contains Swift source only, so their C-family coverage does not affect application source.

## Not applicable

- C, C++, Objective-C, and Objective-C++ compiler/analyzer warning additions were not enabled because no project source in those languages is registered.
- QuietFeedShare and QuietFeedWidgetsExtension are app extensions; Enhanced Security runtime entitlements do not support their product type.
- QuietFeedTests and QuietFeedUITests are test bundles and are not eligible for Enhanced Security runtime entitlements.

## Deferred

- Enhanced Security runtime entitlements for QuietFeed: the build setting is enabled, but `QuietFeed/QuietFeed.entitlements` currently contains only the App Group entitlement. Adding the hardened-process keys changes the signed capability and requires explicit approval plus compatible-device testing.
- `PrivacyInfo.xcprivacy`: no privacy manifest is registered. Complete a focused required-reason API and App Store privacy inventory before adding declarations.
- Hardware memory tagging and checked pointer arithmetic: require a separate hardware-aware rollout and are not part of low-risk diagnostic hardening.
- Static analyzer closure: command-line analysis failed while loading the WidgetKit preview macro plugin under the sandbox. Retry through Xcode's Product > Analyze or after the toolchain sandbox issue is resolved.

## Verification

- Xcode build-for-testing: passed for the active scheme and its app, widget, Share Extension, and test dependencies.
- Focused navigation, native-route validation, diagnostics redaction, cleanup retry, browser-session privacy, and bundled-rule tests: 40 passed, 0 failed, 0 skipped.
- No signing, entitlement, capability, provisioning, or runtime code changes were made.
