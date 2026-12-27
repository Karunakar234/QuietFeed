package app.quietfeed.firetv

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

private fun Context.store(): SharedPreferences =
    applicationContext.getSharedPreferences("quietfeed", Context.MODE_PRIVATE)

/** FocusSessionStore: a timed session, kept as its end time so it survives the app being closed. */
class FocusStore(context: Context, private val now: () -> Long = System::currentTimeMillis) {
    private val prefs = context.store()

    var blocksPlatforms: Boolean
        get() = prefs.getBoolean("focusBlocksQuietFeedPlatforms", true)
        set(value) = prefs.edit().putBoolean("focusBlocksQuietFeedPlatforms", value).apply()

    private val end: Long get() = prefs.getLong("focusSessionEndDate", 0)
    private val paused: Long get() = prefs.getLong("focusPausedRemaining", 0)

    val isActive: Boolean get() = end > now()
    val isPaused: Boolean get() = !isActive && paused > 0
    val isBlocking: Boolean get() = isActive && blocksPlatforms
    val remainingMs: Long get() = if (isPaused) paused else maxOf(0, end - now())
    val lengthMs: Long get() = prefs.getLong("focusLength", 0)

    fun start(minutes: Int) {
        val length = maxOf(1, minutes) * 60_000L
        prefs.edit().putLong("focusSessionEndDate", now() + length).putLong("focusLength", length).remove("focusPausedRemaining").apply()
    }

    fun pause() {
        if (!isActive) return
        prefs.edit().putLong("focusPausedRemaining", remainingMs).remove("focusSessionEndDate").apply()
    }

    fun resume() {
        if (!isPaused) return
        prefs.edit().putLong("focusSessionEndDate", now() + paused).remove("focusPausedRemaining").apply()
    }

    fun stop() = prefs.edit().remove("focusSessionEndDate").remove("focusPausedRemaining").remove("focusLength").apply()
}

/** UsageStore: when each platform was open in QuietFeed. Never page titles or addresses. */
class UsageStore(context: Context, private val now: () -> Long = System::currentTimeMillis) {
    data class Record(val platformId: String, val start: Long, val end: Long) {
        val duration: Long get() = maxOf(0, end - start)
    }

    enum class Range(val title: String) { TODAY("Today"), WEEK("Week"), MONTH("Month"), ALL("All Time") }

    private val prefs = context.store()

    val records: List<Record> by lazy {
        val saved = JSONArray(prefs.getString("usage.records", "[]"))
        (0 until saved.length()).map { saved.getJSONArray(it) }.map { Record(it.getString(0), it.getLong(1), it.getLong(2)) }
    }

    fun add(platformId: String, start: Long) {
        val end = now()
        if (end - start < 1000) return
        // Read again: another screen may have written since this store was made.
        val saved = JSONArray(prefs.getString("usage.records", "[]"))
        saved.put(JSONArray().put(platformId).put(start).put(end))
        val kept = JSONArray()
        for (i in maxOf(0, saved.length() - MAX_RECORDS) until saved.length()) kept.put(saved.get(i))
        prefs.edit().putString("usage.records", kept.toString()).apply()
    }

    fun startOf(range: Range): Long {
        val cal = Calendar.getInstance().apply { timeInMillis = now(); midnight() }
        when (range) {
            Range.TODAY -> {}
            Range.WEEK -> cal.add(Calendar.DAY_OF_MONTH, -((cal.get(Calendar.DAY_OF_WEEK) + 5) % 7))
            Range.MONTH -> cal.set(Calendar.DAY_OF_MONTH, 1)
            Range.ALL -> return 0
        }
        return cal.timeInMillis
    }

    fun records(range: Range): List<Record> = startOf(range).let { from -> records.filter { it.end >= from } }

