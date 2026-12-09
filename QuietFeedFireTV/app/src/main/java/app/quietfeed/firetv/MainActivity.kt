package app.quietfeed.firetv

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.webkit.CookieManager
import android.webkit.WebStorage
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * Onboarding, then the three tabs the iOS app has room for on a TV: Home, Filters and Settings.
 * Each screen is rebuilt when shown, so it always reflects the saved switches.
 */
class MainActivity : Activity() {

    private enum class Screen { WELCOME, PICK, HOME, FILTERS, BLOCKING, STATS, SETTINGS }

    private lateinit var prefs: Prefs
    private lateinit var store: RuleStore
    private var screen = Screen.HOME
    private val picked = mutableSetOf<String>()
    /** Where focus starts on the screen being built: content first, as TV apps do, not the tab bar. */
    private var preferredFocus: View? = null

    private fun <V : View> V.preferred(): V {
        if (preferredFocus == null) preferredFocus = this
        return this
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        prefs = Prefs(this)
        store = RuleStore.get(this)
        val saved = savedInstanceState?.getString("screen")?.let { Screen.valueOf(it) }
        show(saved ?: if (prefs.didOnboard) Screen.HOME else Screen.WELCOME)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("screen", screen.name)
    }

    /** Coming back from a platform: refresh, so this week's count is current. */
    override fun onRestart() {
        super.onRestart()
        if (screen == Screen.HOME) show(Screen.HOME)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        if (keyCode == KeyEvent.KEYCODE_BACK) {
            goBack()
            return true
        }
        return super.onKeyUp(keyCode, event)
    }

    @Deprecated("Kept for Fire OS versions that deliver Back here instead of as a key event.")
    override fun onBackPressed() {
        goBack()
    }

    private fun goBack() {
        when (screen) {
            Screen.FILTERS, Screen.BLOCKING, Screen.STATS, Screen.SETTINGS -> show(Screen.HOME)
            Screen.PICK -> show(Screen.WELCOME)
            else -> finish()
        }
    }

    private fun show(next: Screen) {
        screen = next
        preferredFocus = null
        val content = when (next) {
            Screen.WELCOME -> welcome()
            Screen.PICK -> pickPlatforms()
            Screen.HOME -> page(Screen.HOME, home())
            Screen.FILTERS -> page(Screen.FILTERS, filters())
            Screen.BLOCKING -> page(Screen.BLOCKING, blocking())
            Screen.STATS -> page(Screen.STATS, stats())
            Screen.SETTINGS -> page(Screen.SETTINGS, settings())
        }
        setContentView(content)
        content.post { (preferredFocus ?: firstFocusable(content))?.requestFocus() }
    }

    // MARK: Onboarding

    private fun welcome(): View = centered {
        add(text("QuietFeed", 22f, Ui.ACCENT, bold = true))
        add(text("Keep your people. Skip the pull.", 44f, bold = true).apply { setPadding(0, dp(12), 0, dp(12)) })
        add(text("Instagram and YouTube, without Reels, Shorts or the feed of strangers.", 22f, Ui.TEXT_MUTED))
        add(horizontal { setPadding(0, dp(40), 0, 0); add(pillButton("Get started", primary = true) { show(Screen.PICK) }, wrap()) })
    }

    private fun pickPlatforms(): View = vertical(16) {
        setBackgroundColor(Ui.BG)
        setPadding(dp(32), dp(24), dp(32), dp(24))
        add(text("Choose your platforms", 34f, bold = true))
        add(text("You can change this any time.", 20f, Ui.TEXT_MUTED).apply { setPadding(0, dp(6), 0, dp(24)) })
        val continueButton = pillButton("Continue", primary = true) {
            if (picked.isEmpty()) return@pillButton
            store.platforms.forEach { prefs.setEnabled(it.id, it.id in picked) }
            prefs.didOnboard = true
            show(Screen.HOME)
        }
        fun refreshContinue() { continueButton.alpha = if (picked.isEmpty()) 0.4f else 1f }
        val picker = grid(store.platforms, columns = 3, spacingDp = 16) { platform ->
            val card = platformCard(platform, selectable = true, selected = platform.id in picked, compact = true)
            card.makeFocusable {
                if (!picked.add(platform.id)) picked.remove(platform.id)
                (card.tag as TextView).text = checkLabel(platform.id in picked)
                refreshContinue()
            }
            card to Pair(0, dp(128))
        }
        add(ScrollView(this@MainActivity).apply { isFillViewport = true; addView(picker) }, match(), 0, 1f)
        add(horizontal { add(continueButton, wrap()) })
        refreshContinue()
    }

