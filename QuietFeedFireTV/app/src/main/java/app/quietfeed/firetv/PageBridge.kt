package app.quietfeed.firetv

import android.webkit.JavascriptInterface
import org.json.JSONObject

/**
 * Receives FilterEngine.js's messages. On iOS they arrive through
 * window.webkit.messageHandlers.stillfeed; on Android a small shim forwards them here.
 * The "hidden" count is acted on, as in the iOS app, and History.js's "playback" and "idle".
 */
class PageBridge(private val prefs: Prefs, private val platformId: String, private val library: LibraryStore) {
    /** The video on screen now, for the menu's Save to Watch Later. */
    @Volatile var current: Video? = null
        private set

    /** Older WebViews: called through addJavascriptInterface. */
    @JavascriptInterface
    fun postMessage(json: String) = handle(json)

    /** Newer WebViews deliver through a web message listener, which has already checked the origin. */
    fun handle(json: String) {
        val message = try { JSONObject(json) } catch (e: Exception) { return }
        when (message.optString("type")) {
            "hidden" -> prefs.recordHidden(message.optInt("count", 0))
            "playback" -> recordPlayback(message)
            "idle" -> current = null
        }
    }

    private fun recordPlayback(message: JSONObject) {
        val id = message.optString("v")
        if (!Video.isId(id)) return
        val known = current?.takeIf { it.id == id }
        val video = Video(
            platformId, id,
            title = message.optString("title").take(200).ifEmpty { known?.title.orEmpty() },
            creator = message.optString("author").take(100).ifEmpty { known?.creator.orEmpty() },
            position = message.optDouble("t", 0.0).coerceAtLeast(0.0),
            duration = message.optDouble("d", 0.0).coerceAtLeast(0.0),
            at = System.currentTimeMillis(),
        )
        current = video
        library.record(video)
    }

    companion object {
        const val NAME = "QuietFeedAndroid"

        /** Gives the engine the iOS-shaped message handler it posts to. */
        val SHIM = """
(function () {
  if (!window.$NAME) return;
  var bridge = window.$NAME;
  var handlers = { stillfeed: { postMessage: function (msg) {
    try { bridge.postMessage(JSON.stringify(msg)); } catch (e) {}
  } } };
  try {
    if (!window.webkit) window.webkit = {};
    window.webkit.messageHandlers = handlers;
  } catch (e) {}
})();
"""
    }
}
