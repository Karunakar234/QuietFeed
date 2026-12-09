package app.quietfeed.firetv

data class PlaybackRecord(val platformId: String, val url: String, val title: String,
    val position: Double?, val duration: Double?, val updatedAt: Long) {
    val recordedTimeLabel: String? get() = position?.takeIf { it.isFinite() && it >= 0 && it < 8640000 }?.let {
        val seconds = it.toLong()
        java.lang.String.format(java.util.Locale.US, "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
    }
    val percent: Int? get() = if (position != null && position.isFinite() && position >= 0 && duration != null && duration.isFinite() && duration > 0)
        ((position / duration) * 100).toInt().coerceIn(0, 100) else null
}
