package app.quietfeed.firetv

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

/**
 * What the iOS app keeps in SwiftData and @AppStorage: onboarding, which platforms are on the
 * home screen, each platform's filter switches, and this week's count of filtered items.
 */
class Prefs(context: Context) {
    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences("quietfeed", Context.MODE_PRIVATE)

    var didOnboard: Boolean
        get() = prefs.getBoolean("didOnboard", false)
        set(value) = prefs.edit().putBoolean("didOnboard", value).apply()

    /** The one-time remote tip on a platform screen. */
    var sawTvTip: Boolean
        get() = prefs.getBoolean("sawTvTip", false)
        set(value) = prefs.edit().putBoolean("sawTvTip", value).apply()

    /** Page size per platform: -1 smaller, 0 standard, 1 larger. */
    fun pageSize(platformId: String): Int = prefs.getInt("size.$platformId", 0)

    fun setPageSize(platformId: String, size: Int) {
        prefs.edit().putInt("size.$platformId", size.coerceIn(-1, 1)).apply()
    }

    fun launcherSearchHistory(): List<String> {
        val raw = prefs.getString("search.launcher", "[]") ?: "[]"
        val array = try { JSONArray(raw) } catch (_: org.json.JSONException) { return emptyList() }
        return (0 until minOf(array.length(), 10)).mapNotNull { index ->
            array.optJSONObject(index)?.optString("query")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 200 }
        }.distinct()
    }

    fun recordLauncherSearch(raw: String) {
        val query = LocalSearch.normalize(raw) ?: return
        val previous = try { JSONArray(prefs.getString("search.launcher", "[]")) } catch (_: org.json.JSONException) { JSONArray() }
        val next = JSONArray().put(JSONObject().put("query", query).put("timestamp", System.currentTimeMillis()))
        for (index in 0 until minOf(previous.length(), 10)) {
            val item = previous.optJSONObject(index) ?: continue
            val value = item.optString("query").trim()
            if (value.isEmpty() || value.length > 200 || value.equals(query, ignoreCase = true)) continue
            if (next.length() >= 10) break
            next.put(JSONObject().put("query", value).put("timestamp", item.optLong("timestamp")))
        }
        prefs.edit().putString("search.launcher", next.toString()).apply()
    }

    fun clearLauncherSearchHistory() {
        prefs.edit().remove("search.launcher").apply()
    }

    fun playbackHistory(): List<PlaybackRecord> {
        val array = try { JSONArray(prefs.getString("history.media", "[]")) } catch (_: org.json.JSONException) { return emptyList() }
        return (0 until minOf(array.length(), 100)).mapNotNull { index ->
            val item = array.optJSONObject(index) ?: return@mapNotNull null
            val platform = item.optString("platform")
            val url = SavedLink.canonical(platform, item.optString("url")) ?: return@mapNotNull null
            val duration = item.optDouble("duration").takeIf { it.isFinite() && it > 0 }
            val position = item.optDouble("position").takeIf { it.isFinite() && it >= 0 && duration != null && it <= duration }
            PlaybackRecord(platform, url, item.optString("title").take(180), position, duration, item.optLong("updated"))
        }.distinctBy { it.platformId to it.url }
    }

    fun recordPlayback(record: PlaybackRecord) {
        val url = SavedLink.canonical(record.platformId, record.url) ?: return
        val previous = playbackHistory()
        val old = previous.firstOrNull { it.platformId == record.platformId && it.url == url }
        val duration = record.duration?.takeIf { it.isFinite() && it > 0 }
        val position = record.position?.takeIf { it.isFinite() && it >= 0 && duration != null && it <= duration }
        val next = record.copy(url = url, title = record.title.take(180),
            position = position ?: old?.position, duration = if (position != null) duration else old?.duration)
        val array = JSONArray()
        (listOf(next) + previous.filterNot { it.platformId == next.platformId && it.url == url }).take(100).forEach {
            array.put(JSONObject().put("platform", it.platformId).put("url", it.url).put("title", it.title)
                .put("position", it.position ?: JSONObject.NULL).put("duration", it.duration ?: JSONObject.NULL)
                .put("updated", it.updatedAt))
        }
        prefs.edit().putString("history.media", array.toString()).apply()
    }

    fun removePlayback(platformId: String, url: String) {
        val canonical = SavedLink.canonical(platformId, url) ?: return
        val remaining = playbackHistory().filterNot { it.platformId == platformId && it.url == canonical }
        val array = JSONArray()
        remaining.forEach {
            array.put(JSONObject().put("platform", it.platformId).put("url", it.url).put("title", it.title)
                .put("position", it.position ?: JSONObject.NULL).put("duration", it.duration ?: JSONObject.NULL)
                .put("updated", it.updatedAt))
        }
        prefs.edit().putString("history.media", array.toString()).apply()
    }

    fun clearPlaybackHistory() { prefs.edit().remove("history.media").apply() }

    fun savedLinks(): List<SavedLink> {
        val array = try { JSONArray(prefs.getString("library.links", "[]")) } catch (_: org.json.JSONException) { return emptyList() }
        return (0 until minOf(array.length(), 200)).mapNotNull { index ->
            val item = array.optJSONObject(index) ?: return@mapNotNull null
            val platform = item.optString("platform")
            val url = SavedLink.canonical(platform, item.optString("url")) ?: return@mapNotNull null
            SavedLink(platform, url, item.optString("title").take(180), item.optString("collection", "Watch Later").take(60))
        }.distinctBy { it.platformId to it.url }
    }

    private fun writeLinks(items: List<SavedLink>) {
        val array = JSONArray()
        items.take(200).forEach { item ->
            array.put(JSONObject().put("platform", item.platformId).put("url", item.url)
                .put("title", item.title).put("collection", item.collection))
        }
        prefs.edit().putString("library.links", array.toString()).apply()
    }

    fun saveLink(item: SavedLink): Boolean {
        val url = SavedLink.canonical(item.platformId, item.url) ?: return false
        val existing = savedLinks()
        if (existing.any { it.platformId == item.platformId && it.url == url }) return true
        if (existing.size >= 200) return false
        writeLinks(listOf(item.copy(url = url, title = item.title.take(180))) + existing)
        return true
    }

    fun removeLink(item: SavedLink) {
        writeLinks(savedLinks().filterNot { it.platformId == item.platformId && it.url == item.url })
    }

    fun moveLink(item: SavedLink, name: String) {
        val collection = name.trim().take(60).ifEmpty { "Watch Later" }
        writeLinks(savedLinks().map { if (it.platformId == item.platformId && it.url == item.url) it.copy(collection = collection) else it })
    }

    fun isFavorite(platformId: String): Boolean = prefs.getBoolean("favorite.$platformId", false)

    fun setFavorite(platformId: String, favorite: Boolean) {
        prefs.edit().putBoolean("favorite.$platformId", favorite).apply()
    }

    fun lastOpened(platformId: String): Long = prefs.getLong("opened.$platformId", 0L)

    fun recordOpened(platformId: String) {
        prefs.edit().putLong("opened.$platformId", System.currentTimeMillis()).apply()
    }

    /** Remove obsolete restrictions without touching media history, filters or provider sessions. */
    fun removeLegacyFocusSettings() {
        val keys = prefs.all.keys.filter { it.startsWith("focus.") || it.startsWith("launch.day.") || it.startsWith("launch.count.") || it.startsWith("launch.limit.") }
        if (keys.isNotEmpty()) {
            val editor = prefs.edit()
            keys.forEach { editor.remove(it) }
            editor.apply()
        }
    }

    fun isEnabled(platformId: String): Boolean = prefs.getBoolean("enabled.$platformId", false)

    fun setEnabled(platformId: String, enabled: Boolean) {
        prefs.edit().putBoolean("enabled.$platformId", enabled).apply()
    }

    fun toggles(platformId: String): Map<String, Boolean> {
        val text = prefs.getString("toggles.$platformId", null) ?: return emptyMap()
        val json = JSONObject(text)
        return json.keys().asSequence().associateWith { json.getBoolean(it) }
    }

    fun setToggle(platformId: String, key: String, on: Boolean) {
        val next = toggles(platformId) + (key to on)
        prefs.edit().putString("toggles.$platformId", JSONObject(next).toString()).apply()
    }

    // MARK: Weekly insights (Monday-start week, as the iOS app's ISO calendar)

    /** Items filtered on each day of the current week, Monday first. */
    fun dailyHidden(): IntArray {
        val counts = IntArray(7)
        if (prefs.getString("insights.week", null) != currentWeekStart()) return counts
        val saved = try { JSONArray(prefs.getString("insights.counts", "[]")) } catch (_: org.json.JSONException) { return counts }
        for (i in 0 until minOf(7, saved.length())) counts[i] = saved.optInt(i, 0).coerceIn(0, Int.MAX_VALUE / 7)
        return counts
    }

    fun totalHidden(): Int = dailyHidden().sum()

    fun providerHidden(platformId: String): Int {
        if (prefs.getString("insights.provider.week", null) != currentWeekStart()) return 0
        val saved = try { JSONObject(prefs.getString("insights.providers", "{}") ?: "{}") } catch (_: org.json.JSONException) { return 0 }
        return saved.optInt(platformId, 0).coerceAtLeast(0)
    }

    @Synchronized
    fun recordHidden(count: Int, platformId: String? = null) {
        if (count !in 1..10000) return
        val week = currentWeekStart()
        val counts = dailyHidden()
        val day = todayIndex()
        counts[day] = (counts[day].toLong() + count).coerceAtMost((Int.MAX_VALUE / 7).toLong()).toInt()
        val editor = prefs.edit()
            .putString("insights.week", week)
            .putString("insights.counts", JSONArray(counts.toList()).toString())
        if (platformId != null) {
            val saved = if (prefs.getString("insights.provider.week", null) == week) {
                try { JSONObject(prefs.getString("insights.providers", "{}") ?: "{}") } catch (_: org.json.JSONException) { JSONObject() }
            } else JSONObject()
            saved.put(platformId, (saved.optInt(platformId, 0).coerceAtLeast(0).toLong() + count).coerceAtMost(Int.MAX_VALUE.toLong()).toInt())
            editor.putString("insights.provider.week", week).putString("insights.providers", saved.toString())
        }
        editor.apply()
    }

    fun resetInsights() {
        prefs.edit().remove("insights.week").remove("insights.counts")
            .remove("insights.provider.week").remove("insights.providers").apply()
    }

    /** Back to first launch: every switch, every platform, onboarding and insights. */
    fun resetAll() {
        prefs.edit().clear().apply()
    }

    /** Monday of this week as yyyy-mm-dd. java.time isn't on Fire OS 6 (Android 7.1). */
    private fun currentWeekStart(): String {
        val cal = Calendar.getInstance()
        cal.add(Calendar.DAY_OF_MONTH, -todayIndex())
        return String.format(Locale.US, "%04d-%02d-%02d", cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))
    }

    /** 0 for Monday through 6 for Sunday. */
    private fun todayIndex(): Int = (Calendar.getInstance().get(Calendar.DAY_OF_WEEK) + 5) % 7
}
