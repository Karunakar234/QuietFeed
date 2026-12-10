# Next Task

## QF-PRIME-STALL-010 — media suspension review

Prime Debug main WebView supports the launch argument `-QFPrimeNoNetworkRules` to omit global native content-rule installation for an A/B playback comparison. Default and Release retain existing rules; other providers are unchanged. Fixed QF-PRIME-CONFIG logs report the rule-installation choice, gesture mask, AirPlay and (non-macOS) inline/PiP settings. This does not disable JavaScript filters, affect account storage or change playback settings. No build/device validation performed. Compare the same title on the same environment with and without the argument; then review suspension paths. Root cause remains unknown.

Verify shutdown, park/unpark, PiP and foreground callbacks against the captured stall timeline; do not change protected media or working providers. Native validation remains deferred at owner request.
