package app.quietfeed.firetv

import java.util.Locale

/** Presentation only: never alters the provider's playback position. */
data class TransportStatus(val label: String, val progress: Int, val durationKnown: Boolean) {
    companion object {
        fun from(position: Double, duration: Double): TransportStatus {
            val validPosition = position.isFinite() && position >= 0 && position < 8640000
            val validDuration = duration.isFinite() && duration > 0 && duration < 8640000
            val elapsed = if (validPosition) clock(position) else "—"
            val total = if (validDuration) clock(duration) else "—"
            val progress = if (validPosition && validDuration) ((position / duration) * 1000).toInt().coerceIn(0, 1000) else 0
            return TransportStatus("$elapsed / $total", progress, validDuration && validPosition)
        }
        private fun clock(value: Double): String {
            val s = value.toLong()
            return if (s >= 3600) String.format(Locale.US, "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
            else String.format(Locale.US, "%d:%02d", s / 60, s % 60)
        }
    }
}
