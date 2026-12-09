package app.quietfeed.firetv

import android.annotation.SuppressLint
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.view.Gravity
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.webkit.ScriptHandler
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONArray
import org.json.JSONObject

/**
 * One platform, filtered, driven like a TV app: the Fire TV counterpart of PlatformScreen +
 * WebModel. There is no pointer anywhere.
 *
 * YouTube and YouTube Music open YouTube's own TV interface, which handles the remote itself
 * exactly as the YouTube app does; QuietFeed passes the keys through, strips ads (FilterEngine.js)
 * and Shorts (YtTv.js) from its data, and keeps Menu (≡) for its own menu.
 *
 * Other platforms (Instagram) are the site driven by TvNav.js: arrows move a highlight between
 * the things you can select, OK selects, Back goes back a page then closes. Their videos play full
 * screen with native controls: OK plays and pauses, left and right skip 10 seconds.
 */
class PlayerActivity : Activity() {

    companion object {
        const val EXTRA_PLATFORM = "platform"
        const val EXTRA_SAVED_URL = "saved_url"
        private const val SEEK_SECONDS = 10
        private const val MOVE_INTERVAL_MS = 90L
    }

    private lateinit var platform: Platform
    private lateinit var experience: Experience.InApp
    private lateinit var prefs: Prefs
    private lateinit var store: RuleStore
    private lateinit var bridge: PageBridge
    private lateinit var guard: NavigationGuard
    private lateinit var engineSource: String
    private lateinit var navSource: String
    private lateinit var viewportSource: String
    private lateinit var pageScript: String

    private lateinit var root: FrameLayout
    private lateinit var webView: WebView
    private lateinit var progress: ProgressBar
    private var splash: View? = null
    private var menu: View? = null
    private var errorView: View? = null
    private lateinit var osd: LinearLayout
    private lateinit var osdTitle: TextView
    private lateinit var osdState: TextView
    private lateinit var osdTime: TextView
    private lateinit var osdBar: ProgressBar
    private lateinit var osdAction: TextView
    private var osdPaused = false
    private var osdHasStatus = false

    private var fullscreenView: View? = null
    private var minimized = false
    private var fullscreenCallback: WebChromeClient.CustomViewCallback? = null
    private var scriptHandler: ScriptHandler? = null
    private var usesFallbackInjection = false
    private var firstLoadDone = false
    private var lastMoveAt = 0L
    private var touchDownTime = 0L
    private var rendererGone = false
    private var selectionPending = false
    private val uiHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val splashTimeout = Runnable { if (!rendererGone && !isFinishing && !isDestroyed) hideSplash() }
    private var initialHighlightPending = false
    private val initialHighlight = Runnable {
        if (activityResumed && !rendererGone && !isFinishing && !isDestroyed && menu == null && fullscreenView == null && errorView == null) {
            initialHighlightPending = false
            js("window.__qfTv && window.__qfTv.move('down');")
        }
    }

    private var playbackGeneration = 0
    private var activityResumed = false
    private var statusPending = false
    private val hideOsd = Runnable {
        if (!osdPaused || !osdHasStatus) {
            osd.visibility = View.GONE
            osd.alpha = 1f
            osd.removeCallbacks(pollOsd)
        }
    }
    private val pollOsd = object : Runnable {
        override fun run() {
            if (!activityResumed || fullscreenView == null || osd.visibility != View.VISIBLE) return
            if (!statusPending) media("status")
            osd.postDelayed(this, 1000)
        }
    }

    // MARK: Setup

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        store = RuleStore.get(this)
        prefs = Prefs(this)
        platform = intent.getStringExtra(EXTRA_PLATFORM)?.let { store.platform(it) } ?: run { finish(); return }
        bridge = PageBridge(prefs, platform.id)
        experience = Experience.of(platform.id) as? Experience.InApp ?: run { finish(); return }
        val rules = currentRules()
        guard = NavigationGuard(platform, rules)
        engineSource = asset("FilterEngine.js")
        navSource = asset(if (experience.tvInterface) "YtTv.js" else "TvNav.js")
        viewportSource = asset("Viewport.js")
        pageScript = buildPageScript(rules)

