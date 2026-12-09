package app.quietfeed.firetv

object FocusPolicy {
    fun focusBlocked(master: Boolean, platform: Boolean, remainingMs: Long): Boolean =
        master && platform && remainingMs > 0
    fun limitReached(limit: Int, count: Int): Boolean = limit > 0 && count >= limit
}
