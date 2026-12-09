package app.quietfeed.firetv

/** Conservative columns for typical 720p/1080p TV logical widths. */
object TvLayout {
    fun shelfCardWidth(widthDp: Int): Int = ((widthDp.coerceAtLeast(320) - 112) / columns(widthDp) - 16).coerceIn(132, 280)

    fun columns(widthDp: Int): Int = when {
        widthDp >= 1100 -> 4
        widthDp >= 720 -> 3
        else -> 2
    }
}
