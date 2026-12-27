package app.quietfeed.firetv

import android.annotation.SuppressLint
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Color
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
        /** Reopen this YouTube video, at [EXTRA_POSITION] seconds. */
        const val EXTRA_VIDEO = "video"
        const val EXTRA_POSITION = "position"
        private val SLEEP_MINUTES = listOf(0, 15, 30, 45, 60, 90)
        private const val SEEK_SECONDS = 10
        private const val MOVE_INTERVAL_MS = 90L
        private const val PAGE_INTERVAL_MS = 500L
        private const val HOLD_BACK_MS = 700L
    }

    private lateinit var platform: Platform
    private lateinit var experience: Experience.InApp
    private lateinit var prefs: Prefs
    private lateinit var store: RuleStore
    private lateinit var bridge: PageBridge
    private lateinit var library: LibraryStore
    private lateinit var usage: UsageStore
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
    private lateinit var osdState: SymbolView
    private lateinit var osdTime: TextView
    private lateinit var osdBar: ProgressBar

    private var fullscreenView: View? = null
    private var fullscreenCallback: WebChromeClient.CustomViewCallback? = null
    private var scriptHandler: ScriptHandler? = null
    private var usesFallbackInjection = false
    private var firstLoadDone = false
    private var lastMoveAt = 0L
    private var touchDownTime = 0L
    private var openedAt = 0L
    private var leaving = false
    private var splashBar: ProgressBar? = null
    private var sleepMinutes = 0
    private val sleep = Runnable { finish() }

    private val hideOsd = Runnable { osd.animate().alpha(0f).setDuration(300).withEndAction { osd.visibility = View.GONE }.start() }
    private val pollOsd = object : Runnable {
        override fun run() {
            if (osd.visibility != View.VISIBLE) return
            media("status")
            osd.postDelayed(this, 500)
        }
    }

    // MARK: Setup

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        store = RuleStore.get(this)
        prefs = Prefs(this)
        Sapphire.apply(prefs)
        library = LibraryStore(this)
        usage = UsageStore(this)
        platform = intent.getStringExtra(EXTRA_PLATFORM)?.let { store.platform(it) } ?: run { finish(); return }
        experience = Experience.of(platform.id) as? Experience.InApp ?: run { finish(); return }
        bridge = PageBridge(prefs, platform.id, library)
        val rules = currentRules()
        guard = NavigationGuard(platform, rules)
        engineSource = asset("FilterEngine.js")
        navSource = asset(if (experience.tvInterface) "YtTv.js" else "TvNav.js")
        viewportSource = asset("Viewport.js")
        pageScript = buildPageScript(rules)

        root = FrameLayout(this).apply { setBackgroundColor(Sapphire.BACKGROUND) }
        webView = WebView(this)
        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progressTintList = ColorStateList.valueOf(Sapphire.accent(platform.id))
            visibility = View.GONE
        }
        root.addView(webView, FrameLayout.LayoutParams(match(), match()))
        root.addView(progress, FrameLayout.LayoutParams(match(), dp(3), Gravity.TOP))
        buildOsd()
        showSplash()
        setContentView(root)

        configure(webView)
        webView.requestFocus()
        webView.loadUrl(requestedVideo?.let { "$home#/watch?v=$it" } ?: home)
    }

    /** The video this screen was opened for, if any. Only YouTube's TV interface can open one. */
    private val requestedVideo: String?
        get() = intent.getStringExtra(EXTRA_VIDEO)?.takeIf { experience.tvInterface && Video.isId(it) }

    /** History.js, and where to start the requested video. The token stops a reload from seeking again. */
    private fun historyScript(): String {
        val video = requestedVideo ?: return asset("History.js")
        val start = intent.getDoubleExtra(EXTRA_POSITION, 0.0).toInt()
        val token = intent.getStringExtra("token") ?: System.currentTimeMillis().toString().also { intent.putExtra("token", it) }
        return "window.__qfResume = { v: '$video', t: $start, token: '$token' };\n" + asset("History.js")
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
            base + "window.__qfYtTvOptions = { hideShorts: ${hideShorts()}, stripAds: $stripAds };\n" + navSource + "\n" + historyScript()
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
     * back to a plain interface.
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
                // Fall through to the interface.
            }
        }
        view.addJavascriptInterface(bridge, PageBridge.NAME)
    }

    /** Before the page's own scripts, as on iOS; very old WebViews get it as the page starts. */
    @SuppressLint("RequiresFeature")
    private fun installScript(view: WebView) {
        if (WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            scriptHandler?.remove()
            scriptHandler = WebViewCompat.addDocumentStartJavaScript(view, pageScript, setOf("*"))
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
        if (result == null) webView.evaluateJavascript(source, null)
        else webView.evaluateJavascript(source) { value -> result(value) }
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

        // Holding Back leaves the platform from anywhere, instead of backing out page by page.
        if (code == KeyEvent.KEYCODE_BACK && menu == null) {
            if (leaving) return true
            if (down && event.eventTime - event.downTime > HOLD_BACK_MS) {
                leaving = true
                finish()
                return true
            }
        }

        if (errorView != null) {
            if (code == KeyEvent.KEYCODE_BACK) { if (up) finish(); return true }
            return super.dispatchKeyEvent(event)
        }
        if (menu != null) {
            if (code == KeyEvent.KEYCODE_BACK || code == KeyEvent.KEYCODE_MENU) { if (up) closeMenu(); return true }
            return super.dispatchKeyEvent(event)
        }
        if (fullscreenView != null) {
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
            KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, KeyEvent.KEYCODE_MEDIA_PLAY, KeyEvent.KEYCODE_MEDIA_PAUSE -> {
                if (up) media("toggle"); return true
            }
            // On a page these move a screenful; in a full-screen video they skip 10 seconds.
            KeyEvent.KEYCODE_MEDIA_REWIND, KeyEvent.KEYCODE_PAGE_UP, KeyEvent.KEYCODE_CHANNEL_UP -> { if (down) pageBy("up"); return true }
            KeyEvent.KEYCODE_MEDIA_FAST_FORWARD, KeyEvent.KEYCODE_PAGE_DOWN, KeyEvent.KEYCODE_CHANNEL_DOWN -> { if (down) pageBy("down"); return true }
        }
        return super.dispatchKeyEvent(event)
    }

    private fun pageBy(dir: String) {
        val now = SystemClock.uptimeMillis()
        if (now - lastMoveAt < PAGE_INTERVAL_MS) return
        lastMoveAt = now
        js("window.__qfTv && window.__qfTv.page('$dir');")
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
        js("window.__qfTv ? window.__qfTv.activate() : null") { raw ->
            val target = decodeJsonString(raw) ?: return@js
            @Suppress("DEPRECATION")
            val scale = webView.scale
            val x = (target.optDouble("x") * scale).toFloat()
            val y = (target.optDouble("y") * scale).toFloat()
            touch(MotionEvent.ACTION_DOWN, x, y)
            webView.postDelayed({ touch(MotionEvent.ACTION_UP, x, y) }, 60)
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
            KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, KeyEvent.KEYCODE_MEDIA_PLAY, KeyEvent.KEYCODE_MEDIA_PAUSE -> {
                if (up) media("toggle"); return true
            }
            KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_MEDIA_REWIND -> { if (down) media("seek:-$SEEK_SECONDS"); return true }
            KeyEvent.KEYCODE_DPAD_RIGHT, KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> { if (down) media("seek:$SEEK_SECONDS"); return true }
            KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_MENU -> { if (up) showOsd(); return true }
        }
        return super.dispatchKeyEvent(event)
    }

    /** Runs a playback command on the main video and shows the controls if it's full screen. */
    private fun media(cmd: String) {
        js("window.__qfTv ? window.__qfTv.media('$cmd') : null") { raw ->
            val status = decodeJsonString(raw) ?: return@js
            if (fullscreenView != null) {
                renderOsd(status)
                if (cmd != "status") showOsd()
            }
        }
    }

    /** Controls over a full-screen video: light on a dark fade, since a pearl panel would glare. */
    private fun buildOsd() {
        osdTitle = text("", 22f, Color.WHITE, bold = true).apply { maxLines = 1 }
        osdState = SymbolView(this, Symbol.PLAY, Color.WHITE, 24)
        osdTime = text("", 18f, 0xD9FFFFFF.toInt())
        osdBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 1000
            progressTintList = ColorStateList.valueOf(Color.WHITE)
            progressBackgroundTintList = ColorStateList.valueOf(0x66FFFFFF)
        }
        osd = vertical(14) {
            visibility = View.GONE
            background = GradientDrawable(GradientDrawable.Orientation.BOTTOM_TOP, intArrayOf(0xF0000000.toInt(), 0x00000000))
            setPadding(dp(56), dp(56), dp(56), dp(34))
            add(osdTitle)
            add(horizontal(18) {
                gravity = Gravity.CENTER_VERTICAL
                add(FrameLayout(context).apply {
                    background = SapphireFillDrawable(context, 999f)
                    addView(osdState, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
                }, dp(46), dp(46))
                add(osdBar, 0, dp(6), 1f)
                add(osdTime, wrap())
            })
            add(text("OK  play / pause    ◀ ▶  10 seconds    Back  leave full screen", 14f, 0xB3FFFFFF.toInt()))
        }
    }

    private fun renderOsd(status: JSONObject) {
        val t = status.optDouble("t", 0.0)
        val d = status.optDouble("d", 0.0)
        osdTitle.text = status.optString("title")
        // What OK does next, as on the iPhone player's button.
        osdState.set(if (status.optBoolean("paused")) Symbol.PLAY else Symbol.PAUSE)
        osdTime.text = if (d > 0) "${clock(t)} / ${clock(d)}" else clock(t)
        osdBar.progress = if (d > 0) ((t / d) * 1000).toInt() else 0
    }

    private fun showOsd() {
        if (osd.parent == null) return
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

    private fun exitFullscreen() {
        js("window.__qfTv && window.__qfTv.exitFullscreen();")
        fullscreenCallback?.onCustomViewHidden()
        leaveFullscreenViews()
    }

    private fun leaveFullscreenViews() {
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

    /** PlatformLoadingView: the platform's mark, "Opening …" and real load progress on glass. */
    private fun showSplash() {
        val bar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progressTintList = ColorStateList.valueOf(Sapphire.accent(platform.id))
            progressBackgroundTintList = ColorStateList.valueOf(Sapphire.TEXT_SECONDARY)
        }
        splashBar = bar
        val view = FrameLayout(this).apply {
            background = BackgroundDrawable(context)
            isClickable = true
            addView(vertical(16) {
                gravity = Gravity.CENTER_HORIZONTAL
                background = GlassDrawable(context, 28f, Sapphire.accent(platform.id))
                pad(48, 34)
                add(FrameLayout(context).apply {
                    background = CrystalDrawable(context, 26f, Sapphire.accent(platform.id))
                    addView(BrandIconView(context, platform.id, 66), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
                }, dp(112), dp(108))
                add(text("Opening ${platform.name}", 24f, heavy = true), wrap())
                add(bar, dp(220), dp(6))
            }, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
        }
        splash = view
        root.addView(view, FrameLayout.LayoutParams(match(), match()))
        // Never leave someone stuck on the loading screen if the page is slow to say it's done.
        view.postDelayed({ hideSplash() }, 15000)
    }

    private fun hideSplash() {
        val view = splash ?: return
        splash = null
        splashBar = null
        firstLoadDone = true
        view.animate().alpha(0f).setDuration(250).withEndAction { root.removeView(view) }.start()
        // Start with something selected, as a TV app does.
        if (!experience.tvInterface) webView.postDelayed({ js("window.__qfTv && window.__qfTv.move('down');") }, 700)
        if (!prefs.sawTvTip) {
            prefs.sawTvTip = true
            showTip(if (experience.tvInterface) "≡  QuietFeed menu   ·   Hold Back  return to QuietFeed" else "OK  select   ·   ◀◀ ▶▶  page up / down   ·   ≡  menu   ·   Hold Back  return to QuietFeed")
        }
    }

    private fun showTip(message: String) {
        val tip = text(message, 17f, bold = true).apply {
            pad(24, 13)
            // Solid, because it can sit over any page or video.
            background = GradientDrawable().apply { setColor(Sapphire.RAISED); cornerRadius = dp(40).toFloat(); setStroke(dp(1), Color.WHITE) }
        }
        root.addView(tip, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
            bottomMargin = dp(32)
        })
        tip.postDelayed({ tip.animate().alpha(0f).setDuration(600).withEndAction { root.removeView(tip) }.start() }, 7000)
    }

    // MARK: Menu

    private fun openMenu() {
        if (menu != null) return
        val list = vertical(8) {
            setPadding(dp(26), dp(28), dp(26), dp(28))
            add(horizontal(14) {
                gravity = Gravity.CENTER_VERTICAL
                add(BrandIconView(context, platform.id, 44), wrap())
                add(vertical(4) {
                    add(text(platform.name, 24f, heavy = true).lines(1))
                    add(note("QuietFeed menu"))
                }, 0, wrap(), 1f)
            })
            add(View(context), match(), dp(6))
            add(menuRow("Home", Symbol.HOME) { closeMenu(); webView.loadUrl(home) })
            bridge.current?.let { add(saveRow(it)) }
            add(menuRow("Reload", Symbol.RELOAD) { closeMenu(); reload() })
            add(sizeRow())
            add(sleepRow())
            val toggles = Experience.visibleToggles(platform.id, store.toggles(platform.id))
            if (toggles.isNotEmpty()) {
                add(sectionTitle("Filters", Symbol.SLIDERS).apply { setPadding(0, dp(14), 0, dp(2)) })
                toggles.forEach { toggle ->
                    add(switchRow(toggle.title, toggle.detail, isOn = { prefs.toggles(platform.id)[toggle.key] ?: toggle.defaultOn }) { on ->
                        prefs.setToggle(platform.id, toggle.key, on)
                        applyRules()
                    })
                }
            }
            add(View(context), match(), dp(6))
            add(menuRow("Close ${platform.name}", Symbol.CLOSE) { finish() })
        }
        val panel = PageScroll(this).apply {
            background = GradientDrawable(GradientDrawable.Orientation.TL_BR, intArrayOf(Sapphire.RAISED, Sapphire.BACKGROUND, Color.rgb(236, 230, 255)))
            addView(list)
        }
        val scrim = FrameLayout(this).apply {
            setBackgroundColor(Sapphire.alpha(Sapphire.TEXT, 0.45f))
            isClickable = true
            addView(panel, FrameLayout.LayoutParams(dp(430), match(), Gravity.START))
        }
        menu = scrim
        webView.isFocusable = false
        root.addView(scrim, FrameLayout.LayoutParams(match(), match()))
        val actions = (0 until list.childCount).map { list.getChildAt(it) }.filter { it.isFocusable && it.isEnabled }
        actions.forEachIndexed { index, action ->
            action.nextFocusUpId = actions.getOrNull(index - 1)?.id ?: action.id
            action.nextFocusDownId = actions.getOrNull(index + 1)?.id ?: action.id
            action.nextFocusLeftId = action.id
            action.nextFocusRightId = action.id
        }
        list.post { if (menu === scrim) actions.firstOrNull()?.requestFocus() }
    }

    private fun sizeName() = when (prefs.pageSize(platform.id)) { -1 -> "Smaller"; 1 -> "Larger"; else -> "Standard" }

    /** Cycles Standard → Larger → Smaller, and reloads the page at the new size. */
    private fun sizeRow(): View = valueRow("Size", Symbol.SIZE, { sizeName() }) {
        val next = when (prefs.pageSize(platform.id)) { 0 -> 1; 1 -> -1; else -> 0 }
        prefs.setPageSize(platform.id, next)
        applyViewportSettings(webView)
        pageScript = buildPageScript(currentRules())
        installScript(webView)
        webView.reload()
    }

    /** Closes the platform when the time runs out, so nothing keeps playing overnight. */
    private fun sleepRow(): View = valueRow("Sleep timer", Symbol.MOON, { if (sleepMinutes == 0) "Off" else "$sleepMinutes min" }) {
        sleepMinutes = SLEEP_MINUTES[(SLEEP_MINUTES.indexOf(sleepMinutes) + 1) % SLEEP_MINUTES.size]
        root.removeCallbacks(sleep)
        if (sleepMinutes > 0) root.postDelayed(sleep, sleepMinutes * 60_000L)
    }

    private fun saveRow(video: Video): View {
        val icon = symbol(Symbol.BOOKMARK)
        val row = row("", null, icon) {}
        val label = (row.getChildAt(1) as ViewGroup).getChildAt(0) as TextView
        fun render() {
            val saved = library.isSaved(video.id)
            label.text = if (saved) "Saved to Watch Later" else "Save to Watch Later"
            row.contentDescription = label.text
            icon.set(if (saved) Symbol.BOOKMARK_FILL else Symbol.BOOKMARK)
        }
        row.makeFocusable(1.01f) {
            if (library.isSaved(video.id)) library.unsave(video.id) else library.save(video)
            render()
        }
        render()
        return row
    }

    private fun valueRow(title: String, icon: Symbol, value: () -> String, onClick: () -> Unit): View {
        val label = valueLabel(value())
        val row = row(title, null, symbol(icon), label) {}
        row.contentDescription = "$title, ${value()}"
        row.makeFocusable(1.01f) {
            onClick()
            label.text = value()
            row.contentDescription = "$title, ${value()}"
        }
        return row
    }

    private fun menuRow(label: String, icon: Symbol, onClick: () -> Unit): View = row(label, null, symbol(icon), null, onClick)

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
        js("window.__stillfeed && window.__stillfeed.update(${RuleStore.toEngineJson(rules)});")
    }

    private fun reload() {
        hideError()
        if (webView.url == null) webView.loadUrl(home) else webView.reload()
    }

    // MARK: Errors

    private fun showError(offline: Boolean) {
        if (errorView != null) return
        splash?.let { root.removeView(it); splash = null; firstLoadDone = true }
        val retry = button("Try again", Symbol.RELOAD, ButtonKind.PRIMARY) { reload() }
        val panel = vertical(16) {
            background = GlassDrawable(context, 28f, Sapphire.accent(platform.id))
            pad(44, 34)
            gravity = Gravity.CENTER_HORIZONTAL
            add(BrandIconView(context, platform.id, 56), wrap())
            add(text(if (offline) "You're offline" else "${platform.name} didn't load", 28f, heavy = true), wrap())
            add(note("Check your connection and try again. Your filters stay on.", 17f), wrap())
            add(horizontal(14) {
                add(retry, wrap())
                add(button("Close") { finish() }, wrap())
            }, wrap())
        }
        val overlay = FrameLayout(this).apply {
            background = BackgroundDrawable(context)
            addView(panel, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
        }
        errorView = overlay
        root.addView(overlay, FrameLayout.LayoutParams(match(), match()))
        panel.post { retry.requestFocus() }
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
            splashBar?.progress = newProgress
            progress.visibility = if (firstLoadDone && newProgress < 100) View.VISIBLE else View.GONE
        }

        override fun onShowCustomView(view: View, callback: CustomViewCallback) {
            if (fullscreenView != null) { callback.onCustomViewHidden(); return }
            fullscreenView = view
            fullscreenCallback = callback
            root.addView(view, FrameLayout.LayoutParams(match(), match()))
            root.addView(osd, FrameLayout.LayoutParams(match(), wrap(), Gravity.BOTTOM))
            webView.visibility = View.INVISIBLE
            media("status")
            showOsd()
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
                is NavigationGuard.Decision.External -> { openOutside(decision.url); true }
                NavigationGuard.Decision.Cancel -> true
            }

        override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
            if (usesFallbackInjection) view.evaluateJavascript(pageScript, null)
        }

        override fun onPageFinished(view: WebView, url: String?) {
            if (splash != null) view.postDelayed({ hideSplash() }, 400)
        }

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (!request.isForMainFrame) return
            val offline = error.errorCode == ERROR_HOST_LOOKUP || error.errorCode == ERROR_CONNECT ||
                error.errorCode == ERROR_TIMEOUT
            showError(offline)
        }

        /** The page's renderer crashed: start the screen again rather than show a dead page. */
        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            recreate() // onDestroy releases the dead web view
            return true
        }
    }

    private fun openOutside(url: String) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        } catch (e: ActivityNotFoundException) {
            Toast.makeText(this, "That link opens outside ${platform.name}.", Toast.LENGTH_SHORT).show()
        }
    }

    // MARK: Lifecycle

    override fun onResume() {
        super.onResume()
        openedAt = System.currentTimeMillis()
        if (::webView.isInitialized) webView.onResume()
    }

    override fun onPause() {
        if (::webView.isInitialized) webView.onPause()
        CookieManager.getInstance().flush()
        if (::experience.isInitialized && openedAt > 0) usage.add(platform.id, openedAt)
        openedAt = 0
        super.onPause()
    }

    override fun onDestroy() {
        if (::webView.isInitialized) {
            root.removeCallbacks(sleep)
            root.removeView(webView)
            webView.destroy()
        }
        super.onDestroy()
    }
}
