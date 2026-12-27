package app.quietfeed.firetv

import android.graphics.Color
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout

// Home, in the iPhone app's order: hero, channels, My apps, Continue or Explore, Watch Later, status.
// Nothing here is invented: Continue only shows videos that were really played in QuietFeed.

fun MainActivity.homePage(): LinearLayout = vertical(12) {
    val apps = enabledPlatforms().filter { channel.includes(it.id) }
    val ids = apps.map { it.id }.toSet()
    val resumable = library.resumable().filter { it.platformId in ids }
    val saved = library.saved.filter { it.platformId in ids }

    if (prefs.showsHome("highlights")) {
        addView(hero(resumable.firstOrNull(), apps.firstOrNull()), bleed(dp(HERO)))
    }
    add(channels())
    add(myApps(apps))
    if (resumable.isNotEmpty() && prefs.showsHome("continue")) {
        add(vertical(8) {
            add(sectionTitle("Continue", Symbol.PLAY, 20f))
            addView(videoRow(resumable.take(12), "continue"), bleed(wrap()))
        })
    } else if (apps.isNotEmpty()) {
        add(explore(apps.take(3)))
    }
    if (saved.isNotEmpty() && prefs.showsHome("watchLater")) {
        add(vertical(8) {
            add(sectionTitle("Watch Later", Symbol.BOOKMARK, 20f))
            addView(videoRow(saved.take(12), "saved"), bleed(wrap()))
        })
    }
    if (prefs.showsHome("status")) add(statusStrip())
}

/** Short enough that the first row of apps is whole on the first screen. */
private const val HERO = 196

/** Full screen width, past the page's side margins. */
private fun MainActivity.bleed(height: Int) = LinearLayout.LayoutParams(match(), height).apply {
    leftMargin = -dp(MainActivity.SIDE)
    rightMargin = -dp(MainActivity.SIDE)
}

private fun MainActivity.hero(item: Video?, first: Platform?): View = FrameLayout(this).apply {
    clipChildren = false
    addView(ImageView(context).apply {
        scaleType = ImageView.ScaleType.CENTER_CROP
        setImageResource(R.drawable.sapphire_hero_fade)
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
    }, FrameLayout.LayoutParams(dp(HERO * 2), dp(HERO), Gravity.END))
    addView(vertical(8) {
        val title = item?.title?.ifEmpty { null } ?: "Sapphire"
        add(text(title.uppercase(), if (title.length <= 14) 42f else if (title.length <= 30) 27f else 23f, heavy = true).lines(2).apply { letterSpacing = 0.02f })
        if (item != null) {
            val name = store.platform(item.platformId)?.name.orEmpty()
            add(note("$name  •  ${clock(item.remaining)} left", 17f).lines(1))
            add(TrackView(context, item.progress, Sapphire.CYAN, Sapphire.alpha(Sapphire.BLUE, 0.20f), knob = true), dp(330), dp(16))
        } else {
            add(note(first?.let { "${it.name}  •  ${highlights(it.id)}" } ?: "Choose the platforms you want here.", 17f).lines(1))
        }
        add(horizontal(12) {
            when {
                item != null -> {
                    add(button("Resume", Symbol.PLAY, ButtonKind.PRIMARY) { open(item) }.key("hero.play"), wrap())
                    val saved = library.isSaved(item.id)
                    add(button(if (saved) "Saved" else "Watch Later", if (saved) Symbol.BOOKMARK_FILL else Symbol.BOOKMARK) {
                        if (saved) library.unsave(item.id) else library.save(item)
                        refresh()
                    }.key("hero.save"), wrap())
                }
                first != null -> add(button("Open ${first.name}", Symbol.PLAY, ButtonKind.PRIMARY) { open(first) }.key("hero.play"), wrap())
                else -> add(button("Manage platforms", Symbol.GRID, ButtonKind.PRIMARY) { show(Screen.SETTINGS) }.key("hero.play"), wrap())
            }
        }, wrap())
    }, FrameLayout.LayoutParams(dp(400), wrap(), Gravity.START or Gravity.CENTER_VERTICAL).apply { leftMargin = dp(MainActivity.SIDE) })
}

private fun MainActivity.channels(): View = horizontal(4) {
    background = GlassDrawable(context, 999f, dock = true)
    pad(6, 5)
    Channel.entries.forEach { entry ->
        val selected = entry == channel
        add(chip(entry.title, entry.symbol, selected) {
            channel = entry
            refresh("channel.${entry.name}")
        }.key("channel.${entry.name}"), 0, wrap(), 1f)
    }
}

