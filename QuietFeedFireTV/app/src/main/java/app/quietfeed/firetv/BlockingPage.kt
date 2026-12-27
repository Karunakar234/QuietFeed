package app.quietfeed.firetv

import android.view.Gravity
import android.widget.LinearLayout

// Blocking: a timed Focus session that pauses opening platforms from QuietFeed.

fun MainActivity.blockingPage(): LinearLayout = vertical(18) {
    add(pageTitle("Blocking", "Local Focus controls for platforms opened inside QuietFeed."))
    val state = when { focus.isActive -> "Active"; focus.isPaused -> "Paused"; else -> "Ready" }
    val running = focus.isActive || focus.isPaused

    val shield = ShieldView(context)
    val time = text("", 34f, Sapphire.CYAN, heavy = true)
    fun render() {
        shield.active = focus.isActive
        shield.progress = if (running && focus.lengthMs > 0) focus.remainingMs.toFloat() / focus.lengthMs else 0.35f
        // Rounded up, so a new 25-minute session starts at 25:00 and never shows 0:00 while active.
        time.update(clock(Math.ceil(focus.remainingMs / 1000.0)))
    }
    render()

    add(sectionCard {
        add(horizontal(24) {
            gravity = Gravity.CENTER_VERTICAL
            add(shield, dp(124), dp(124))
            add(vertical(7) {
                add(text("Protection $state", 25f, heavy = true))
                add(note(if (focus.isActive) "Platform opening is paused for this Focus session." else "Ready to pause platform opening during a timed Focus session.", 16f))
                add(valueLabel("Inside QuietFeed only"))
            }, 0, wrap(), 1f)
            if (running) add(time, wrap())
        })
    })

    add(sectionCard("Session controls", Symbol.TIMER) {
        if (running) {
            add(horizontal(12) {
                if (focus.isActive) add(button("Pause session", Symbol.PAUSE) { focus.pause(); refresh("focus.main") }.key("focus.main"), wrap())
                else add(button("Resume session", Symbol.PLAY, ButtonKind.PRIMARY) { focus.resume(); refresh("focus.main") }.key("focus.main"), wrap())
                add(button("End focus session", kind = ButtonKind.DANGER) { focus.stop(); refresh("focus.main") }, wrap())
            })
        } else {
            add(horizontal(12) {
                listOf(15, 25, 50).forEachIndexed { i, minutes ->
                    val button = button("$minutes min", Symbol.TIMER) { focus.start(minutes); refresh("focus.main") }
                    add(if (i == 0) button.key("focus.main") else button, wrap())
                }
            })
        }
        add(switchRow("Block QuietFeed platforms", "Stops platform launchers while a Focus session is active.", isOn = { focus.blocksPlatforms }) { focus.blocksPlatforms = it })
    })

    add(sectionCard("Protection scope", Symbol.INFO) {
        fun line(symbol: Symbol, color: Int, value: String) = add(horizontal(10) {
            gravity = Gravity.CENTER_VERTICAL
            add(symbol(symbol, color, 19), wrap())
            add(text(value, 16f, if (symbol == Symbol.CHECK) Sapphire.TEXT else Sapphire.TEXT_SECONDARY), 0, wrap(), 1f)
        })
        line(Symbol.CHECK, Sapphire.CYAN, "Timed platform blocking")
        line(Symbol.MINUS, Sapphire.TEXT_SECONDARY, "Apps opened from the Fire TV home screen are not blocked")
        add(note("QuietFeed does not record page titles, URLs, or sensitive content in a blocking activity log."))
    })

    if (focus.isActive) everySecond { if (focus.isActive) render() else refresh("focus.main") }
}
