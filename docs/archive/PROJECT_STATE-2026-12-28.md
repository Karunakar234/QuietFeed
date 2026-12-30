# Project State archive (2026-12-28)

## Playback ownership fixes (2026-12-28)

Music controls now reject competing track titles even when Media Session still supplies metadata. Interruption recovery revalidates the page, source and sole eligible media element after an asynchronous play result; superseded attempts stop without retrying or publishing a paused state for replacement playback. Playlist-collapse polling now stops on navigation. These changes have local JavaScript regression coverage; live YouTube Music inspection (QF-249), phone calls, native tests and iPad acceptance remain open. The landscape footer review found no proven width defect at the existing 640 pt threshold; two geometry regression tests were added, not run on this Linux host.

## Provider pages in landscape (2026-12-28)

Provider pages now use the full screen width in iPhone landscape. Before, a page stopped at the side safe areas and the app background showed as strips beside it and beside the footer band. The header and footer stay centred, and pages keep their own content clear of the Dynamic Island. Checked on the iPhone 18 Pro simulator (YouTube feed, Instagram, both landscape orientations, portrait). The YouTube watch page in landscape now hides the footer and narrows the page so YouTube's player, its seek bar and its full-screen button fit below the header. On playlists the player ends where YouTube's Next bar starts, and YouTube's playlist panel is collapsed once if it opens expanded. A Back button sits in the free side area. Single videos and Mixes were checked in the simulator; no physical device yet.
