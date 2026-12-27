package app.quietfeed.firetv

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebStorage
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

enum class Screen(val title: String, val symbol: Symbol, val isTab: Boolean = true) {
    HOME("Home", Symbol.HOME), FILTERS("Filters", Symbol.SLIDERS), BLOCKING("Blocking", Symbol.SHIELD),
    STATS("Stats", Symbol.CHART), LIBRARY("Library", Symbol.LIBRARY), SETTINGS("Settings", Symbol.GEAR),
    APPS("All apps", Symbol.GRID, false), WELCOME("Welcome", Symbol.SPARKLE, false), PICK("Choose", Symbol.GRID, false),
}

/**
 * Onboarding, then the iPhone app's six tabs. This class owns navigation, focus and opening things;
 * each tab's content is in its own file (HomePage.kt, FiltersPage.kt, …). A screen is rebuilt whenever
 * it is shown, so it always reflects what is saved, and refresh() puts focus back where it was.
 */
class MainActivity : Activity() {

    lateinit var prefs: Prefs
        private set
    lateinit var store: RuleStore
        private set
    lateinit var focus: FocusStore
        private set
    lateinit var library: LibraryStore
        private set
    lateinit var usage: UsageStore
        private set

    // What each tab remembers while the app is open.
    var channel = Channel.ALL
    var range = UsageStore.Range.WEEK
    val openFilters = mutableSetOf<String>()

