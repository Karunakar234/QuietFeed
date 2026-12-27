package app.quietfeed.firetv

import android.widget.LinearLayout

// Settings: the iPhone app's sections that apply to a TV.

fun MainActivity.settingsPage(): LinearLayout = vertical(18) {
    add(pageTitle("Settings", "Appearance, platforms, Home and your data."))

    add(sectionCard("Appearance", Symbol.DROP) {
        val glass = valueLabel(prefs.glass.title)
        add(row("Glass", "How solid cards look over the pearl background.", trailing = glass) {
            val levels = Sapphire.Glass.entries
            prefs.glass = levels[(prefs.glass.ordinal + 1) % levels.size]
            refresh("settings.glass")
        }.key("settings.glass"))
        add(switchRow("Reduce Visual Effects", "Uses solid surfaces without glows, tilt or animation. Try this on an older Fire TV Stick.", isOn = { prefs.reducedEffects }) {
            prefs.reducedEffects = it
            refresh("settings.effects")
        }.key("settings.effects"))
    })

    Category.group(store.platforms).forEach { (category, platforms) ->
        add(sectionCard("${category.title} platforms", category.symbol) {
            platforms.forEach { platform ->
                val how = when (Experience.of(platform.id)) {
                    is Experience.InApp -> "${highlights(platform.id)} · Filtered in QuietFeed"
                    is Experience.NativeApp -> "${highlights(platform.id)} · Opens the ${platform.name} app"
                }
                add(switchRow(platform.name, how, BrandIconView(context, platform.id, 36), { prefs.isEnabled(platform.id) }) { prefs.setEnabled(platform.id, it) })
            }
        })
    }

    add(sectionCard("Home Screen", Symbol.HOME) {
        fun section(id: String, title: String, detail: String) =
            add(switchRow(title, detail, isOn = { prefs.showsHome(id) }) { prefs.setShowsHome(id, it) })
        section("highlights", "Highlights", "The Sapphire artwork and what to play next.")
        section("continue", "Continue", "Videos you started. When off, Home shows Explore.")
        section("watchLater", "Watch Later", "Videos you saved.")
        section("status", "Status", "Protection, filtered items and Focus.")
    })

    add(sectionCard("Your data", Symbol.TRASH) {
        add(row("Delete weekly insight data", "Resets the count of items filtered this week back to zero.") { confirmResetInsights() })
        add(row("Clear watch and usage history", "Empties Continue Watching and Stats. Watch Later is kept.") { confirmClearHistory() })
        add(row("Delete my data", "Signs you out of every platform in QuietFeed and resets everything, as on first launch.") { confirmDeleteEverything() })
    })

    add(sectionCard("About", Symbol.INFO) {
        val version = packageManager.getPackageInfo(packageName, 0).versionName
        add(row("QuietFeed for Fire TV", "Version $version · Sapphire Glass. Independent, and not affiliated with the supported services.") {})
    })
}
