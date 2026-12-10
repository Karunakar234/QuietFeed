# Next Task

## QF-PRIME-SKIPPER-002 — experimental skipper validation preparation

Owner supplied a desktop Prime Ad Skipper content script, README and manifest and requested equivalent behavior. Source `548a9f4` extends player/timer recognition and adds an experimental public HTML media 16x rate request with mute/restoration, readiness gate, provider reset and stall fallback. Native `186699e` enables it only for Prime DEBUG launch argument `-QFPrimeExperimentalAcceleration`; standard official Skip remains default and Release behavior. No seeking, response modification, server enforcement workaround or duplicate 250ms polling loop. No extension badge ported. Fixtures `a83d89b` cover alternative markup, restoration and rate reset; unexecuted. Independent implementation, no extension package installed.

Next: review rate/mute ownership, replacement and failure paths; add focused fixtures if needed. No manual builds/tests per owner. When authorized, validate against existing unfiltered A/B protocol on signed-in physical iPhone. Desktop README warns server-side minimum playback time and possible terms conflicts; 16x may be unsupported or stall in WebKit. Do not claim actual acceleration or ad removal without measurements. Preserve YouTube and YouTube Music. Automatic CI may run after pushes.
