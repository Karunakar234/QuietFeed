package app.quietfeed.firetv

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// Stats: private activity, measured only while a platform is open in QuietFeed.

fun MainActivity.statsPage(): LinearLayout = vertical(18) {
    add(pageTitle("Stats", "Private activity measured only while platforms are open in QuietFeed."))
    add(horizontal(4) {
        background = GlassDrawable(context, 999f, dock = true)
        pad(6, 5)
        UsageStore.Range.entries.forEach { entry ->
            add(chip(entry.title, selected = entry == range) {
                range = entry
                refresh("range.${entry.name}")
            }.key("range.${entry.name}"), 0, wrap(), 1f)
        }
    })

    val records = usage.records(range)
    val total = records.sumOf { it.duration }
    add(horizontal(14) {
        fun card(symbol: Symbol, title: String, value: String) = add(vertical(10) {
            background = GlassDrawable(context, 22f)
            pad(18, 16)
            add(horizontal(7) {
                gravity = Gravity.CENTER_VERTICAL
                add(symbol(symbol, Sapphire.CYAN, 17), wrap())
                add(note(title, 13.5f).lines(1), 0, wrap(), 1f)
            })
            add(text(value, 25f, heavy = true).lines(1))
        }, 0, wrap(), 1f)
        card(Symbol.HOURGLASS, "Usage", UsageStore.format(total))
        card(Symbol.STACK, "Sessions", "${records.size}")
        card(Symbol.BOOKMARK_FILL, "Saved", "${library.saved.size}")
        card(Symbol.SLIDERS, "Filtered this week", "${prefs.totalHidden()}")
    })

    add(sectionCard("Daily usage", Symbol.CHART) {
        if (total == 0L) add(note("No usage recorded for this range.")) else add(BarsView(context, usage.daily(range)), match(), dp(178))
    })

    val rows = records.groupBy { it.platformId }.mapNotNull { (id, list) ->
        store.platform(id)?.let { Triple(it, list.sumOf { r -> r.duration }, list.size) }
    }.sortedByDescending { it.second }

    add(sectionCard("Platform breakdown", Symbol.GRID, spacingDp = 14) {
        if (rows.isEmpty()) add(note("Open a platform to begin recording local usage. Apps that open outside QuietFeed aren't measured."))
        rows.forEach { (platform, time, sessions) ->
            val share = if (total > 0) time.toDouble() / total else 0.0
            add(horizontal(14) {
                gravity = Gravity.CENTER_VERTICAL
                add(BrandIconView(context, platform.id, 34), wrap())
                add(vertical(7) {
                    add(horizontal {
                        add(text(platform.name, 16f, bold = true).lines(1), 0, wrap(), 1f)
                        add(note(UsageStore.format(time)), wrap())
                    })
                    add(TrackView(context, share, Sapphire.accent(platform.id), Sapphire.HAIRLINE), match(), dp(6))
                    add(note("$sessions ${if (sessions == 1) "session" else "sessions"} · ${Math.round(share * 100)}%", 13f))
                }, 0, wrap(), 1f)
            })
        }
    })

    rows.firstOrNull()?.let { (platform, _, sessions) ->
        add(sectionCard("Local insight", Symbol.SPARKLE) {
            add(text("${platform.name} is your most-used platform for this range, across $sessions ${if (sessions == 1) "session" else "sessions"}.", 16f).apply { setLineSpacing(dp(3).toFloat(), 1f) })
        })
    }
    // The page's last cards have nothing to select, so this gives the remote a reason to scroll to them.
    add(button("Clear watch and usage history", Symbol.TRASH) { confirmClearHistory() }.key("stats.clear"), wrap())
}

/** Minutes per day: violet down to sapphire, with quiet grid lines. */
class BarsView(context: Context, private val days: List<Pair<Long, Long>>) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    private var fill: Shader? = null
    private val d = resources.displayMetrics.density
    private val label = SimpleDateFormat(if (days.size <= 7) "EEE" else "MMM d", Locale.getDefault())

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        fill = LinearGradient(0f, 0f, 0f, h.toFloat(), Sapphire.PURPLE, Sapphire.CYAN, Shader.TileMode.CLAMP)
    }

    override fun onDraw(canvas: Canvas) {
        val minutes = days.map { it.second / 60_000.0 }
        val step = niceStep(minutes.maxOrNull() ?: 0.0)
        val top = step * 3
        val left = 46 * d
        val bottom = height - 24 * d
        paint.textSize = 12 * d
        for (i in 0..3) {
            val y = bottom - (bottom - 8 * d) * i / 3
            paint.shader = null
            paint.color = Sapphire.HAIRLINE
            canvas.drawRect(left, y, width.toFloat(), y + d, paint)
            paint.color = Sapphire.TEXT_SECONDARY
            paint.textAlign = Paint.Align.RIGHT
            canvas.drawText("${step * i}m", left - 8 * d, y + 4 * d, paint)
        }
        val slot = (width - left) / days.size
        val bar = minOf(slot * 0.62f, 54 * d)
        val every = maxOf(1, Math.ceil(days.size / 8.0).toInt())
        days.forEachIndexed { i, (date, _) ->
            val x = left + slot * (i + 0.5f)
            val h = ((bottom - 8 * d) * (minutes[i] / top)).toFloat()
            if (h > 0) {
                val r = minOf(5 * d, bar / 2)
                rect.set(x - bar / 2, bottom - maxOf(h, 3 * d), x + bar / 2, bottom)
                paint.color = Color.BLACK
                paint.shader = fill
                canvas.drawRoundRect(rect, r, r, paint)
                paint.shader = null
            }
            // Count labels back from today, so today always has one.
            if ((days.lastIndex - i) % every == 0) {
                paint.color = Sapphire.TEXT_SECONDARY
                paint.textAlign = Paint.Align.CENTER
                canvas.drawText(label.format(Date(date)), x, height - 5 * d, paint)
            }
        }
    }

    private fun niceStep(max: Double): Int {
        for (step in listOf(5, 10, 20, 30, 40, 60, 90, 120, 180, 240, 360)) if (step * 3 >= max) return step
        return 480
    }
}