    private val picked = mutableSetOf<String>()
    private var screen = Screen.HOME
    private var scroll: PageScroll? = null
    private var ticker: (() -> Unit)? = null
    private val tick = object : Runnable {
        override fun run() {
            ticker?.invoke()
            if (ticker != null) window.decorView.postDelayed(this, 1000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        prefs = Prefs(this)
        store = RuleStore.get(this)
        focus = FocusStore(this)
        library = LibraryStore(this)
        usage = UsageStore(this)
        val saved = savedInstanceState?.getString("screen")?.let { name -> Screen.entries.firstOrNull { it.name == name } }
        show(saved ?: if (prefs.didOnboard) Screen.HOME else Screen.WELCOME)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("screen", screen.name)
    }

    /** Coming back from a platform: history, usage and counts have moved on. */
    override fun onRestart() {
        super.onRestart()
        if (screen != Screen.WELCOME && screen != Screen.PICK) refresh()
    }

    override fun onStart() {
        super.onStart()
        startTicking()
    }

    override fun onStop() {
        window.decorView.removeCallbacks(tick)
        super.onStop()
    }

    // MARK: Back

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        if (keyCode == KeyEvent.KEYCODE_BACK) {
            goBack()
            return true
        }
        return super.onKeyUp(keyCode, event)
    }

    @Deprecated("Kept for Fire OS versions that deliver Back here instead of as a key event.")
    override fun onBackPressed() = goBack()

    private fun goBack() {
        when (screen) {
            Screen.HOME, Screen.WELCOME -> finish()
            Screen.PICK -> show(Screen.WELCOME)
            else -> show(Screen.HOME)
        }
    }

    // MARK: Showing screens

    fun show(next: Screen, focusKey: String? = null, scrollY: Int = 0) {
        Sapphire.apply(prefs)
        screen = next
        scroll = null
        ticker = null
        usage = UsageStore(this)
        val content = when (next) {
            Screen.WELCOME -> welcome()
            Screen.PICK -> pickPlatforms()
            Screen.HOME -> page(homePage())
            Screen.APPS -> page(appsPage())
            Screen.FILTERS -> page(filtersPage())
            Screen.BLOCKING -> page(blockingPage())
            Screen.STATS -> page(statsPage())
            Screen.LIBRARY -> page(libraryPage())
            Screen.SETTINGS -> page(settingsPage())
        }
        content.background = BackgroundDrawable(this)
        setContentView(content)
        startTicking()
        val body = scroll ?: content
        val target = focusKey?.let { content.findViewWithTag<View>(it) } ?: firstFocusable(body) ?: firstFocusable(content)
        content.post {
            if (!content.isAttachedToWindow) return@post
            scroll?.scrollTo(0, scrollY)
            target?.requestFocus()
        }
    }

    /** Rebuilds the current screen after a change, keeping the scroll position and focus. */
    fun refresh(focusKey: String? = null) {
        val key = focusKey ?: (currentFocus?.tag as? String)
        show(screen, key, scroll?.scrollY ?: 0)
    }

    /** Runs [action] every second while this screen is showing. */
    fun everySecond(action: () -> Unit) { ticker = action }

    private fun startTicking() {
        window.decorView.removeCallbacks(tick)
        if (ticker != null) window.decorView.postDelayed(tick, 1000)
    }

    private fun page(body: LinearLayout): View = vertical {
        clipChildren = true // scrolled content stays below the header
        add(header(body))
        val pageScroll = PageScroll(context)
        body.setPadding(dp(SIDE), dp(10), dp(SIDE), dp(36))
        pageScroll.addView(body)
        scroll = pageScroll
        add(pageScroll, match(), 0, 1f)
    }

    private fun header(body: View): View = FrameLayout(this).apply {
        clipChildren = false
        setPadding(dp(SIDE), dp(20), dp(SIDE), dp(8))
        addView(horizontal(10) {
            gravity = Gravity.CENTER_VERTICAL
            add(ImageView(context).apply { setImageResource(R.drawable.brand_mark) }, dp(38), dp(38))
            add(text("QuietFeed", 24f, heavy = true), wrap())
        }, FrameLayout.LayoutParams(wrap(), dp(56), Gravity.START or Gravity.CENTER_VERTICAL))

        val dock = Dock(context).apply {
            background = GlassDrawable(context, 999f, dock = true)
            pad(5, 5)
        }
        val down = firstFocusable(body)
        val tabs = Screen.entries.filter { it.isTab }.map { tab ->
            val current = tab == screen || (tab == Screen.HOME && screen == Screen.APPS)
            tabButton(tab, current).also {
                dock.add(it, dp(86), match())
                if (current) dock.current = it
                if (down != null) it.nextFocusDownId = down.id
            }
        }
        tabs.forEachIndexed { i, tab ->
            tab.nextFocusLeftId = tabs.getOrElse(i - 1) { tab }.id
            tab.nextFocusRightId = tabs.getOrElse(i + 1) { tab }.id
            tab.nextFocusUpId = tab.id
        }
        addView(dock, FrameLayout.LayoutParams(wrap(), dp(60), Gravity.END or Gravity.CENTER_VERTICAL))
    }

    private fun tabButton(tab: Screen, current: Boolean): View = vertical(3) {
        val color = if (current) Sapphire.CYAN else Sapphire.TEXT
        gravity = Gravity.CENTER
        background = LensDrawable(context, current)
        add(symbol(tab.symbol, color, 20), wrap())
        add(text(tab.title, 12f, color, bold = true).lines(1), wrap())
        contentDescription = if (current) "${tab.title}, selected" else tab.title
        key("tab.${tab.name}")
        makeFocusable(1.04f) { if (screen == tab) firstFocusable(scroll ?: this@vertical)?.requestFocus() else show(tab) }
    }

    /** The dock. Coming up from the page always lands on the current tab, not the nearest one. */
    private class Dock(context: Context) : LinearLayout(context) {
        var current: View? = null

        init {
            clipChildren = false
            clipToPadding = false
        }

        override fun addFocusables(views: ArrayList<View>, direction: Int, focusableMode: Int) {
            val tab = current
            if (hasFocus() || tab == null) super.addFocusables(views, direction, focusableMode) else views.add(tab)
        }
    }

    // MARK: Onboarding

    private fun welcome(): View = FrameLayout(this).apply {
        addView(HeroArtView(context), FrameLayout.LayoutParams(dp(640), match(), Gravity.END))
        addView(vertical(18) {
            background = GlassDrawable(context, 28f)
            pad(34, 32)
            add(ImageView(context).apply { setImageResource(R.drawable.brand_mark) }, dp(64), dp(64))
            add(text("Keep your people. Skip the pull.", 38f, heavy = true).apply { setLineSpacing(dp(2).toFloat(), 1f) })
            add(note("Instagram and YouTube, without Reels, Shorts or the feed of strangers.", 18f))
            add(View(context), match(), dp(2))
            add(button("Continue", kind = ButtonKind.PRIMARY) { show(Screen.PICK) }, wrap())
        }, FrameLayout.LayoutParams(dp(440), wrap(), Gravity.START or Gravity.CENTER_VERTICAL).apply { leftMargin = dp(56) })
    }

    private fun pickPlatforms(): View = vertical {
        clipChildren = true
        add(horizontal(14) {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(SIDE), dp(24), dp(SIDE), dp(10))
            add(crystalSymbol(Symbol.GRID, 52), dp(52), dp(52))
            add(vertical(6) {
                add(text("Choose your platforms", 28f, heavy = true))
                add(note("You can change this any time.", 16f))
            }, 0, wrap(), 1f)
        })
        val done = button("Continue", kind = ButtonKind.PRIMARY) { if (picked.isNotEmpty()) finishOnboarding() }
        fun renderDone() { done.alpha = if (picked.isEmpty()) 0.45f else 1f }
        val pageScroll = PageScroll(context)
        pageScroll.addView(vertical(12) {
            setPadding(dp(SIDE), dp(8), dp(SIDE), dp(16))
            add(tileGrid(store.platforms, 3, 12) { platform -> pickTile(platform) { renderDone() } })
        })
        scroll = pageScroll
        add(pageScroll, match(), 0, 1f)
        add(horizontal(14) {
            setPadding(dp(SIDE), dp(10), dp(SIDE), dp(22))
            add(done, wrap())
            add(button("Not now") { picked.clear(); finishOnboarding() }, wrap())
        })
        renderDone()
    }

