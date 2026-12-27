package app.quietfeed.firetv

import android.widget.LinearLayout

// Library: videos started or saved in YouTube's TV interface, kept only on this Fire TV.

fun MainActivity.libraryPage(): LinearLayout = vertical(18) {
    add(pageTitle("Library", "Videos you started or saved on YouTube, stored only on this Fire TV. Press ≡ or hold OK on a video for more."))
    val resumable = library.resumable()
    val saved = library.saved

    add(sectionTitle("Continue Watching", Symbol.PLAY, 20f))
    if (resumable.isEmpty()) add(emptyState(Symbol.PLAY_RECT, "Nothing to continue", "Start a video on YouTube in QuietFeed and it appears here with your place in it."))
    else add(grid(resumable, "continue"))

    add(sectionTitle("Watch Later", Symbol.BOOKMARK, 20f))
    if (saved.isEmpty()) add(emptyState(Symbol.BOOKMARK, "No Saved Videos", "While a video is open, press ≡ and choose Save to Watch Later."))
    else add(grid(saved, "saved"))

    val youtube = store.platform("youtube")
    if (youtube != null) add(button("Open YouTube", Symbol.PLAY, ButtonKind.PRIMARY) { open(youtube) }.key("library.youtube"), wrap())
}

private fun MainActivity.grid(videos: List<Video>, prefix: String): LinearLayout {
    var index = 0
    return tileGrid(videos, 3, 24, dp(164)) { video ->
        videoCard(video, index++, showsProgress = prefix == "continue").key("$prefix.${video.id}")
    }.apply { setPadding(dp(6), dp(8), dp(6), dp(8)) }
}