        root = FrameLayout(this).apply { setBackgroundColor(Ui.BG) }
        webView = WebView(this)
        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progressTintList = ColorStateList.valueOf(Ui.ACCENT)
            visibility = View.GONE
        }
        root.addView(webView, FrameLayout.LayoutParams(match(), match()))
        root.addView(progress, FrameLayout.LayoutParams(match(), dp(3), Gravity.TOP))
        buildOsd()
        showSplash()
        setContentView(root)

        configure(webView)
        webView.requestFocus()
        val saved = intent.getStringExtra(EXTRA_SAVED_URL)?.let { SavedLink.canonical(platform.id, it) }
        webView.loadUrl(saved?.takeIf { guard.decide(Uri.parse(it), true) == NavigationGuard.Decision.Allow } ?: home)
    }

    private val home: String get() = experience.startUrl ?: platform.baseUrl

    private fun asset(name: String) = assets.open(name).bufferedReader().use { it.readText() }

    private fun currentRules(): List<FilterRule> {
        val rules = store.enabledRules(platform.id, prefs.toggles(platform.id))
        // The mobile-site layout rules don't describe the TV interface and could hide its menus.
        return if (experience.tvInterface) rules.filter { Experience.isTvInterfaceRule(it) } else rules
    }

    /** Shorts are hidden from the TV interface's data when YouTube's "Hide Shorts" is on. */
    private fun hideShorts(): Boolean =
        store.enabledRules("youtube", prefs.toggles("youtube")).any { it.key == Experience.HIDE_SHORTS }

    private fun buildPageScript(rules: List<FilterRule>): String {
        val size = viewportWidth()?.let { "window.__qfViewportWidth = $it;\n$viewportSource\n" }.orEmpty()
        val base = size + PageBridge.SHIM + "\n" + engineSource + "\n" + bootScript(RuleStore.toEngineJson(rules)) + "\n"
        return if (experience.tvInterface) {
            val stripAds = rules.any { it.action == "skip_ads" }
            base + "window.__qfYtTvOptions = { hideShorts: ${hideShorts()}, stripAds: $stripAds };\n" + navSource
        } else {
            base + navSource + "\nwindow.__qfTv && window.__qfTv.configure({ autoFullscreen: false });"
        }
    }

    /**
     * Android runs document-start scripts before the <html> element exists (WebKit runs them just
     * after), and the engine writes its style into it on boot. So boot as soon as <html> appears:
     * the observer fires before the page's first script runs.
     */
    private fun bootScript(rulesJson: String): String = """
        (function () {
          var rules = $rulesJson;
          function boot() { window.__stillfeed && window.__stillfeed.boot(rules); }
          if (document.documentElement) { boot(); return; }
          new MutationObserver(function (_, observer) {
            if (!document.documentElement) return;
            observer.disconnect();
            boot();
          }).observe(document, { childList: true });
        })();
    """.trimIndent()

    /**
     * The layout width pages get. YouTube's TV interface is designed for a 1920-wide screen, but
     * Fire TV's web view reports half the real width, which drew it at double size; so it always
     * gets 1920, scaled by the Size setting. Sites keep their natural width unless Size changes it.
     */
    private fun viewportWidth(): Int? {
        val factor = when (prefs.pageSize(platform.id)) { -1 -> 1.25; 1 -> 0.8; else -> 1.0 }
        if (experience.tvInterface) return (1920 * factor).toInt()
        if (factor == 1.0) return null
        val metrics = resources.displayMetrics
        return (metrics.widthPixels / metrics.density * factor).toInt()
    }

    private fun applyViewportSettings(view: WebView) {
        val pinned = viewportWidth() != null
        view.settings.useWideViewPort = pinned
        view.settings.loadWithOverviewMode = pinned
        view.settings.setSupportZoom(false)
        view.settings.builtInZoomControls = false
    }

    @SuppressLint("SetJavaScriptEnabled", "RequiresFeature")
    private fun configure(view: WebView) {
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            mediaPlaybackRequiresUserGesture = false
            setSupportMultipleWindows(false) // target=_blank links load here, through the guard
            // YouTube serves its TV interface to TVs; the shared rules are written for mobile sites.
            userAgentString = if (experience.tvInterface) tvUserAgent() else mobileUserAgent()
        }
        applyViewportSettings(view)
        view.isVerticalScrollBarEnabled = false
        view.isHorizontalScrollBarEnabled = false
        if (WebViewFeature.isFeatureSupported(WebViewFeature.REQUESTED_WITH_HEADER_ALLOW_LIST)) {
            // Don't announce the app's package name to every site (Google sign-in checks it).
            WebSettingsCompat.setRequestedWithHeaderOriginAllowList(view.settings, emptySet())
        }
        CookieManager.getInstance().setAcceptThirdPartyCookies(view, true)
        installBridge(view)
        installScript(view)
        view.webViewClient = Client()
        view.webChromeClient = Chrome()
    }

    /**
     * As on iOS since the bridge was hardened, only the platform's own top-level page may report
     * to the app. The web message listener tells us the sender's origin; very old WebViews fall
     * run without native statistics reporting.
     */
    @SuppressLint("RequiresFeature", "JavascriptInterface")
    private fun installBridge(view: WebView) {
        if (WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
            try {
                WebViewCompat.addWebMessageListener(view, PageBridge.NAME, guard.messageOriginRules()) { _, message, origin, isMainFrame, _ ->
                    if (guard.isTrustedMessageOrigin(origin.host.orEmpty(), isMainFrame)) {
                        message.data?.let { bridge.handle(it) }
                    }
                }
                return
            } catch (e: IllegalArgumentException) {
                // No unscoped bridge fallback: older WebViews can still render and filter.
            }
        }
        // An unrestricted JavaScript interface cannot authenticate its calling frame.
    }

    /** Before the page's own scripts, as on iOS; very old WebViews get it as the page starts. */
    @SuppressLint("RequiresFeature")
    private fun installScript(view: WebView) {
        if (WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            scriptHandler?.remove()
            scriptHandler = WebViewCompat.addDocumentStartJavaScript(view, pageScript, guard.messageOriginRules())
        } else {
            usesFallbackInjection = true
        }
    }

    private fun chromeVersion(): String =
        Regex("Chrome/([\\d.]+)").find(WebSettings.getDefaultUserAgent(this))?.groupValues?.get(1) ?: "120.0.0.0"

    private fun mobileUserAgent(): String =
        "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/${chromeVersion()} Mobile Safari/537.36"

    /** A Chromium-based smart TV (LG webOS), whose YouTube app is this same TV interface. */
    private fun tvUserAgent(): String =
        "Mozilla/5.0 (Web0S; Linux/SmartTV) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/${chromeVersion()} Safari/537.36 WebAppManager"

    private fun js(source: String, result: ((String?) -> Unit)? = null) {
        if (!::webView.isInitialized || rendererGone || isDestroyed || isFinishing) return
        if (result == null) webView.evaluateJavascript(source, null)
        else webView.evaluateJavascript(source) { value ->
            if (!rendererGone && !isDestroyed && !isFinishing) result(value)
        }
    }

    /** evaluateJavascript hands back the JSON encoding of the result; our helpers return JSON strings. */
    private fun decodeJsonString(raw: String?): JSONObject? {
        if (raw == null || raw == "null") return null
        return try { JSONObject(JSONArray("[$raw]").getString(0)) } catch (e: Exception) { null }
    }

    // MARK: Remote

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val down = event.action == KeyEvent.ACTION_DOWN
        val up = event.action == KeyEvent.ACTION_UP
        val code = event.keyCode

        if (errorView != null) {
            if (code == KeyEvent.KEYCODE_BACK) { if (up) finish(); return true }
            return super.dispatchKeyEvent(event)
        }
        if (menu != null) {
            if (code == KeyEvent.KEYCODE_BACK || code == KeyEvent.KEYCODE_MENU) { if (up) closeMenu(); return true }
            return super.dispatchKeyEvent(event)
        }
        if (fullscreenView != null) {
            // Only the provider-supplied fullscreen surface is resized; never clone a player.
            if (!experience.tvInterface && code == KeyEvent.KEYCODE_MENU) {
                if (up) toggleMiniPlayer()
                return true
            }
            if (minimized && code == KeyEvent.KEYCODE_BACK) {
                if (up) toggleMiniPlayer()
                return true
            }
            // YouTube's TV interface drives its own player; only Back is ours, to leave full screen.
            if (experience.tvInterface && code != KeyEvent.KEYCODE_BACK) return super.dispatchKeyEvent(event)
            return fullscreenKey(event)
        }
        if (splash != null) {
            if (code == KeyEvent.KEYCODE_BACK && up) finish()
            return true
        }

        if (code == KeyEvent.KEYCODE_MENU) { if (up) openMenu(); return true }
        if (experience.tvInterface) return tvInterfaceKey(event)

        when (code) {
            KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_DPAD_RIGHT -> {
                if (down) arrow(code)
                return true
            }
            KeyEvent.KEYCODE_DPAD_CENTER, KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> {
                if (up) select()
                return true
            }
            KeyEvent.KEYCODE_BACK -> {
                if (up) { if (webView.canGoBack()) webView.goBack() else finish() }
                return true
            }
            KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE -> { if (up) media("toggle"); return true }
            KeyEvent.KEYCODE_MEDIA_PLAY -> { if (up) media("play"); return true }
            KeyEvent.KEYCODE_MEDIA_PAUSE -> { if (up) media("pause"); return true }
            KeyEvent.KEYCODE_MEDIA_REWIND -> { if (down) media("seek:-$SEEK_SECONDS"); return true }
            KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> { if (down) media("seek:$SEEK_SECONDS"); return true }
        }
        return super.dispatchKeyEvent(event)
    }

    /**
     * YouTube's TV interface reads the remote itself, as in the YouTube app: arrows, OK and the
     * media keys go straight to it. Back becomes Escape, which is its Back; leaving from its home
     * screen asks "Exit YouTube?" and closes the window, which closes this screen.
     */
    private fun tvInterfaceKey(event: KeyEvent): Boolean {
        if (!webView.hasFocus()) webView.requestFocus()
        if (event.keyCode == KeyEvent.KEYCODE_BACK) {
            webView.dispatchKeyEvent(KeyEvent(event.downTime, event.eventTime, event.action, KeyEvent.KEYCODE_ESCAPE, event.repeatCount))
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    private fun arrow(code: Int) {
        val dir = when (code) {
            KeyEvent.KEYCODE_DPAD_UP -> "up"
            KeyEvent.KEYCODE_DPAD_DOWN -> "down"
            KeyEvent.KEYCODE_DPAD_LEFT -> "left"
            else -> "right"
        }
        // Holding an arrow repeats fast; one step per interval keeps the page smooth.
        val now = SystemClock.uptimeMillis()
        if (now - lastMoveAt < MOVE_INTERVAL_MS) return
        lastMoveAt = now
        js("window.__qfTv && window.__qfTv.move('$dir');")
    }

    /** Taps the highlighted item, natively, so the site sees a real gesture. */
    private fun select() {
        if (selectionPending || rendererGone || !activityResumed) return
        selectionPending = true
        val generation = playbackGeneration
        js("window.__qfTv ? window.__qfTv.activate() : null") { raw ->
            if (generation != playbackGeneration || rendererGone || !activityResumed || isDestroyed || isFinishing) return@js
            selectionPending = false
            val target = decodeJsonString(raw) ?: return@js
            @Suppress("DEPRECATION")
            val scale = webView.scale
            val x = (target.optDouble("x") * scale).toFloat()
            val y = (target.optDouble("y") * scale).toFloat()
            if (!x.isFinite() || !y.isFinite() || x < 0 || y < 0 || x >= webView.width || y >= webView.height) return@js
            touch(MotionEvent.ACTION_DOWN, x, y)
            touch(MotionEvent.ACTION_UP, x, y)
        }
    }

    private fun touch(action: Int, x: Float, y: Float) {
        val now = SystemClock.uptimeMillis()
        if (action == MotionEvent.ACTION_DOWN) {
            touchDownTime = now
            if (!webView.hasFocus()) webView.requestFocus()
        }
        val event = MotionEvent.obtain(touchDownTime, now, action, x, y, 0)
        event.source = InputDevice.SOURCE_TOUCHSCREEN
        webView.dispatchTouchEvent(event)
        event.recycle()
    }

    // MARK: Video

    private fun fullscreenKey(event: KeyEvent): Boolean {
        val down = event.action == KeyEvent.ACTION_DOWN
        val up = event.action == KeyEvent.ACTION_UP
        when (event.keyCode) {
            KeyEvent.KEYCODE_BACK -> { if (up) exitFullscreen(); return true }
            KeyEvent.KEYCODE_DPAD_CENTER, KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER,
            KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE -> { if (up) media("toggle"); return true }
            KeyEvent.KEYCODE_MEDIA_PLAY -> { if (up) media("play"); return true }
            KeyEvent.KEYCODE_MEDIA_PAUSE -> { if (up) media("pause"); return true }
            KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_MEDIA_REWIND -> { if (down) media("seek:-$SEEK_SECONDS"); return true }
            KeyEvent.KEYCODE_DPAD_RIGHT, KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> { if (down) media("seek:$SEEK_SECONDS"); return true }
            KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_MENU -> { if (up) showOsd(); return true }
        }
        return super.dispatchKeyEvent(event)
    }

    /** Runs a playback command on the main video and shows the controls if it's full screen. */
    private fun media(cmd: String) {
        if (!activityResumed || experience.tvInterface || rendererGone || isDestroyed || isFinishing) return
        if (cmd == "status" && statusPending) return
        val generation = playbackGeneration
        if (cmd == "status") statusPending = true
        js("window.__qfTv ? window.__qfTv.media('$cmd') : null") { raw ->
            if (generation != playbackGeneration || !activityResumed || isDestroyed || isFinishing) return@js
            if (cmd == "status") statusPending = false
            val status = decodeJsonString(raw)
            if (status == null) {
                if (fullscreenView != null) { osdHasStatus = false; osdPaused = false; osdAction.text = "Playback status unavailable" }
                return@js
            }
            if (fullscreenView != null) {
                renderOsd(status)
                if (cmd != "status") showOsd()
            }
        }
    }

    private fun buildOsd() {
        osdTitle = text("", 28f, bold = true).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.END }
        osdState = text("—", 32f, Ui.ACCENT, bold = true)
        osdTime = text("—", 20f, Ui.TEXT_MUTED)
        osdAction = text("Playback status unavailable", 18f, Ui.ACCENT, bold = true)
        osdBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 1000
            progressTintList = ColorStateList.valueOf(Ui.ACCENT)
            progressBackgroundTintList = ColorStateList.valueOf(Ui.BORDER)
        }
        osd = vertical(12) {
            visibility = View.GONE
            background = GradientDrawable(GradientDrawable.Orientation.BOTTOM_TOP, intArrayOf(0xF0000000.toInt(), 0x00000000))
            setPadding(dp(56), dp(48), dp(56), dp(36))
            add(osdTitle)
            add(osdAction)
            add(horizontal(20) {
                gravity = Gravity.CENTER_VERTICAL
                add(osdState, wrap())
                add(osdBar, 0, dp(10), 1f)
                add(osdTime, wrap())
            })
            add(horizontal(12) {
                listOf("◀  10 sec", "OK  Play / pause", "10 sec  ▶", "≡  Compact", "Back  Exit").forEach { label ->
                    add(text(label, 16f, Ui.TEXT, bold = true).apply {
                        gravity = Gravity.CENTER
                        background = rounded(Ui.SURFACE, 12, Ui.BORDER, 1)
                        setPadding(dp(8), dp(12), dp(8), dp(12))
                    }, 0, wrap(), 1f)
                }
            })
        }
    }

    private fun renderOsd(status: JSONObject) {
        val transport = TransportStatus.from(status.optDouble("t"), status.optDouble("d"))
        val wasPaused = osdPaused
        osdHasStatus = true
        osdPaused = status.optBoolean("paused")
        osdTitle.text = status.optString("title").take(180).ifBlank { platform.name }
        osdState.text = if (osdPaused) "▶" else "❚❚"
        osdAction.text = if (osdPaused) "Paused" else "Playing"
        osdTime.text = transport.label
        osdBar.progress = transport.progress
        osdBar.visibility = if (transport.durationKnown) View.VISIBLE else View.INVISIBLE
        if (wasPaused && !osdPaused) showOsd()
    }

    private fun showOsd() {
        if (!activityResumed || experience.tvInterface || minimized || osd.parent == null) return
        osd.bringToFront()
        osd.animate().cancel()
        osd.alpha = 1f
        if (osd.visibility != View.VISIBLE) {
            osd.visibility = View.VISIBLE
            osd.post(pollOsd)
        }
        osd.removeCallbacks(hideOsd)
        osd.postDelayed(hideOsd, 4000)
    }

    private fun toggleMiniPlayer() {
        val surface = fullscreenView ?: return
        if (experience.tvInterface || rendererGone || !activityResumed) return
        if (minimized) {
            minimized = false
            surface.layoutParams = FrameLayout.LayoutParams(match(), match())
            surface.requestFocus()
            showOsd()
        } else {
            val bounds = MiniPlayerLayout.fit(root.width, root.height, dp(24))
            if (bounds == null) return
            minimized = true
            osd.removeCallbacks(pollOsd)
            osd.removeCallbacks(hideOsd)
            osd.visibility = View.GONE
            // Keep the original custom view attached; a provider may decline to render at this size.
            surface.layoutParams = FrameLayout.LayoutParams(bounds.first, bounds.second, Gravity.BOTTOM or Gravity.END).apply {
                rightMargin = dp(24)
                bottomMargin = dp(24)
            }
            surface.requestFocus()
        }
    }

    private fun exitFullscreen() {
        js("window.__qfTv && window.__qfTv.exitFullscreen();")
        val callback = fullscreenCallback
        leaveFullscreenViews()
        callback?.onCustomViewHidden()
    }

    private fun leaveFullscreenViews() {
        minimized = false
        osdPaused = false
        osdHasStatus = false
        playbackGeneration++
        statusPending = false
        osd.removeCallbacks(pollOsd)
        osd.animate().cancel()
        fullscreenView?.let { root.removeView(it) }
        fullscreenView = null
        fullscreenCallback = null
        osd.removeCallbacks(hideOsd)
        root.removeView(osd)
        osd.visibility = View.GONE
        webView.visibility = View.VISIBLE
        webView.requestFocus()
    }

    // MARK: Loading screen

    private fun showSplash() {
        val view = FrameLayout(this).apply {
            setBackgroundColor(Ui.BG)
            isClickable = true
            addView(vertical(14) {
                gravity = Gravity.CENTER_HORIZONTAL
                add(text(Ui.glyph(platform.id), 72f, Ui.tint(platform.id), bold = true).apply { gravity = Gravity.CENTER }, wrap())
                add(text(platform.name, 36f, bold = true).apply { gravity = Gravity.CENTER }, wrap())
                add(ProgressBar(context).apply {
                    isIndeterminate = true
                    indeterminateTintList = ColorStateList.valueOf(Ui.ACCENT)
                }, dp(40), dp(40))
            }, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
        }
        splash = view
        root.addView(view, FrameLayout.LayoutParams(match(), match()))
        // Never leave someone stuck on the loading screen if the page is slow to say it's done.
        uiHandler.removeCallbacks(splashTimeout)
        uiHandler.postDelayed(splashTimeout, 15000)
    }

    private fun hideSplash() {
        val view = splash ?: return
        uiHandler.removeCallbacks(splashTimeout)
        splash = null
        firstLoadDone = true
        view.animate().alpha(0f).setDuration(250).withEndAction { root.removeView(view) }.start()
        // Start with something selected, as a TV app does.
        if (!experience.tvInterface) {
            initialHighlightPending = true
            uiHandler.removeCallbacks(initialHighlight)
            if (activityResumed) uiHandler.postDelayed(initialHighlight, 700)
        }
        if (!prefs.sawTvTip) {
            prefs.sawTvTip = true
            showTip(if (experience.tvInterface) "≡  QuietFeed menu: filters, reload, close" else "◀ ▲ ▼ ▶ move  ·  OK select  ·  ≡ menu  ·  Back go back")
        }
    }

    private fun showTip(message: String) {
        val tip = text(message, 18f).apply {
            setPadding(dp(24), dp(12), dp(24), dp(12))
            background = rounded(0xE6151C1D.toInt(), 999, Ui.BORDER, 1)
        }
        root.addView(tip, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
            bottomMargin = dp(32)
        })
        tip.postDelayed({ tip.animate().alpha(0f).setDuration(600).withEndAction { root.removeView(tip) }.start() }, 7000)
    }

    // MARK: Menu

    private fun openMenu() {
        if (menu != null) return
        val account = pillButton("Account") { showAccountHelp() }
        val close = pillButton("Close") { finish() }.apply { contentDescription = "Close ${platform.name}" }
        val header = horizontal(8) {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(16), dp(10), dp(16), dp(10))
            background = rounded(Ui.SURFACE_RAISED, 28, Ui.BORDER, 1)
            add(text(Ui.glyph(platform.id), 30f, Ui.tint(platform.id), bold = true).apply {
                contentDescription = platform.name
                gravity = Gravity.CENTER
            }, 0, wrap(), 1f)
            add(account, wrap())
            add(close, wrap())
        }
        val list = vertical(10) {
            setPadding(dp(8), dp(12), dp(8), dp(12))
            add(menuRow("Search help") { showProviderSearchHelp() })
            add(menuRow("Home") { closeMenu(); webView.loadUrl(home) })
            add(menuRow("Reload") { closeMenu(); reload() })
            add(menuRow("Save to Watch Later") { saveCurrentLink() })
            add(menuRow("Remember playback") { rememberPlayback() })
            add(menuRow("Recorded position") { showRecordedPosition() })
            add(sizeRow())
            val toggles = Experience.visibleToggles(platform.id, store.toggles(platform.id))
            if (toggles.isNotEmpty()) {
                add(text("Filters", 18f, Ui.TEXT_MUTED, bold = true).apply { setPadding(0, dp(16), 0, 0) })
                toggles.forEach { toggle ->
                    add(switchRow(toggle.title, toggle.detail, { prefs.toggles(platform.id)[toggle.key] ?: toggle.defaultOn }) { on ->
                        prefs.setToggle(platform.id, toggle.key, on)
                        applyRules()
                    })
                }
            }
        }
        val panel = vertical(12) {
            setPadding(dp(20), dp(24), dp(20), dp(24))
            background = GradientDrawable(GradientDrawable.Orientation.TL_BR, intArrayOf(Ui.SURFACE, Ui.BG))
            add(header)
            add(ScrollView(this@PlayerActivity).apply {
                isFillViewport = true
                addView(list)
            }, match(), 0, 1f)
        }
        val scrim = FrameLayout(this).apply {
            setBackgroundColor(0x99000000.toInt())
            isClickable = true
            addView(panel, FrameLayout.LayoutParams(minOf(dp(440), resources.displayMetrics.widthPixels), match(), Gravity.START))
        }
        webView.isFocusable = false
        webView.isFocusableInTouchMode = false
        menu = scrim
        root.addView(scrim, FrameLayout.LayoutParams(match(), match()))
        account.requestFocus()
    }

    private fun showAccountHelp() {
        android.app.AlertDialog.Builder(this)
            .setTitle("Provider account")
            .setMessage("Account status unknown. Return to the provider and select its Sign in or Profile option. If a code is displayed, follow the provider's own instructions. QuietFeed does not read account credentials.")
            .setPositiveButton("Return to provider") { _, _ -> closeMenu() }
            .setNegativeButton("Back", null).show()
    }

    private fun showProviderSearchHelp() {
        val message = if (experience.tvInterface)
            "Use the provider's Search section with your remote. Direct search links are not verified for the TV interface."
        else "Use the search control on the provider's page when available. QuietFeed does not send queries to unsupported search routes."
        android.app.AlertDialog.Builder(this).setTitle("Search ${platform.name}")
            .setMessage(message)
            .setPositiveButton("Return to provider") { _, _ -> closeMenu() }
            .setNegativeButton("Back", null).show()
    }

    private fun showRecordedPosition() {
        val canonical = webView.url?.let { SavedLink.canonical(platform.id, it) }
        val record = prefs.playbackHistory().firstOrNull { it.platformId == platform.id && it.url == canonical }
        val time = record?.recordedTimeLabel
        android.app.AlertDialog.Builder(this)
            .setTitle("Recorded position")
            .setMessage(if (time != null) "Last recorded: $time. Use the provider's controls to resume after the intended video starts." else "No recorded timestamp is available for this media.")
            .setPositiveButton("Return to provider") { _, _ -> closeMenu() }
            .setNegativeButton("Back", null).show()
    }

    private fun rememberPlayback() {
        val url = webView.url?.let { SavedLink.canonical(platform.id, it) }
        if (url == null) {
            Toast.makeText(this, "Open a supported media page first.", Toast.LENGTH_SHORT).show()
            return
        }
        val title = webView.title?.trim()?.takeIf { it.isNotEmpty() && !it.equals(platform.name, true) }
            ?: "${platform.name} media"
        val generation = playbackGeneration
        fun save(position: Double?, duration: Double?) {
            if (rendererGone || !activityResumed || generation != playbackGeneration || isFinishing || isDestroyed || webView.url?.let { SavedLink.canonical(platform.id, it) } != url) return
            prefs.recordPlayback(PlaybackRecord(platform.id, url, title, position, duration, System.currentTimeMillis()))
            Toast.makeText(this, if (position != null) "Playback position recorded" else "Media link remembered; position unavailable", Toast.LENGTH_SHORT).show()
            closeMenu()
        }
        // A TV provider may expose an ad or a different video element. Only record a link there.
        if (experience.tvInterface) { save(null, null); return }
        js("""(function(){var v=document.querySelectorAll('video');if(v.length!==1)return null;
            var e=v[0];if(!Number.isFinite(e.duration)||e.duration<=0||!Number.isFinite(e.currentTime))return null;
            return JSON.stringify({t:e.currentTime,d:e.duration});})()""") { raw ->
            val status = decodeJsonString(raw)
            val duration = status?.optDouble("d")?.takeIf { it.isFinite() && it > 0 }
            val position = status?.optDouble("t")?.takeIf { it.isFinite() && it >= 0 && duration != null && it <= duration }
            save(position, duration)
        }
    }

    private fun saveCurrentLink() {
        val url = webView.url?.let { SavedLink.canonical(platform.id, it) }
        if (url == null) {
            Toast.makeText(this, "Open a supported media page first.", Toast.LENGTH_SHORT).show()
            return
        }
        val title = webView.title?.trim()?.takeIf { it.isNotEmpty() && !it.equals(platform.name, true) }
            ?: "${platform.name} saved video"
        val ok = prefs.saveLink(SavedLink(platform.id, url, title))
        Toast.makeText(this, if (ok) "Saved to library" else "Library is full", Toast.LENGTH_SHORT).show()
        closeMenu()
    }

    private fun sizeLabel() = "Size: " + when (prefs.pageSize(platform.id)) { -1 -> "Smaller"; 1 -> "Larger"; else -> "Standard" }

    /** Cycles Standard → Larger → Smaller, and reloads the page at the new size. */
    private fun sizeRow(): View {
        val row = text(sizeLabel(), 20f, bold = true)
        row.setPadding(dp(24), dp(16), dp(24), dp(16))
        row.background = focusBackground(16)
        row.makeFocusable(1.02f) {
            val next = when (prefs.pageSize(platform.id)) { 0 -> 1; 1 -> -1; else -> 0 }
            prefs.setPageSize(platform.id, next)
            row.text = sizeLabel()
            applyViewportSettings(webView)
            pageScript = buildPageScript(currentRules())
            installScript(webView)
            webView.reload()
        }
        return row
    }

    private fun menuRow(label: String, onClick: () -> Unit): View =
        text(label, 20f, bold = true).apply {
            setPadding(dp(24), dp(16), dp(24), dp(16))
            background = focusBackground(16)
            makeFocusable(1.02f, onClick = onClick)
        }

    private fun closeMenu() {
        menu?.let { root.removeView(it) }
        menu = null
        webView.isFocusable = true
        webView.isFocusableInTouchMode = true
        webView.requestFocus()
    }

    /** A filter switch changed: the guard, future pages and the open page all follow at once. */
    private fun applyRules() {
        val rules = currentRules()
        guard = NavigationGuard(platform, rules)
        pageScript = buildPageScript(rules)
        installScript(webView)
        if (experience.tvInterface) {
            // TV data filters are installed at document start; a reload makes a toggle effective.
            closeMenu()
            webView.reload()
        } else {
            js("window.__stillfeed && window.__stillfeed.update(${RuleStore.toEngineJson(rules)});")
        }
    }

    private fun reload() {
        hideError()
        if (webView.url == null) webView.loadUrl(home) else webView.reload()
    }

    // MARK: Errors

    private fun showError(offline: Boolean) {
        if (errorView != null) return
        splash?.let { root.removeView(it); splash = null; firstLoadDone = true }
        val panel = vertical(16) {
            background = rounded(Ui.SURFACE, 24, Ui.BORDER, 1)
            setPadding(dp(40), dp(32), dp(40), dp(32))
            gravity = Gravity.CENTER_HORIZONTAL
            add(text(if (offline) "You're offline" else "${platform.name} didn't load", 30f, bold = true), wrap())
            add(text("Check your connection and try again.", 18f, Ui.TEXT_MUTED), wrap())
            add(horizontal(16) {
                add(pillButton("Try again", primary = true) { reload() }, wrap())
                add(pillButton("Close") { finish() }, wrap())
            }, wrap())
        }
        val overlay = FrameLayout(this).apply {
            setBackgroundColor(0xF00C1112.toInt())
            addView(panel, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
        }
        errorView = overlay
        root.addView(overlay, FrameLayout.LayoutParams(match(), match()))
        panel.post { ((panel.getChildAt(2) as ViewGroup).getChildAt(0)).requestFocus() }
    }

    private fun hideError() {
        errorView?.let { root.removeView(it) }
        errorView = null
        webView.requestFocus()
    }

    // MARK: Web view callbacks

    private inner class Chrome : WebChromeClient() {
        override fun onProgressChanged(view: WebView, newProgress: Int) {
            progress.progress = newProgress
            progress.visibility = if (firstLoadDone && newProgress < 100) View.VISIBLE else View.GONE
        }

        override fun onShowCustomView(view: View, callback: CustomViewCallback) {
            if (fullscreenView != null) { callback.onCustomViewHidden(); return }
            fullscreenView = view
            minimized = false
            fullscreenCallback = callback
            root.addView(view, FrameLayout.LayoutParams(match(), match()))
            playbackGeneration++
            statusPending = false
            webView.visibility = View.INVISIBLE
            view.requestFocus()
            if (!experience.tvInterface) {
                root.addView(osd, FrameLayout.LayoutParams(match(), wrap(), Gravity.BOTTOM))
                osdPaused = false
                osdHasStatus = false
                osdTitle.text = platform.name
                osdTime.text = "—"
                osdState.text = "—"
                osdAction.text = "Loading playback status"
                osdBar.progress = 0
                osdBar.visibility = View.INVISIBLE
                media("status")
                showOsd()
            }
        }

        override fun onHideCustomView() {
            leaveFullscreenViews()
        }

        /** "Exit YouTube?" → Exit in the TV interface closes the window: leave the platform. */
        override fun onCloseWindow(window: WebView) {
            finish()
        }

        /** No grey play-button placeholder before a video starts. */
        override fun getDefaultVideoPoster(): Bitmap = Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888)
    }

    private inner class Client : WebViewClient() {
        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
            when (val decision = guard.decide(request.url, request.isForMainFrame)) {
                NavigationGuard.Decision.Allow -> false
                is NavigationGuard.Decision.Redirect -> { view.loadUrl(decision.url); true }
                is NavigationGuard.Decision.External -> {
                    if (request.isForMainFrame && request.hasGesture() && !experience.tvInterface) confirmOpenOutside(decision.url)
                    true
                }
                NavigationGuard.Decision.Cancel -> true
            }

        override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
            playbackGeneration++
            statusPending = false
            selectionPending = false
            if (usesFallbackInjection && url != null && guard.decide(Uri.parse(url), true) == NavigationGuard.Decision.Allow && Uri.parse(url).scheme == "https") view.evaluateJavascript(pageScript, null)
        }

        override fun onPageFinished(view: WebView, url: String?) {
            if (splash != null) {
                uiHandler.removeCallbacks(splashTimeout)
                uiHandler.postDelayed(splashTimeout, 400)
            }
        }

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (!request.isForMainFrame) return
            val offline = error.errorCode == ERROR_HOST_LOOKUP || error.errorCode == ERROR_CONNECT ||
                error.errorCode == ERROR_TIMEOUT
            showError(offline)
        }

        /** A crashed renderer cannot be reused. Return to Home instead of looping on a bad page. */
        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            rendererGone = true
            uiHandler.removeCallbacksAndMessages(null)
            initialHighlightPending = false
            activityResumed = false
            playbackGeneration++
            selectionPending = false
            statusPending = false
            osd.removeCallbacks(pollOsd)
            osd.removeCallbacks(hideOsd)
            scriptHandler = null
            root.removeView(view)
            view.destroy()
            Toast.makeText(this@PlayerActivity, "Player closed after a browser error. Reopen it from Home.", Toast.LENGTH_LONG).show()
            finish()
            return true
        }
    }

    private var externalLinkDialog: android.app.AlertDialog? = null

    private fun confirmOpenOutside(url: String) {
        if (!activityResumed || rendererGone || isFinishing || isDestroyed || externalLinkDialog?.isShowing == true) return
        val uri = Uri.parse(url)
        if (uri.scheme != "https" || uri.host.isNullOrBlank() || uri.userInfo != null) return
        externalLinkDialog = android.app.AlertDialog.Builder(this)
            .setTitle("Leave QuietFeed?")
            .setMessage("Open ${uri.host} in an external app? QuietFeed controls will not apply there.")
            .setNegativeButton("Stay here", null)
            .setPositiveButton("Open externally") { _, _ ->
                if (!isFinishing && !isDestroyed && !rendererGone) {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, uri))
                    } catch (_: ActivityNotFoundException) {
                        Toast.makeText(this, "No app available to open this link.", Toast.LENGTH_SHORT).show()
                    }
                }
            }
            .show()
    }

    // MARK: Lifecycle

    override fun onResume() {
        super.onResume()
        activityResumed = true
        if (::webView.isInitialized && !rendererGone) {
            webView.onResume()
            if (initialHighlightPending) uiHandler.postDelayed(initialHighlight, 700)
        }
    }

    override fun onPause() {
        uiHandler.removeCallbacks(initialHighlight)
        activityResumed = false
        playbackGeneration++
        statusPending = false
        if (::osd.isInitialized) {
            osd.removeCallbacks(pollOsd)
            osd.removeCallbacks(hideOsd)
            osd.animate().cancel()
            osd.visibility = View.GONE
            osdPaused = false
            osdHasStatus = false
        }
        selectionPending = false
        if (::webView.isInitialized && !rendererGone) webView.onPause()
        CookieManager.getInstance().flush()
        super.onPause()
    }

    override fun onDestroy() {
        externalLinkDialog?.dismiss()
        externalLinkDialog = null
        uiHandler.removeCallbacksAndMessages(null)
        initialHighlightPending = false
        activityResumed = false
        playbackGeneration++
        statusPending = false
        if (::webView.isInitialized && !rendererGone) {
            if (::osd.isInitialized) {
                osd.removeCallbacks(pollOsd)
                osd.removeCallbacks(hideOsd)
                osd.animate().cancel()
                if (fullscreenView != null) leaveFullscreenViews()
            }
            scriptHandler?.remove()
            scriptHandler = null
            root.removeView(webView)
            webView.destroy()
        }
        super.onDestroy()
    }
}