private fun MainActivity.myApps(apps: List<Platform>): View = vertical(6) {
    add(sectionTitle("My apps", sizeSp = 20f))
    if (apps.isEmpty()) {
        add(note("No platforms for ${channel.title} yet. Turn some on in Settings.", 15f))
    }
    addView(RowScroll(context).apply {
        setPadding(dp(MainActivity.SIDE - 8), dp(8), dp(MainActivity.SIDE), dp(4))
        addView(horizontal(4) {
            apps.forEach { add(appTile(it, "app"), wrap()) }
            add(vertical(8) {
                gravity = Gravity.CENTER_HORIZONTAL
                add(crystalSymbol(Symbol.GRID, 84).apply {
                    contentDescription = "All apps"
                    key("app.all")
                    makeFocusable(1.1f) { show(Screen.APPS) }
                    nextFocusRightId = id
                }, dp(84), dp(76))
                add(text("All apps", 13f, Sapphire.CYAN, bold = true).apply { gravity = Gravity.CENTER }, dp(100))
            }, wrap())
        })
    }, bleed(wrap()))
}

/** Without history: real shortcuts to the first platforms, on the iPhone app's illustrations. */
private fun MainActivity.explore(apps: List<Platform>): View = vertical(8) {
    add(sectionTitle("Explore", sizeSp = 20f))
    add(horizontal(26) {
        setPadding(dp(6), dp(10), dp(6), dp(12))
        val art = listOf(R.drawable.sapphire_rail, R.drawable.sapphire_orbit, R.drawable.sapphire_hero)
        apps.forEachIndexed { i, app ->
            add(artCard(20, { it.setImageResource(art[i]) }) {
                addView(BrandIconView(context, app.id, 30), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.TOP or Gravity.START).apply { topMargin = dp(12); leftMargin = dp(12) })
                addView(vertical(3) {
                    add(text(app.name, 19f, Color.WHITE, bold = true).lines(1))
                    add(text(highlights(app.id), 13f, 0xD9FFFFFF.toInt()).lines(1))
                }, FrameLayout.LayoutParams(match(), wrap(), Gravity.BOTTOM).apply { setMargins(dp(14), 0, dp(14), dp(12)) })
                contentDescription = "Open ${app.name}"
                key("explore.${app.id}")
                openBook(i)
                makeOpenBookFocusable(i) { open(app) }
            }, 0, dp(164), 1f)
        }
        repeat(3 - apps.size) { add(View(context), 0, 1, 1f) }
    })
}

/** SpatialCard: cards lean like an open book, and lie flat when they have focus. */
private fun View.openBook(index: Int) {
    if (Sapphire.reducedEffects) return
    val side = if (index % 2 == 0) 1f else -1f
    cameraDistance = 9000 * resources.displayMetrics.density
    rotationY = 6f * side
    rotation = -1.4f * side
}

private fun View.makeOpenBookFocusable(index: Int, onClick: () -> Unit) {
    makeFocusable(1.05f, onClick)
    setOnFocusChangeListener { v, focused ->
        v.lift(focused, 1.05f)
        if (Sapphire.reducedEffects) return@setOnFocusChangeListener
        val side = if (index % 2 == 0) 1f else -1f
        v.animate().rotationY(if (focused) 0f else 6f * side).rotation(if (focused) 0f else -1.4f * side).setDuration(160).start()
    }
}

/** A sideways row of real videos, shared by Home and Library. */
fun MainActivity.videoRow(videos: List<Video>, keyPrefix: String): View = RowScroll(this).apply {
    setPadding(dp(MainActivity.SIDE), dp(12), dp(MainActivity.SIDE), dp(14))
    addView(horizontal(22) {
        videos.forEachIndexed { i, video ->
            add(videoCard(video, i, showsProgress = keyPrefix == "continue").key("$keyPrefix.${video.id}").apply {
                // The ends of a row are ends: without this, Right jumps to a card in another row.
                if (i == videos.lastIndex) nextFocusRightId = id
            }, dp(236), dp(150))
        }
    })
}