    private fun pickTile(platform: Platform, changed: () -> Unit): View = horizontal(12) {
        val check = symbol(Symbol.CHECK, Sapphire.CYAN, 20)
        fun render() {
            val on = platform.id in picked
            check.visibility = if (on) View.VISIBLE else View.INVISIBLE
            background = GlassDrawable(context, 18f, Sapphire.accent(platform.id), selected = on)
            contentDescription = platform.name + if (on) ", selected" else ""
        }
        gravity = Gravity.CENTER_VERTICAL
        pad(12, 10)
        add(BrandIconView(context, platform.id, 40), wrap())
        add(vertical(3) {
            add(text(platform.name, 16f, bold = true).lines(1))
            add(note(highlights(platform.id), 12f).lines(1))
        }, 0, wrap(), 1f)
        add(check, wrap())
        render()
        makeFocusable(1.04f) {
            if (!picked.add(platform.id)) picked.remove(platform.id)
            render()
            changed()
        }
    }

    private fun finishOnboarding() {
        store.platforms.forEach { prefs.setEnabled(it.id, it.id in picked) }
        prefs.didOnboard = true
        show(Screen.HOME)
    }

    // MARK: Shared pieces

    /** Enabled platforms, starred ones first. */
    fun enabledPlatforms(): List<Platform> =
        store.platforms.filter { prefs.isEnabled(it.id) }.sortedBy { if (prefs.isFavorite(it.id)) 0 else 1 }