    /** Time per day for the chart: every day of the range up to today, at most the last 31. */
    fun daily(range: Range): List<Pair<Long, Long>> {
        val shown = records(range)
        val today = Calendar.getInstance().apply { timeInMillis = now(); midnight() }
        val first = when (range) {
            Range.ALL -> minOf(shown.minOfOrNull { it.start } ?: today.timeInMillis, today.timeInMillis - 6 * DAY)
            else -> startOf(range)
        }
        val totals = shown.groupBy { day(it.start) }.mapValues { (_, list) -> list.sumOf { it.duration } }
        val cal = Calendar.getInstance().apply { timeInMillis = maxOf(first, today.timeInMillis - 30 * DAY); midnight() }
        val days = mutableListOf<Pair<Long, Long>>()
        while (cal.timeInMillis <= today.timeInMillis) {
            days += cal.timeInMillis to (totals[cal.timeInMillis] ?: 0L)
            cal.add(Calendar.DAY_OF_MONTH, 1)
        }
        return days
    }

    fun lastOpened(platformId: String): Long = records.lastOrNull { it.platformId == platformId }?.end ?: 0

    fun reset() = prefs.edit().remove("usage.records").apply()

    private fun day(time: Long): Long = Calendar.getInstance().apply { timeInMillis = time; midnight() }.timeInMillis

    private fun Calendar.midnight() {
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }

    companion object {
        private const val DAY = 86_400_000L
        private const val MAX_RECORDS = 1500

        /** "2h 05m", "14 min" or "0 min". */
        fun format(ms: Long): String {
            val minutes = (ms + 30_000) / 60_000
            return if (minutes >= 60) "${minutes / 60}h ${(minutes % 60).toString().padStart(2, '0')}m" else "$minutes min"
        }
    }
}

/** One YouTube video QuietFeed can reopen: real history or a save, never an invented entry. */
data class Video(
    val platformId: String,
    val id: String,
    val title: String,
    val creator: String,
    val position: Double,
    val duration: Double,
    val at: Long,
) {
    val progress: Double get() = if (duration > 0) (position / duration).coerceIn(0.0, 1.0) else 0.0
    val remaining: Double get() = maxOf(0.0, duration - position)
    val thumbnail: String get() = "https://i.ytimg.com/vi/$id/hqdefault.jpg"

    fun toJson(): JSONObject = JSONObject().put("p", platformId).put("v", id).put("title", title).put("by", creator)
        .put("t", position).put("d", duration).put("at", at)

    companion object {
        private val ID = Regex("[A-Za-z0-9_-]{11}")
        fun isId(value: String) = ID.matches(value)

        fun of(json: JSONObject) = Video(
            json.getString("p"), json.getString("v"), json.optString("title"), json.optString("by"),
            json.optDouble("t", 0.0), json.optDouble("d", 0.0), json.optLong("at"),
        )
    }
}

/** Continue Watching and Watch Later. Stored only on this Fire TV. */
class LibraryStore(context: Context) {
    private val prefs = context.store()

    private fun read(key: String): List<Video> {
        val saved = JSONArray(prefs.getString(key, "[]"))
        return (0 until saved.length()).map { Video.of(saved.getJSONObject(it)) }
    }

    private fun write(key: String, videos: List<Video>) =
        prefs.edit().putString(key, JSONArray().apply { videos.forEach { put(it.toJson()) } }.toString()).apply()

    val history: List<Video> get() = read("library.history")
    val saved: List<Video> get() = read("library.saved")

    /** Started, not nearly finished, and long enough to be worth resuming. */
    fun resumable(): List<Video> = history.filter { it.duration > 60 && it.position >= 10 && it.progress < 0.95 }

    fun record(video: Video) = write("library.history", (listOf(video) + history.filter { it.id != video.id }).take(40))
    fun removeHistory(id: String) = write("library.history", history.filter { it.id != id })
    fun isSaved(id: String) = saved.any { it.id == id }
    fun save(video: Video) = write("library.saved", (listOf(video) + saved.filter { it.id != video.id }).take(200))
    fun unsave(id: String) = write("library.saved", saved.filter { it.id != id })
    fun clearHistory() = write("library.history", emptyList())
}
