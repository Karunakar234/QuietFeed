package app.quietfeed.firetv

import org.json.JSONObject

/**
 * Receives FilterEngine.js's messages. On iOS they arrive through
 * window.webkit.messageHandlers.stillfeed; on Android a small shim forwards them here.
 * Only the "hidden" count is acted on, as in the iOS app.
 */
class PageBridge(private val prefs: Prefs, private val platformId: String) {
    /** Newer WebViews deliver through a web message listener, which has already checked the origin. */
    fun handle(json: String) {
        if (json.length > 4096) return
        val message = try { JSONObject(json) } catch (e: Exception) { return }
        if (message.optString("type") == "hidden") {
            val count = message.optInt("count", 0)
            if (count in 1..10000) prefs.recordHidden(count, platformId)
        }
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
