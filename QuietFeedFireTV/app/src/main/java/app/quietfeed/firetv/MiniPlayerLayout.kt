package app.quietfeed.firetv

/** Bounds for the existing custom video surface. No system overlay or second player. */
object MiniPlayerLayout {
    fun fit(width: Int, height: Int, margin: Int): Pair<Int, Int>? {
        if (width <= 0 || height <= 0 || margin < 0) return null
        val availableWidth = width.toLong() - 2L * margin
        val availableHeight = height.toLong() - 2L * margin
        if (availableWidth <= 0 || availableHeight <= 0) return null
        val w = minOf(width.toLong() * 35 / 100, availableWidth, availableHeight * 16 / 9)
        val h = w * 9 / 16
        return if (w > 0 && h > 0) w.toInt() to h.toInt() else null
    }
}
