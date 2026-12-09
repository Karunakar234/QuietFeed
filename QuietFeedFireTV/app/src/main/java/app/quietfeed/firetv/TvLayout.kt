package app.quietfeed.firetv

/** Conservative columns for typical 720p/1080p TV logical widths. */
object TvLayout {
    fun columns(widthDp: Int): Int = when {
        widthDp >= 1100 -> 4
        widthDp >= 720 -> 3
        else -> 2
    }
}
