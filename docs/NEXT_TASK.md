# Next Task

## QF-PRIME-STALL-011 — instrumentation isolation

Prime does not support app-initiated PiP. Its presentation-stop callback now leaves playback to the provider instead of scheduling the generic delayed pause of every video. Park and unpark cancel any pending Prime PiP close task; explicit park/shutdown suspension is retained. The observed foreground stall preceded park, so this is a defensive lifecycle change, not a confirmed fix. Other providers unchanged. Build/tests deferred.

Review Prime-only media hook and bridge polling overhead. Add a Debug-only comparison path for minimal instrumentation; keep provider playback and supported Skip controls intact, preserve other providers. Native/device validation pending.