    // MARK: Tabs

    /** A tab bar along the top and the screen's content underneath, scrollable. */
    private fun page(current: Screen, body: View): View {
        val root = vertical {
            setBackgroundColor(Ui.BG)
            setPadding(dp(56), dp(32), dp(56), 0)
        }
        root.add(horizontal(8) {
            gravity = Gravity.CENTER_VERTICAL
            add(text("QF", 22f, Ui.ACCENT, bold = true).apply { contentDescription = "QuietFeed" }, wrap())
            listOf(Screen.HOME to "Home", Screen.FILTERS to "Filters", Screen.BLOCKING to "Blocking", Screen.STATS to "Stats", Screen.SETTINGS to "Settings").forEach { (tab, label) ->
                add(tabButton(label, selected = tab == current) { if (tab != screen) show(tab) }, 0, wrap(), 1f)
            }
        })
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            clipToPadding = false
            setPadding(0, dp(28), 0, dp(40))
            addView(body)
        }
        // Room for focused cards to grow without being clipped.
        body.setPadding(dp(8), dp(8), dp(8), dp(8))
        root.add(scroll, match(), 0, 1f)
        return root
    }

    private fun tabButton(label: String, selected: Boolean, onClick: () -> Unit): TextView =
        text(label, 18f, if (selected) Ui.ON_ACCENT else Ui.TEXT, bold = true).apply {
            gravity = Gravity.CENTER
            setSingleLine(true)
            setPadding(dp(6), dp(10), dp(6), dp(10))
            background = if (selected) rounded(Ui.ACCENT, 999) else focusBackground(999)
            makeFocusable(1.06f, onClick)
            if (selected) setOnFocusChangeListener { v, has ->
                background = if (has) rounded(Ui.ACCENT, 999, Ui.TEXT, 3) else rounded(Ui.ACCENT, 999)
                v.animate().scaleX(if (has) 1.06f else 1f).scaleY(if (has) 1.06f else 1f).setDuration(120).start()
            }
        }

    private fun showPlaybackHistory() {
        val records = prefs.playbackHistory().filter { prefs.isEnabled(it.platformId) }
        if (records.isEmpty()) {
            AlertDialog.Builder(this).setTitle("Continue Watching")
                .setMessage("Open a supported media page and use Menu > Remember playback.")
                .setPositiveButton("OK", null).show()
            return
        }
        AlertDialog.Builder(this).setTitle("Continue Watching — reopen media")
            .setItems(records.map { record ->
                record.title + (record.recordedTimeLabel?.let { " — $it recorded" } ?: " — position unknown")
            }.toTypedArray()) { _, index ->
                val record = records[index]
                val time = record.recordedTimeLabel
                AlertDialog.Builder(this).setTitle(record.title)
                    .setMessage(if (time != null) "Last recorded position: $time. Reopen the video and use the provider's playback controls to resume. QuietFeed does not seek automatically." else "Playback position unavailable. Reopen the media using the provider's controls.")
                    .setPositiveButton("Reopen") { _, _ -> store.platform(record.platformId)?.let { open(it, record.url) } }
                    .setNeutralButton("Remove") { _, _ ->
                        AlertDialog.Builder(this).setTitle("Remove this playback record?")
                            .setPositiveButton("Remove") { _, _ -> prefs.removePlayback(record.platformId, record.url); showPlaybackHistory() }
                            .setNegativeButton("Cancel", null).show()
                    }.setNegativeButton("Back") { _, _ -> showPlaybackHistory() }.show()
            }.setNegativeButton("Close", null).show()
    }

    private fun showLibrary() {
        val items = prefs.savedLinks()
        if (items.isEmpty()) {
            AlertDialog.Builder(this).setTitle("Saved library").setMessage("Save a supported media page from the player menu.")
                .setPositiveButton("OK", null).show()
            return
        }
        val collections = items.map { it.collection }.distinct().sorted()
        AlertDialog.Builder(this).setTitle("Saved library")
            .setItems(collections.toTypedArray()) { _, index ->
                val group = items.filter { it.collection == collections[index] }
                AlertDialog.Builder(this).setTitle(collections[index])
                    .setItems(group.map { it.title }.toTypedArray()) { _, position -> showSavedActions(group[position]) }.show()
            }.setNegativeButton("Close", null).show()
    }

    private fun showSavedActions(item: SavedLink) {
        AlertDialog.Builder(this).setTitle(item.title)
            .setItems(arrayOf("Open", "Move to collection", "Remove")) { _, index ->
                when (index) {
                    0 -> {
                        val platform = store.platform(item.platformId)
                        if (platform != null && prefs.isEnabled(platform.id)) open(platform, item.url)
                        else AlertDialog.Builder(this).setMessage("Enable this platform in Settings first.").setPositiveButton("OK", null).show()
                    }
                    1 -> {
                        val input = android.widget.EditText(this).apply {
                            setSingleLine(true)
                            filters = arrayOf(android.text.InputFilter.LengthFilter(60))
                            setText(item.collection)
                        }
                        AlertDialog.Builder(this).setTitle("Collection name").setView(input)
                            .setPositiveButton("Save") { _, _ -> prefs.moveLink(item, input.text.toString()); showLibrary() }
                            .setNegativeButton("Cancel", null).show()
                    }
                    2 -> AlertDialog.Builder(this).setTitle("Remove saved item?")
                        .setPositiveButton("Remove") { _, _ -> prefs.removeLink(item); showLibrary() }
                        .setNegativeButton("Cancel", null).show()
                }
            }.setNegativeButton("Back") { _, _ -> showLibrary() }.show()
    }

    private fun showSearch() {
        val input = android.widget.EditText(this).apply {
            hint = "Platform, saved title or collection"
            setSingleLine(true)
            filters = arrayOf(android.text.InputFilter.LengthFilter(200))
        }
        AlertDialog.Builder(this).setTitle("Search QuietFeed")
            .setView(input)
            .setPositiveButton("Search") { _, _ ->
                LocalSearch.normalize(input.text.toString())?.let { showSearchResults(it) }
            }
            .setNeutralButton("Recent searches") { _, _ ->
                val history = prefs.launcherSearchHistory()
                if (history.isEmpty()) {
                    AlertDialog.Builder(this).setMessage("No recent searches").setPositiveButton("OK", null).show()
                } else {
                    AlertDialog.Builder(this).setTitle("Recent searches")
                        .setItems(history.toTypedArray()) { _, index -> showSearchResults(history[index]) }.show()
                }
            }
            .setNegativeButton("Cancel", null).show()
    }

    private fun showSearchResults(query: String) {
        val valid = LocalSearch.normalize(query) ?: return
        val labels = mutableListOf<String>()
        val actions = mutableListOf<() -> Boolean>()
        store.platforms.filter { prefs.isEnabled(it.id) && LocalSearch.matches(valid, it.name) }.forEach { platform ->
            labels.add("Platform · ${platform.name}")
            actions.add { open(platform) }
        }
        prefs.savedLinks().filter { prefs.isEnabled(it.platformId) && LocalSearch.matches(valid, it.title, it.collection) }.forEach { item ->
            val platform = store.platform(item.platformId) ?: return@forEach
            labels.add("Library · ${item.title}")
            actions.add { open(platform, item.url) }
        }
        prefs.playbackHistory().filter { prefs.isEnabled(it.platformId) && LocalSearch.matches(valid, it.title) }.forEach { item ->
            val platform = store.platform(item.platformId) ?: return@forEach
            labels.add("History · ${item.title}")
            actions.add { open(platform, item.url) }
        }
        if (labels.isEmpty()) {
            AlertDialog.Builder(this).setTitle("No local matches")
                .setMessage("Search enabled platforms, saved titles or collections. For online content, open a provider and use its search.")
                .setPositiveButton("Search again") { _, _ -> showSearch() }.setNegativeButton("Close", null).show()
            return
        }
        AlertDialog.Builder(this).setTitle("Local search results")
            .setItems(labels.toTypedArray()) { _, index ->
                if (actions[index]()) prefs.recordLauncherSearch(valid)
            }.setNegativeButton("Cancel", null).show()
    }

    private fun home(): View = vertical(28) {
        add(text("Your calmer entertainment hub", 32f, bold = true))
        add(horizontal(8) {
            add(pillButton("Search") { showSearch() }, 0, wrap(), 1f)
            add(pillButton("Library") { showLibrary() }, 0, wrap(), 1f)
            add(pillButton("Continue") { showPlaybackHistory() }, 0, wrap(), 1f)
        })
        val enabled = store.platforms.filter { prefs.isEnabled(it.id) }.sortedByDescending { prefs.isFavorite(it.id) }
        val recent = enabled.sortedByDescending { prefs.lastOpened(it.id) }.filter { prefs.lastOpened(it.id) > 0 }.take(4)
        if (recent.isNotEmpty()) {
            add(text("Recently opened", 22f, bold = true))
            add(grid(recent, columns = 2, spacingDp = 12) { platform ->
                pillButton(platform.name) { open(platform) } to Pair(0, wrap())
            })
        }
        if (enabled.isEmpty()) {
            add(text("No platforms on your home screen yet. Turn some on in Settings.", 20f, Ui.TEXT_MUTED))
        } else {
            add(grid(enabled, columns = 3, spacingDp = 28) { platform ->
                val card = platformCard(platform, selectable = false, selected = false).preferred()
                card.makeFocusable { open(platform) }
                card to Pair(0, dp(170))
            })
        }
        add(insightsCard(), wrap())
        add(text("Inside a platform, the arrows move between videos and buttons, OK selects, and ≡ opens the menu.", 16f, Ui.TEXT_MUTED))
    }

    private fun insightsCard(): View = vertical {
        background = rounded(Ui.SURFACE, 20, Ui.BORDER, 1)
        setPadding(dp(28), dp(22), dp(28), dp(22))
        add(text("Your Weekly Insights", 18f, Ui.TEXT_MUTED, bold = true))
        add(horizontal(12) {
            gravity = Gravity.BOTTOM
            add(text(prefs.totalHidden().toString(), 48f, Ui.ACCENT, bold = true), wrap())
            add(text("items filtered this week", 20f).apply { setPadding(0, 0, 0, dp(10)) }, wrap())
        })
    }

    private fun filters(): View = vertical(32) {
        add(text("Filters", 32f, bold = true))
        add(text("Choose what QuietFeed hides on embedded pages. External apps are not filtered.", 18f, Ui.TEXT_MUTED))
        store.platforms.filter { Experience.of(it.id) is Experience.NativeApp }.let { external ->
            if (external.isNotEmpty()) add(text("External apps (no QuietFeed filtering): " + external.joinToString(", ") { it.name }, 16f, Ui.TEXT_MUTED))
        }
        store.platforms.filter { Experience.of(it.id) is Experience.InApp }.forEach { platform ->
            val toggles = Experience.visibleToggles(platform.id, store.toggles(platform.id))
            if (toggles.isEmpty()) return@forEach
            add(vertical(12) {
                add(text(platform.name, 24f, Ui.tint(platform.id), bold = true))
                toggles.forEach { toggle ->
                    add(switchRow(toggle.title, toggle.detail, { prefs.toggles(platform.id)[toggle.key] ?: toggle.defaultOn }) { on ->
                        prefs.setToggle(platform.id, toggle.key, on)
                    }.preferred())
                }
            })
        }
    }

    private fun blocking(): View = vertical(24) {
        add(text("Blocking", 32f, bold = true))
        add(text("Local Focus controls for QuietFeed launchers only.", 18f, Ui.TEXT_MUTED))
        val remaining = prefs.focusRemaining()
        val countdown = text(if (remaining > 0) "Focus active — ${(remaining + 59999) / 60000} min remaining" else "Focus ready", 26f, Ui.ACCENT, bold = true)
        add(countdown)
        val ticker = object : Runnable {
            override fun run() {
                if (!countdown.isAttachedToWindow || isFinishing || isDestroyed) return
                val left = prefs.focusRemaining()
                countdown.text = if (left > 0) "Focus active — ${(left + 999) / 1000 / 60} min ${(left + 999) / 1000 % 60} sec remaining" else "Focus ready"
                if (left > 0) countdown.postDelayed(this, 1000)
            }
        }
        countdown.addOnAttachStateChangeListener(object : View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(view: View) { view.post(ticker) }
            override fun onViewDetachedFromWindow(view: View) { view.removeCallbacks(ticker) }
        })
        add(switchRow("Block QuietFeed platforms", "Only while a Focus session is active", { prefs.blocksPlatforms }) { prefs.blocksPlatforms = it })
        add(horizontal(16) {
            listOf(15, 25, 50).forEach { minutes ->
                add(pillButton("$minutes min") { prefs.startFocus(minutes); show(Screen.BLOCKING) }, wrap())
            }
        })
        add(pillButton("Custom duration") {
            val input = android.widget.EditText(this@MainActivity).apply {
                hint = "1–180 minutes"
                inputType = android.text.InputType.TYPE_CLASS_NUMBER
                filters = arrayOf(android.text.InputFilter.LengthFilter(3))
            }
            val dialog = AlertDialog.Builder(this@MainActivity).setTitle("Focus duration")
                .setView(input).setPositiveButton("Start", null).setNegativeButton("Cancel", null).create()
            dialog.setOnShowListener {
                dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener {
                    val value = input.text.toString().toIntOrNull()
                    if (value == null || value !in 1..180) input.error = "Enter 1–180 minutes"
                    else { prefs.startFocus(value); dialog.dismiss(); show(Screen.BLOCKING) }
                }
            }
            dialog.show()
        }, wrap())
        add(pillButton("End focus session") { prefs.endFocus(); show(Screen.BLOCKING) }.preferred(), wrap())
        add(text("Per-platform controls", 24f, bold = true))
        store.platforms.filter { prefs.isEnabled(it.id) }.forEach { platform ->
            add(switchRow(platform.name, "Block new launches during Focus", { prefs.blocksDuringFocus(platform.id) }) { prefs.setBlocksDuringFocus(platform.id, it) })
            val limit = prefs.dailyLaunchLimit(platform.id)
            add(pillButton("Daily launches: ${prefs.dailyLaunchCount(platform.id)} / ${if (limit == 0) "unlimited" else limit.toString()}") {
                val choices = listOf(0, 1, 3, 5, 10, 20)
                AlertDialog.Builder(this@MainActivity).setTitle("${platform.name} daily launch limit")
                    .setItems(choices.map { if (it == 0) "Unlimited" else "$it launches" }.toTypedArray()) { _, index ->
                        prefs.setDailyLaunchLimit(platform.id, choices[index]); show(Screen.BLOCKING)
                    }.setNegativeButton("Cancel", null).show()
            }, wrap())
        }
        add(text("Limits count requested QuietFeed launches, reset by local calendar day, and do not measure viewing time or block apps opened outside QuietFeed.", 16f, Ui.TEXT_MUTED))
    }

    private fun stats(): View = vertical(20) {
        add(text("Statistics", 32f, bold = true))
        add(insightsCard(), wrap())
        val counts = prefs.dailyHidden()
        listOf("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday").forEachIndexed { index, day ->
            add(horizontal(16) {
                add(text(day, 20f), 0, wrap(), 1f)
                add(text(counts[index].toString(), 20f, Ui.ACCENT, bold = true), wrap())
            })
        }
        add(pillButton("Refresh") { show(Screen.STATS) }.preferred(), wrap())
        add(text("Counts are reported by QuietFeed filters; external apps are not measured.", 16f, Ui.TEXT_MUTED))
    }

    private fun showCompatibility() {
        val entries = store.platforms.map { it.name + " — " + Experience.compatibilityLabel(it.id) }
        AlertDialog.Builder(this).setTitle("Provider compatibility")
            .setItems(entries.toTypedArray(), null)
            .setPositiveButton("Close", null).show()
    }

    private fun settings(): View = vertical(32) {
        add(text("Settings", 32f, bold = true))
        add(pillButton("Provider compatibility") { showCompatibility() }, wrap())
        add(vertical(12) {
            add(text("Platforms on your home screen", 22f, bold = true))
            store.platforms.forEach { platform ->
                add(switchRow(platform.name, platform.tagline, { prefs.isEnabled(platform.id) }) { on ->
                    prefs.setEnabled(platform.id, on)
                }.preferred())
            }
        })
        add(vertical(12) {
            add(text("Favorite platforms", 22f, bold = true))
            store.platforms.filter { prefs.isEnabled(it.id) }.forEach { platform ->
                add(switchRow(platform.name, "Show first on Home", { prefs.isFavorite(platform.id) }) { on ->
                    prefs.setFavorite(platform.id, on)
                })
            }
        })
        add(vertical(12) {
            add(text("Your data", 22f, bold = true))
            add(text("Embedded providers share a website session store. External apps manage their own accounts.", 16f, Ui.TEXT_MUTED))
            add(pillButton("Clear embedded provider sessions") { confirmClearSessions() }, wrap())
            add(pillButton("Clear playback history") {
                AlertDialog.Builder(this@MainActivity).setTitle("Clear playback history?")
                    .setPositiveButton("Clear") { _, _ -> prefs.clearPlaybackHistory() }
                    .setNegativeButton("Cancel", null).show()
            }, wrap())
            add(pillButton("Clear search history") {
                AlertDialog.Builder(this@MainActivity).setTitle("Clear search history?")
                    .setPositiveButton("Clear") { _, _ -> prefs.clearLauncherSearchHistory() }
                    .setNegativeButton("Cancel", null).show()
            }, wrap())
            add(text("Resets the count of items filtered this week back to zero.", 16f, Ui.TEXT_MUTED))
            add(horizontal { add(pillButton("Delete weekly insight data") { confirmResetInsights() }, wrap()) })
            add(text("Signs you out of every platform in QuietFeed, clears your weekly insights and resets every switch, as on first launch.", 16f, Ui.TEXT_MUTED))
            add(horizontal { add(pillButton("Delete my data") { confirmDeleteEverything() }.apply { setTextColor(Ui.DANGER) }, wrap()) })
        })
        add(text("QuietFeed is independent and not affiliated with Instagram, Meta, YouTube or Google.", 16f, Ui.TEXT_MUTED))
    }

    // MARK: Pieces

    private fun platformCard(platform: Platform, selectable: Boolean, selected: Boolean, compact: Boolean = false): LinearLayout = vertical {
        background = focusBackground(24)
        val pad = if (compact) 16 else 22
        setPadding(dp(22), dp(pad), dp(22), dp(pad))
        val top = horizontal {
            add(text(Ui.glyph(platform.id), if (compact) 28f else 40f, Ui.tint(platform.id), bold = true), 0, wrap(), 1f)
            if (selectable) {
                val check = text(checkLabel(selected), 18f, Ui.ACCENT, bold = true)
                add(check, wrap())
                this@vertical.tag = check
            }
        }
        add(top)
        add(View(context), match(), 0, 1f)
        add(text(platform.name, if (compact) 20f else 23f, bold = true).apply { maxLines = 2; ellipsize = android.text.TextUtils.TruncateAt.END })
        val badge = Experience.compatibilityLabel(platform.id)
        add(text(badge, 15f, Ui.TEXT_MUTED).apply { maxLines = 1 })
    }

    /** Lays items out in rows of [columns]; [make] returns each view and its size. */
    private fun <T> grid(items: List<T>, columns: Int, spacingDp: Int, make: (T) -> Pair<View, Pair<Int, Int>>): View =
        vertical(spacingDp) {
            items.chunked(columns).forEach { row ->
                add(horizontal(spacingDp) {
                    row.forEach { item ->
                        val (view, size) = make(item)
                        add(view, 0, size.second, 1f)
                    }
                    repeat(columns - row.size) { add(View(context), 0, 1, 1f) }
                }, match())
            }
        }

    private fun checkLabel(selected: Boolean) = if (selected) "✓ On" else "Off"

    private fun centered(block: LinearLayout.() -> Unit): View = FrameLayout(this).apply {
        setBackgroundColor(Ui.BG)
        addView(vertical { block() }, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER).apply {
            leftMargin = dp(80); rightMargin = dp(80)
        })
    }

    private fun firstFocusable(view: View): View? {
        if (view.isFocusable && view.visibility == View.VISIBLE) return view
        if (view is android.view.ViewGroup) {
            for (i in 0 until view.childCount) firstFocusable(view.getChildAt(i))?.let { return it }
        }
        return null
    }

    private fun open(platform: Platform, savedUrl: String? = null): Boolean {
        if (FocusPolicy.focusBlocked(prefs.blocksPlatforms, prefs.blocksDuringFocus(platform.id), prefs.focusRemaining())) {
            AlertDialog.Builder(this).setTitle("Focus session active")
                .setMessage("End your Focus session in Blocking before opening a platform.")
                .setPositiveButton("OK", null).show()
            return false
        }
        if (FocusPolicy.limitReached(prefs.dailyLaunchLimit(platform.id), prefs.dailyLaunchCount(platform.id))) {
            AlertDialog.Builder(this).setTitle("Daily launch limit reached").setMessage("Change the limit in Blocking or return tomorrow.").setPositiveButton("OK", null).show()
            return false
        }
        prefs.recordOpened(platform.id)
        val experience = Experience.of(platform.id)
        if (experience is Experience.NativeApp) {
            NativeApps.open(this, platform, experience.packageName)
            return true
        }
        startActivity(Intent(this, PlayerActivity::class.java).putExtra(PlayerActivity.EXTRA_PLATFORM, platform.id)
            .putExtra(PlayerActivity.EXTRA_SAVED_URL, savedUrl))
        return true
    }

    // MARK: Data

    private fun confirmResetInsights() {
        AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
            .setTitle("Delete weekly insight data?")
            .setMessage("This will reset your count of filtered items for this week back to zero.")
            .setPositiveButton("Delete") { _, _ -> prefs.resetInsights() }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun clearEmbeddedSessions(onComplete: () -> Unit) {
        CookieManager.getInstance().removeAllCookies {
            CookieManager.getInstance().flush()
            WebStorage.getInstance().deleteAllData()
            if (!isFinishing && !isDestroyed) onComplete()
        }
    }

    private fun confirmClearSessions() {
        AlertDialog.Builder(this).setTitle("Clear embedded provider sessions?")
            .setMessage("Removes shared website cookies and storage. Saved library, preferences and external app accounts stay unchanged.")
            .setPositiveButton("Clear") { _, _ ->
                clearEmbeddedSessions {
                    android.widget.Toast.makeText(this, "Website session clear requested", android.widget.Toast.LENGTH_LONG).show()
                }
            }.setNegativeButton("Cancel", null).show()
    }

    private fun confirmDeleteEverything() {
        AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
            .setTitle("Delete everything QuietFeed has stored on this device?")
            .setMessage("You'll be signed out of every platform.")
            .setPositiveButton("Delete my data") { _, _ ->
                clearEmbeddedSessions {
                    prefs.resetAll()
                    picked.clear()
                    show(Screen.WELCOME)
                }
            }
            .setNegativeButton("Cancel", null)
            .show()
    }
}