    fun crystalSymbol(symbol: Symbol, sizeDp: Int, tint: Int = Sapphire.CYAN): View = FrameLayout(this).apply {
        background = CrystalDrawable(context, sizeDp * 0.3f, tint)
        addView(symbol(symbol, tint, sizeDp / 2), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
    }

    /** A crystal app tile with its name. OK opens it; holding OK stars it. */
    fun appTile(platform: Platform, keyPrefix: String): View = vertical(8) {
        gravity = Gravity.CENTER_HORIZONTAL
        val face = FrameLayout(context).apply {
            background = CrystalDrawable(context, 20f, Sapphire.accent(platform.id))
            addView(BrandIconView(context, platform.id, 46), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER).apply { bottomMargin = dp(2) })
            if (prefs.isFavorite(platform.id)) {
                addView(symbol(Symbol.STAR, android.graphics.Color.rgb(255, 176, 0), 16), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.TOP or Gravity.END).apply { topMargin = dp(6); rightMargin = dp(6) })
            }
            contentDescription = platform.name + if (prefs.isFavorite(platform.id)) ", favorite" else ""
            key("$keyPrefix.${platform.id}")
            makeFocusable(1.1f) { open(platform) }
            setOnLongClickListener { toggleFavorite(platform); true }
        }
        add(face, dp(84), dp(76))
        add(text(platform.name, 13f, bold = true).lines(1).apply { gravity = Gravity.CENTER }, dp(100))
    }

    private fun toggleFavorite(platform: Platform) {
        val on = !prefs.isFavorite(platform.id)
        prefs.setFavorite(platform.id, on)
        Toast.makeText(this, if (on) "${platform.name} moved to the front of My apps" else "${platform.name} is no longer a favorite", Toast.LENGTH_SHORT).show()
        refresh()
    }

    /** Equal columns; a short last row keeps the same tile width. */
    fun <T> tileGrid(items: List<T>, columns: Int, spacingDp: Int, height: Int = match(), make: (T) -> View): LinearLayout = vertical(spacingDp) {
        items.chunked(columns).forEach { line ->
            add(horizontal(spacingDp) {
                line.forEach { add(make(it), 0, height, 1f) }
                repeat(columns - line.size) { add(View(context), 0, 1, 1f) }
            })
        }
    }

    fun firstFocusable(view: View): View? {
        if (view.visibility != View.VISIBLE || !view.isEnabled) return null
        if (view.isFocusable) return view
        if (view is ViewGroup) for (i in 0 until view.childCount) firstFocusable(view.getChildAt(i))?.let { return it }
        return null
    }

    // MARK: Opening

    private fun blockedByFocus(): Boolean {
        if (!focus.isBlocking) return false
        confirm("Focus is on", "Platform opening is blocked inside QuietFeed until the focus session ends.", "View session") { show(Screen.BLOCKING) }
        return true
    }

    fun open(platform: Platform) {
        if (blockedByFocus()) return
        when (val experience = Experience.of(platform.id)) {
            is Experience.NativeApp -> NativeApps.open(this, platform, experience)
            is Experience.InApp -> startActivity(Intent(this, PlayerActivity::class.java).putExtra(PlayerActivity.EXTRA_PLATFORM, platform.id))
        }
    }

    /** Reopens a video in YouTube's TV interface, at [Video.position] unless [fromStart]. */
    fun open(video: Video, fromStart: Boolean = false) {
        if (blockedByFocus()) return
        startActivity(
            Intent(this, PlayerActivity::class.java)
                .putExtra(PlayerActivity.EXTRA_PLATFORM, video.platformId)
                .putExtra(PlayerActivity.EXTRA_VIDEO, video.id)
                .putExtra(PlayerActivity.EXTRA_POSITION, if (fromStart) 0.0 else video.position)
        )
    }

    // MARK: Data

    fun confirmResetInsights() = confirm(
        "Delete weekly insight data?", "This will reset your count of filtered items for this week back to zero.", "Delete", danger = true,
    ) { prefs.resetInsights(); refresh() }

    fun confirmClearHistory() = confirm(
        "Clear watch and usage history?", "Continue Watching and Stats start again from empty. Watch Later is kept.", "Clear", danger = true,
    ) { library.clearHistory(); usage.reset(); refresh() }

    fun confirmDeleteEverything() = confirm(
        "Delete everything QuietFeed has stored on this device?", "You'll be signed out of every platform.", "Delete my data", danger = true,
    ) {
        CookieManager.getInstance().removeAllCookies(null)
        CookieManager.getInstance().flush()
        WebStorage.getInstance().deleteAllData()
        prefs.resetAll()
        picked.clear()
        openFilters.clear()
        channel = Channel.ALL
        show(Screen.WELCOME)
    }

    companion object {
        /** Side margin in dp, inside every TV's overscan area. */
        const val SIDE = 48
    }
}

/** A page's title and one-line explanation. */
fun Context.pageTitle(title: String, subtitle: String): View = vertical(6) {
    add(text(title, 32f, heavy = true))
    add(note(subtitle, 16f))
}

/** Changes a text only when it differs, so a ticking clock doesn't lay the page out for nothing. */
fun TextView.update(value: String) { if (text.toString() != value) text = value }
