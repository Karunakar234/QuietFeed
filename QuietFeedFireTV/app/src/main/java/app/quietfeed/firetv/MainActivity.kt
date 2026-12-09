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
 * Onboarding and five TV tabs: Home, Filters, Blocking, Stats and Settings.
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
    private var activeTab: View? = null
    private var lastPlatformId: String? = null
    private var returningToHome = false
    private val iconCache = mutableMapOf<String, android.graphics.drawable.Drawable.ConstantState?>()
    private enum class SettingsSection { ROOT, APPS, FAVORITES, ACCOUNTS, HISTORY, ABOUT }
    private var settingsSection = SettingsSection.ROOT
    private var settingsReturn: SettingsSection? = null

    private fun <V : View> V.preferred(): V {
        if (preferredFocus == null) preferredFocus = this
        return this
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        prefs = Prefs(this)
        prefs.removeLegacyFocusSettings()
        store = RuleStore.get(this)
        val saved = savedInstanceState?.getString("screen")?.let { runCatching { Screen.valueOf(it) }.getOrNull() }
        settingsSection = savedInstanceState?.getString("settingsSection")?.let { runCatching { SettingsSection.valueOf(it) }.getOrNull() } ?: SettingsSection.ROOT
        val available = store.platforms.map { it.id }.toSet()
        picked.addAll(savedInstanceState?.getStringArrayList("picked")?.filter { it in available }.orEmpty())
        show(saved ?: if (prefs.didOnboard) Screen.HOME else Screen.WELCOME)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("screen", screen.name)
        outState.putString("settingsSection", settingsSection.name)
        outState.putStringArrayList("picked", ArrayList(picked))
    }

    /** Coming back from a platform: refresh, so this week's count is current. */
    override fun onRestart() {
        super.onRestart()
        if (screen == Screen.HOME) {
            returningToHome = true
            show(Screen.HOME)
            returningToHome = false
        }
    }

    // Keep horizontal remote movement within the current shelf, including its endpoints.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val current = currentFocus
        if (screen == Screen.HOME && current != null && current.tag == "home-shelf-card" &&
            (event.keyCode == KeyEvent.KEYCODE_DPAD_LEFT || event.keyCode == KeyEvent.KEYCODE_DPAD_RIGHT)) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                val targetId = if (event.keyCode == KeyEvent.KEYCODE_DPAD_LEFT) current.nextFocusLeftId else current.nextFocusRightId
                val target = window.decorView.findViewById<View>(targetId)
                if (target != null && target.tag == "home-shelf-card" && target !== current && target.requestFocus()) {
                    target.requestRectangleOnScreen(android.graphics.Rect(0, 0, target.width, target.height), false)
                }
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        if (keyCode == KeyEvent.KEYCODE_MENU && prefs.didOnboard) {
            showQuickActions()
            return true
        }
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

    private fun showQuickActions() {
        AlertDialog.Builder(this).setTitle("Quick actions")
            .setItems(arrayOf("Home", "Search", "Saved library", "Continue Watching", "Content blocking", "Settings")) { _, index ->
                when (index) {
                    0 -> show(Screen.HOME)
                    1 -> showSearch()
                    2 -> showLibrary()
                    3 -> showPlaybackHistory()
                    4 -> show(Screen.BLOCKING)
                    5 -> show(Screen.SETTINGS)
                }
            }.setNegativeButton("Close", null).show()
    }

    private fun goBack() {
        when (screen) {
            Screen.SETTINGS -> if (settingsSection != SettingsSection.ROOT) {
                settingsReturn = settingsSection
                settingsSection = SettingsSection.ROOT
                show(Screen.SETTINGS)
            } else show(Screen.HOME)
            Screen.FILTERS, Screen.BLOCKING, Screen.STATS -> show(Screen.HOME)
            Screen.PICK -> show(Screen.WELCOME)
            else -> finish()
        }
    }

    private fun show(next: Screen) {
        if (next != Screen.SETTINGS) { settingsSection = SettingsSection.ROOT; settingsReturn = null }
        screen = next
        iconCache.clear()
        preferredFocus = null
        activeTab = null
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
        val initial = preferredFocus ?: firstFocusable(content)
        content.post { if (content.isAttachedToWindow) initial?.requestFocus() }
    }

    // MARK: Onboarding

    private fun welcome(): View = centered {
        add(text("QuietFeed for Fire TV", 30f, Ui.ACCENT, bold = true))
        add(text("Your apps. One remote.", 42f, bold = true))
        add(text("Choose your entertainment apps. Sign in on each provider when you open it.", 22f, Ui.TEXT_MUTED))
        add(text("▲ ▼ ◀ ▶  Move     OK  Select     Back  Return", 18f, Ui.TEXT_MUTED))
        add(horizontal { setPadding(0, dp(28), 0, 0); add(pillButton("Get started", primary = true) { show(Screen.PICK) }.preferred(), wrap()) })
    }

    private fun pickPlatforms(): View = vertical(12) {
        setBackgroundColor(Ui.BG)
        setPadding(dp(32), dp(20), dp(32), dp(20))
        add(text("Choose your apps", 32f, bold = true))
        val count = text("", 18f, Ui.TEXT_MUTED)
        add(count)
        fun finishSetup() {
            store.platforms.forEach { prefs.setEnabled(it.id, it.id in picked) }
            prefs.didOnboard = true
            show(Screen.HOME)
        }
        val continueButton = pillButton("Continue", primary = true) {
            if (picked.isNotEmpty()) finishSetup()
        }
        fun refreshContinue() {
            count.text = "${picked.size} selected · OK to toggle an app"
            continueButton.alpha = if (picked.isEmpty()) 0.4f else 1f
            continueButton.isEnabled = picked.isNotEmpty()
        }
        val picker = grid(store.platforms, columns = TvLayout.columns(resources.configuration.screenWidthDp), spacingDp = 16) { platform ->
            val card = platformCard(platform, selectable = true, selected = platform.id in picked, compact = true)
            card.makeFocusable {
                if (!picked.add(platform.id)) picked.remove(platform.id)
                (card.tag as TextView).text = checkLabel(platform.id in picked)
                card.contentDescription = platform.name + if (platform.id in picked) ", selected" else ", not selected"
                refreshContinue()
            }
            card.contentDescription = platform.name + if (platform.id in picked) ", selected" else ", not selected"
            card.preferred()
            card to Pair(0, dp(136))
        }
        add(ScrollView(this@MainActivity).apply { isFillViewport = true; addView(picker) }, match(), 0, 1f)
        add(horizontal(12) {
            add(continueButton, 0, wrap(), 1f)
            add(pillButton("Select all") {
                picked.addAll(store.platforms.map { it.id })
                show(Screen.PICK)
            }, 0, wrap(), 1f)
            add(pillButton("Skip for now") { picked.clear(); finishSetup() }, 0, wrap(), 1f)
        })
        refreshContinue()
    }

    // MARK: Tabs

    /** A tab bar along the top and the screen's content underneath, scrollable. */
    private fun page(current: Screen, body: View): View {
        val root = vertical {
            setBackgroundColor(Ui.BG)
            setPadding(dp(32), dp(20), dp(32), dp(12))
        }
        root.add(horizontal(8) {
            gravity = Gravity.CENTER_VERTICAL
            add(text("QF", 22f, Ui.ACCENT, bold = true).apply { contentDescription = "QuietFeed" }, wrap())
            val buttons = listOf(Screen.HOME to "Home", Screen.FILTERS to "Filters", Screen.BLOCKING to "Blocking", Screen.STATS to "Stats", Screen.SETTINGS to "Settings").map { (tab, label) ->
                tabButton(label, selected = tab == current) { if (tab != screen) show(tab) }.apply {
                    id = View.generateViewId()
                    if (tab == current) activeTab = this
                    add(this, 0, wrap(), 1f)
                }
            }
            buttons.forEachIndexed { index, button ->
                button.nextFocusLeftId = buttons.getOrNull(index - 1)?.id ?: button.id
                button.nextFocusRightId = buttons.getOrNull(index + 1)?.id ?: button.id
                button.nextFocusUpId = button.id
            }
        })
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            clipToPadding = false
            setPadding(0, dp(16), 0, dp(16))
            addView(body)
        }
        // Room for focused cards to grow without being clipped.
        body.setPadding(dp(8), dp(8), dp(8), dp(8))
        root.add(scroll, match(), 0, 1f)
        val first = firstFocusable(body)
        if (first != null) {
            if (first.id == View.NO_ID) first.id = View.generateViewId()
            activeTab?.let { tab -> tab.nextFocusDownId = first.id; first.nextFocusUpId = tab.id }
        }
        root.add(text("▲ ▼ ◀ ▶  Navigate     OK  Select     ≡  Quick actions     Back  Return", 15f, Ui.TEXT_MUTED).apply { gravity = Gravity.CENTER; setPadding(0, dp(8), 0, dp(4)) })
        return root
    }

    private fun tabButton(label: String, selected: Boolean, onClick: () -> Unit): TextView =
        text(label, 18f, if (selected) Ui.ON_ACCENT else Ui.TEXT, bold = true).apply {
            gravity = Gravity.CENTER
            setSingleLine(true)
            minimumHeight = dp(48)
            setPadding(dp(6), dp(10), dp(6), dp(10))
            background = if (selected) rounded(Ui.ACCENT, 999) else focusBackground(999)
            makeFocusable(1.06f, onClick = onClick)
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

    private fun showSearch(initial: String = "") {
        RemoteSearchKeyboard(this, initial, prefs.launcherSearchHistory(),
            store.platforms.filter { prefs.isEnabled(it.id) }.map { it.name }) { query ->
            showSearchResults(query)
        }.show()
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
                .setPositiveButton("Search again") { _, _ -> showSearch(valid) }.setNegativeButton("Close", null).show()
            return
        }
        AlertDialog.Builder(this).setTitle("Local search results")
            .setItems(labels.toTypedArray()) { _, index ->
                if (actions[index]()) prefs.recordLauncherSearch(valid)
            }.setNegativeButton("Close", null).setNeutralButton("Edit search") { _, _ -> showSearch(valid) }.show()
    }

    private fun home(): View = vertical(28) {
        add(text("Your apps", 32f, bold = true))
        add(horizontal(8) {
            add(pillButton("Search") { showSearch() }.preferred(), 0, wrap(), 1f)
            add(pillButton("Library") { showLibrary() }, 0, wrap(), 1f)
            add(pillButton("Continue") { showPlaybackHistory() }, 0, wrap(), 1f)
        })
        val enabled = store.platforms.filter { prefs.isEnabled(it.id) }
        val favorites = enabled.filter { prefs.isFavorite(it.id) }
        val selectedTitle = text("Choose an app", 24f, bold = true).apply { tag = "home-selected-title" }
        val selectedDetail = text("Use the remote arrows to browse.", 16f, Ui.TEXT_MUTED)
        fun selected(platform: Platform) {
            selectedTitle.text = platform.name
            selectedDetail.text = Experience.compatibilityLabel(platform.id) + "  •  OK to open"
        }
        if (enabled.isNotEmpty()) add(vertical(4) {
            background = rounded(Ui.SURFACE, 18, Ui.BORDER, 1)
            setPadding(dp(20), dp(12), dp(20), dp(12))
            add(selectedTitle)
            add(selectedDetail)
        })
        val recent = enabled.map { it to prefs.lastOpened(it.id) }.filter { it.second > 0 }
            .sortedByDescending { it.second }.take(8).map { it.first }
        if (favorites.isNotEmpty()) add(appShelf("Favorites", favorites, onSelected = ::selected))
        if (recent.isNotEmpty()) add(appShelf("Recently opened", recent, onSelected = ::selected))
        if (enabled.isEmpty()) {
            add(text("No apps enabled yet.", 20f, Ui.TEXT_MUTED))
            add(pillButton("Choose apps") { openSettings(SettingsSection.APPS) }, wrap())
        } else {
            add(appShelf("All apps", enabled, restoreSelection = true, onSelected = ::selected))
            if (favorites.isEmpty()) add(pillButton("Choose favorites") { openSettings(SettingsSection.FAVORITES) }, wrap())
        }
        add(insightsCard(), wrap())
        add(text("Inside a platform, the arrows move between videos and buttons, OK selects, and ≡ opens the menu.", 16f, Ui.TEXT_MUTED))
    }

    private fun appShelf(label: String, platforms: List<Platform>, restoreSelection: Boolean = false, onSelected: (Platform) -> Unit): View = vertical(8) {
        add(horizontal(8) {
            gravity = Gravity.CENTER_VERTICAL
            add(text(label, 24f, bold = true), 0, wrap(), 1f)
            add(text("${platforms.size} apps  •  ◀ ▶", 15f, Ui.TEXT_MUTED), wrap())
        })
        val cards = platforms.map { platform ->
            platformCard(platform, selectable = false, selected = false).apply {
                tag = "home-shelf-card"
                makeFocusable(onFocused = { onSelected(platform) }) { open(platform) }
                if (restoreSelection && returningToHome && platform.id == lastPlatformId) preferredFocus = this
            }
        }
        val width = dp(TvLayout.shelfCardWidth(resources.configuration.screenWidthDp))
        val strip = horizontal(16) {
            clipChildren = false
            clipToPadding = false
            setPadding(dp(8), dp(8), dp(8), dp(8))
            cards.forEach { add(it, width, dp(148)) }
        }
        val shelf = android.widget.HorizontalScrollView(this@MainActivity).apply {
            isFocusable = false
            descendantFocusability = android.view.ViewGroup.FOCUS_AFTER_DESCENDANTS
            isHorizontalScrollBarEnabled = false
            clipToPadding = false
            clipChildren = false
            addView(strip, android.widget.FrameLayout.LayoutParams(wrap(), wrap()))
        }
        cards.forEachIndexed { index, card ->
            card.nextFocusLeftId = cards.getOrNull(index - 1)?.id ?: card.id
            card.nextFocusRightId = cards.getOrNull(index + 1)?.id ?: card.id
        }
        add(shelf)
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
        add(text("Content blocking", 32f, bold = true))
        add(text("Manage available ad and unwanted-content filters. These switches share the same settings as Filters.", 18f, Ui.TEXT_MUTED))
        val keys = setOf("skip_ads", "block_ad_banners", "hide_upsells", "hide_open_app_prompt", "hide_shorts", "hide_reels", "hide_suggested", "hide_explore")
        store.platforms.filter { prefs.isEnabled(it.id) && Experience.of(it.id) is Experience.InApp }.forEach { platform ->
            val toggles = Experience.visibleToggles(platform.id, store.toggles(platform.id)).filter { it.key in keys }
            if (toggles.isNotEmpty()) add(vertical(12) {
                add(text(platform.name, 24f, Ui.tint(platform.id), bold = true))
                toggles.forEach { toggle ->
                    add(switchRow(toggle.title, toggle.detail, { prefs.toggles(platform.id)[toggle.key] ?: toggle.defaultOn }) { on ->
                        prefs.setToggle(platform.id, toggle.key, on)
                    }.preferred())
                }
            })
        }
        val external = store.platforms.filter { prefs.isEnabled(it.id) && Experience.of(it.id) is Experience.NativeApp }
        if (external.isNotEmpty()) {
            add(text("External apps — filtering unavailable", 22f, bold = true))
            add(text(external.joinToString(", ") { it.name }, 18f, Ui.TEXT_MUTED))
        }
        add(text("Filters are provider-dependent. External apps and provider-enforced video ads cannot be blocked by this screen.", 16f, Ui.TEXT_MUTED))
        add(pillButton("All filters") { show(Screen.FILTERS) }, wrap())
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
        add(text("By provider — reported filtered items", 24f, bold = true))
        store.platforms.filter { Experience.of(it.id) is Experience.InApp }.forEach { platform ->
            add(horizontal(12) {
                add(text(platform.name, 18f), 0, wrap(), 1f)
                add(text(prefs.providerHidden(platform.id).toString(), 18f, Ui.ACCENT), wrap())
            })
        }
        add(text("Counts are reported by embedded filters, not verified ad removals. Earlier totals may lack provider attribution. Older WebViews may not report; external apps are not measured.", 16f, Ui.TEXT_MUTED))
    }

    private fun showCompatibility() {
        val entries = store.platforms.map { it.name + " — " + Experience.compatibilityLabel(it.id) }
        AlertDialog.Builder(this).setTitle("Provider compatibility")
            .setItems(entries.toTypedArray(), null)
            .setPositiveButton("Close", null).show()
    }

    private fun openSettings(section: SettingsSection) {
        settingsSection = section
        settingsReturn = null
        show(Screen.SETTINGS)
    }

    private fun settingsEntry(title: String, detail: String, action: () -> Unit): View = horizontal(16) {
        gravity = Gravity.CENTER_VERTICAL
        minimumHeight = dp(76)
        background = focusBackground(18)
        setPadding(dp(24), dp(12), dp(24), dp(12))
        add(vertical(4) {
            add(text(title, 23f, bold = true))
            add(text(detail, 16f, Ui.TEXT_MUTED))
        }, 0, wrap(), 1f)
        add(text("›", 28f, Ui.ACCENT), wrap())
        makeFocusable(1.02f, onClick = action)
    }

    private fun settings(): View = vertical(16) {
        val section = settingsSection
        if (section == SettingsSection.ROOT) {
            add(text("Settings", 32f, bold = true))
            val enabled = store.platforms.count { prefs.isEnabled(it.id) }
            val favorites = store.platforms.count { prefs.isEnabled(it.id) && prefs.isFavorite(it.id) }
            val entries = listOf(
                Triple(SettingsSection.APPS, "Manage apps", "$enabled enabled · choose what appears on Home"),
                Triple(SettingsSection.FAVORITES, "Favorites", "$favorites favorites · organize your first shelf"),
                Triple(SettingsSection.ACCOUNTS, "Accounts and sessions", "Provider sign-in and website session management"),
                Triple(SettingsSection.HISTORY, "History and privacy", "Saved activity, statistics and local data"),
                Triple(SettingsSection.ABOUT, "About and compatibility", "Version, provider support and remote help")
            )
            entries.forEach { (target, title, detail) ->
                val row = settingsEntry(title, detail) { openSettings(target) }
                if (settingsReturn == target) preferredFocus = row else row.preferred()
                add(row)
            }
            settingsReturn = null
        } else {
            val title = when (section) {
                SettingsSection.APPS -> "Manage apps"
                SettingsSection.FAVORITES -> "Favorites"
                SettingsSection.ACCOUNTS -> "Accounts and sessions"
                SettingsSection.HISTORY -> "History and privacy"
                SettingsSection.ABOUT -> "About and compatibility"
                SettingsSection.ROOT -> "Settings"
            }
            add(text("Settings  /  $title", 28f, bold = true))
            add(pillButton("‹ All settings") { goBack() }, wrap())
            when (section) {
                SettingsSection.APPS -> store.platforms.forEach { platform ->
                    add(switchRow(platform.name, Experience.compatibilityLabel(platform.id), { prefs.isEnabled(platform.id) }) { prefs.setEnabled(platform.id, it) }.preferred())
                }
                SettingsSection.FAVORITES -> {
                    val enabled = store.platforms.filter { prefs.isEnabled(it.id) }
                    if (enabled.isEmpty()) add(settingsEntry("Choose apps first", "Enable apps before adding favorites") { openSettings(SettingsSection.APPS) }.preferred())
                    enabled.forEach { platform ->
                        add(switchRow(platform.name, "Show on Favorites shelf", { prefs.isFavorite(platform.id) }) { prefs.setFavorite(platform.id, it) }.preferred())
                    }
                }
                SettingsSection.ACCOUNTS -> {
                    add(text("Sign in using each provider's own controls. Embedded providers share a website session store. External apps manage their own accounts.", 18f, Ui.TEXT_MUTED))
                    store.platforms.filter { prefs.isEnabled(it.id) }.forEach { platform ->
                        add(settingsEntry(platform.name, "Open provider to manage account") { open(platform) }.preferred())
                    }
                    add(settingsEntry("Clear embedded sessions", "Sign out of embedded sites; preserve saved library") { confirmClearSessions() }.preferred())
                }
                SettingsSection.HISTORY -> {
                    add(settingsEntry("Clear playback history", "Remove recorded media positions") {
                        AlertDialog.Builder(this@MainActivity).setTitle("Clear playback history?")
                            .setPositiveButton("Clear") { _, _ -> prefs.clearPlaybackHistory() }
                            .setNegativeButton("Cancel", null).show()
                    }.preferred())
                    add(settingsEntry("Clear search history", "Remove local recent search queries") {
                        AlertDialog.Builder(this@MainActivity).setTitle("Clear search history?")
                            .setPositiveButton("Clear") { _, _ -> prefs.clearLauncherSearchHistory() }
                            .setNegativeButton("Cancel", null).show()
                    })
                    add(settingsEntry("Reset weekly statistics", "Clear reported filter counts") { confirmResetInsights() })
                    add(settingsEntry("Delete my data", "Reset all local preferences and embedded sessions") { confirmDeleteEverything() })
                }
                SettingsSection.ABOUT -> {
                    val version = try { packageManager.getPackageInfo(packageName, 0).versionName ?: "Unknown" } catch (_: Exception) { "Unknown" }
                    add(text("QuietFeed for Fire TV  •  $version", 22f, Ui.ACCENT, bold = true))
                    add(settingsEntry("Provider compatibility", "View embedded, external and experimental routes") { showCompatibility() }.preferred())
                    add(text("Use the direction buttons to navigate, OK to select, Menu for quick actions and Back to return.", 18f, Ui.TEXT_MUTED))
                    add(text("QuietFeed is independent and not affiliated with its providers.", 16f, Ui.TEXT_MUTED))
                }
                SettingsSection.ROOT -> Unit
            }
        }
    }

    // MARK: Pieces

    private fun platformCard(platform: Platform, selectable: Boolean, selected: Boolean, compact: Boolean = false): LinearLayout = vertical {
        background = focusBackground(24)
        val pad = if (compact) 12 else 16
        setPadding(dp(22), dp(pad), dp(22), dp(pad))
        val top = horizontal {
            add(platformArtwork(platform.id, iconCache), dp(if (compact) 52 else 64), dp(if (compact) 42 else 48))
            add(View(context), 0, 1, 1f)
            if (!selectable && prefs.isFavorite(platform.id)) add(text("★", 18f, Ui.ACCENT), wrap())
            if (selectable) {
                val check = text(checkLabel(selected), 18f, Ui.ACCENT, bold = true)
                add(check, wrap())
                this@vertical.tag = check
            }
        }
        add(top)
        add(View(context), match(), 0, 1f)
        add(text(platform.name, if (compact) 20f else 23f, bold = true).apply { maxLines = 2; ellipsize = android.text.TextUtils.TruncateAt.END })
        val badge = when (val route = Experience.of(platform.id)) {
            is Experience.NativeApp -> "External app"
            is Experience.InApp -> if (route.tvInterface || platform.id == "instagram") "Web player" else "Experimental"
        }
        contentDescription = platform.name + ", " + badge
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
        if (view.visibility != View.VISIBLE || !view.isEnabled) return null
        if (view.isFocusable) return view
        if (view is android.view.ViewGroup) {
            for (i in 0 until view.childCount) firstFocusable(view.getChildAt(i))?.let { return it }
        }
        return null
    }

    private fun open(platform: Platform, savedUrl: String? = null): Boolean {
        lastPlatformId = platform.id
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
