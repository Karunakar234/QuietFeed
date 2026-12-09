package app.quietfeed.firetv

data class PlaybackRecord(val platformId: String, val url: String, val title: String,
    val position: Double?, val duration: Double?, val updatedAt: Long) {
    val percent: Int? get() = if (position != null && position.isFinite() && position >= 0 && duration != null && duration.isFinite() && duration > 0)
        ((position / duration) * 100).toInt().coerceIn(0, 100) else null
}
