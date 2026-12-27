package app.quietfeed.firetv

import android.view.Gravity
import android.view.View
import android.widget.LinearLayout

// Filters: overview, presets, then one card per platform that QuietFeed can filter on Fire TV.

/** Enabled platforms with switches that do something here, and those switches. */
fun MainActivity.filterable(): List<Pair<Platform, List<RuleToggle>>> = enabledPlatforms()
    .filter { Experience.of(it.id) is Experience.InApp }
    .map { it to Experience.visibleToggles(it.id, store.toggles(it.id)) }
    .filter { it.second.isNotEmpty() }

fun MainActivity.isOn(platform: Platform, toggle: RuleToggle): Boolean = prefs.toggles(platform.id)[toggle.key] ?: toggle.defaultOn

fun MainActivity.activeFilterCount(): Int = filterable().sumOf { (platform, toggles) -> toggles.count { isOn(platform, it) } }

fun MainActivity.filtersPage(): LinearLayout = vertical(18) {
    val platforms = filterable()
    val active = activeFilterCount()
    add(pageTitle("Filters", "Choose what QuietFeed hides on each platform. You can also change these from a platform's menu (≡)."))

    add(sectionCard {
        add(horizontal(18) {
            gravity = Gravity.CENTER_VERTICAL
            add(crystalSymbol(Symbol.SHIELD, 52), dp(52), dp(52))
            add(text(if (active > 0) "Filtering Active" else "Filtering Off", 21f, if (active > 0) Sapphire.CYAN else Sapphire.TEXT_SECONDARY, bold = true), 0, wrap(), 1f)
            add(metric("$active", "Enabled"), wrap())
            add(View(context), dp(12), 1)
            add(metric("${platforms.size}", "Platforms"), wrap())
        })
    })

    if (platforms.isEmpty()) {
        add(emptyState(Symbol.SLIDERS, "No Platforms Enabled", "Turn on a platform in Settings to configure its filters."))
        add(button("Open Settings", Symbol.GEAR) { show(Screen.SETTINGS) }, wrap())
        return@vertical
    }

    add(sectionCard("Filter presets", Symbol.WAND) {
        add(note("A preset changes the switches of every platform below. Saved items and sign-ins are untouched."))
        Preset.entries.forEach { preset ->
            add(row(preset.title, preset.detail, trailing = symbol(Symbol.CHEVRON, Sapphire.TEXT_SECONDARY, 18)) {
                confirm("Apply ${preset.title}?", "${preset.detail} Only enabled platforms change.", "Apply ${preset.title}") {
                    platforms.forEach { (platform, toggles) -> prefs.setToggles(platform.id, prefs.toggles(platform.id) + preset.values(toggles)) }
                    refresh("preset.${preset.name}")
                }
            }.key("preset.${preset.name}"))
        }
    })

    platforms.forEach { (platform, toggles) -> add(platformFilters(platform, toggles)) }

    add(button("Restore all defaults", Symbol.RELOAD) {
        platforms.forEach { prefs.restoreDefaults(it.first.id) }
        refresh("filters.restore")
    }.key("filters.restore"), wrap())
}

private fun MainActivity.platformFilters(platform: Platform, toggles: List<RuleToggle>): View =
    sectionCard(tint = Sapphire.accent(platform.id)) {
        val open = platform.id in openFilters
        val on = toggles.count { isOn(platform, it) }
        val status = horizontal(12) {
            gravity = Gravity.CENTER_VERTICAL
            add(valueLabel(if (on > 0) "Active" else "Disabled", if (on > 0) Sapphire.CYAN else Sapphire.TEXT_SECONDARY), wrap())
            add(symbol(Symbol.CHEVRON, Sapphire.TEXT_SECONDARY, 18).apply { rotation = if (open) 90f else 0f }, wrap())
        }
        add(row(platform.name, "$on of ${toggles.size} enabled", BrandIconView(context, platform.id, 36), status) {
            if (!openFilters.remove(platform.id)) openFilters.add(platform.id)
            refresh("filter.${platform.id}")
        }.key("filter.${platform.id}"))
        if (open) {
            toggles.forEach { toggle ->
                add(switchRow(toggle.title, toggle.detail, isOn = { isOn(platform, toggle) }) {
                    prefs.setToggle(platform.id, toggle.key, it)
                    refresh()
                }.key("filter.${platform.id}.${toggle.key}"))
            }
            add(button("Restore ${platform.name} defaults", Symbol.RELOAD) {
                prefs.restoreDefaults(platform.id)
                refresh("filter.${platform.id}")
            }.key("filter.${platform.id}.restore"), wrap())
        }
    }

fun MainActivity.metric(value: String, label: String): View = vertical(3) {
    add(text(value, 26f, heavy = true), wrap())
    add(note(label, 13f), wrap())
}