fun MainActivity.videoCard(video: Video, index: Int, showsProgress: Boolean): View =
    artCard(20, { it.setImageResource(R.drawable.sapphire_orbit); Thumbnails.into(it, video.thumbnail) }) {
        addView(BrandIconView(context, video.platformId, 24), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.TOP or Gravity.START).apply { topMargin = dp(11); leftMargin = dp(11) })
        if (video.duration > 0) {
            addView(text(clock(if (showsProgress) video.remaining else video.duration), 12f, Color.WHITE, bold = true).apply {
                pad(8, 4)
                background = android.graphics.drawable.GradientDrawable().apply { setColor(0xA8000000.toInt()); cornerRadius = dp(20).toFloat() }
            }, FrameLayout.LayoutParams(wrap(), wrap(), Gravity.TOP or Gravity.END).apply { topMargin = dp(11); rightMargin = dp(11) })
        }
        addView(vertical(7) {
            add(text(video.title.ifEmpty { "YouTube video" }, 15f, Color.WHITE, bold = true).lines(2))
            if (showsProgress) add(TrackView(context, video.progress, Color.WHITE, 0x59FFFFFF), match(), dp(4))
        }, FrameLayout.LayoutParams(match(), wrap(), Gravity.BOTTOM).apply { setMargins(dp(13), 0, dp(13), dp(13)) })
        contentDescription = video.title
        openBook(index)
        makeOpenBookFocusable(index) { open(video, fromStart = !showsProgress) }
        setOnLongClickListener { videoOptions(video, showsProgress); true }
    }

private fun MainActivity.videoOptions(video: Video, inHistory: Boolean) {
    val saved = library.isSaved(video.id)
    choose(video.title.ifEmpty { "YouTube video" }, BrandIconView(this, video.platformId, 36), listOfNotNull(
        if (inHistory) Choice("Resume at ${clock(video.position)}", Symbol.PLAY) { open(video) } else null,
        Choice(if (inHistory) "Play from the beginning" else "Play", if (inHistory) Symbol.RELOAD else Symbol.PLAY) { open(video, fromStart = true) },
        if (inHistory && !saved) Choice("Save to Watch Later", Symbol.BOOKMARK) { library.save(video); refresh() } else null,
        if (inHistory) Choice("Remove from Continue", Symbol.TRASH, danger = true) { library.removeHistory(video.id); refresh() }
        else Choice("Remove from Watch Later", Symbol.TRASH, danger = true) { library.unsave(video.id); refresh() },
    ))
}

private fun MainActivity.statusStrip(): View = horizontal(10) {
    background = GlassDrawable(context, 999f, dock = true)
    pad(6, 5)
    fun item(symbol: Symbol, color: Int, label: String, name: String, screen: Screen) = add(horizontal(10) {
        gravity = Gravity.CENTER
        minimumHeight = dp(44)
        background = LensDrawable(context, false)
        pad(18, 6)
        add(symbol(symbol, color, 21), wrap())
        add(text(label, 16f, bold = true).lines(1), wrap())
        contentDescription = label
        key(name)
        makeFocusable(1.03f) { show(screen) }
    }, 0, wrap(), 1f)

    val filters = activeFilterCount()
    item(Symbol.SHIELD, if (filters > 0) Sapphire.CYAN else Sapphire.TEXT_SECONDARY, if (filters > 0) "Protected" else "Filters off", "status.filters", Screen.FILTERS)
    val hidden = prefs.totalHidden()
    item(Symbol.CHART, Sapphire.CYAN, "$hidden ${if (hidden == 1) "item" else "items"} filtered this week", "status.stats", Screen.STATS)
    item(Symbol.MOON, Sapphire.PURPLE, when { focus.isActive -> "Focus on"; focus.isPaused -> "Focus paused"; else -> "Focus" }, "status.focus", Screen.BLOCKING)
}

/** All apps: every enabled platform under its category. */
fun MainActivity.appsPage(): LinearLayout = vertical(20) {
    add(pageTitle("All apps", "Press ≡ or hold OK on an app to star or remove it."))
    val apps = enabledPlatforms()
    if (apps.isEmpty()) add(emptyState(Symbol.GRID, "Nothing here yet", "Turn platforms on in Settings to see them here."))
    Category.group(apps).forEach { (category, list) ->
        add(sectionCard(category.title, category.symbol) {
            list.chunked(7).forEach { line ->
                add(horizontal(8) { line.forEach { add(appTile(it, "all"), wrap()) } })
            }
        })
    }
    add(button("Manage platforms", Symbol.GEAR) { show(Screen.SETTINGS) }, wrap())
}

/** 3:05 or 1:02:09. */
fun clock(seconds: Double): String {
    val s = seconds.toLong().coerceAtLeast(0)
    return if (s >= 3600) String.format(java.util.Locale.US, "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60)
    else String.format(java.util.Locale.US, "%d:%02d", s / 60, s % 60)
}
