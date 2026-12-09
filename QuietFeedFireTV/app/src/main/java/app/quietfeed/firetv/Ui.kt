package app.quietfeed.firetv

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.StateListDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.TextView

/** A small view kit for a 10-foot screen: big type, and an obvious focus ring on everything. */
object Ui {
    val BG = Color.parseColor("#05080F")
    val SURFACE = Color.parseColor("#101C2B")
    val SURFACE_RAISED = Color.parseColor("#263B50")
    val BORDER = Color.parseColor("#354354")
    val TEXT = Color.parseColor("#F5F7FA")
    val TEXT_MUTED = Color.parseColor("#A7B2C0")
    val ACCENT = Color.parseColor("#68EAF5")
    val ON_ACCENT = Color.parseColor("#06201F")
    val DANGER = Color.parseColor("#FF7070")

    /** The tint each platform's card uses, matching the Apple TV launcher. */
    fun tint(platformId: String): Int = when (platformId) {
        "youtube" -> Color.parseColor("#FF4E45")
        "youtube_music" -> Color.parseColor("#FF5C9A")
        "instagram" -> Color.parseColor("#C77DFF")
        "netflix" -> Color.parseColor("#E50914")
        "amazon_prime" -> Color.parseColor("#1FB6FF")
        "spotify" -> Color.parseColor("#1ED760")
        "hbo_max" -> Color.parseColor("#B9A8FF")
        "disney_plus" -> Color.parseColor("#92B8FF")
        "hulu" -> Color.parseColor("#1CE783")
        "paramount_plus" -> Color.parseColor("#82AFFF")
        "peacock" -> Color.parseColor("#F4C65C")
        "aha" -> Color.parseColor("#FF925E")
        "etv_win" -> Color.parseColor("#8AC6FF")
        "sun_nxt" -> Color.parseColor("#FF9B65")
        "apple_tv" -> TEXT
        "tubi" -> Color.parseColor("#C9A4FF")
        "pluto_tv" -> Color.parseColor("#FFE06B")
        "zee5" -> Color.parseColor("#C7A7FF")
        "pandora" -> Color.parseColor("#79ACFF")
        "amazon_music" -> Color.parseColor("#78D8F5")
        "twitch" -> Color.parseColor("#BB99FF")
        "crunchyroll" -> Color.parseColor("#FF9C51")
        else -> ACCENT
    }

    fun glyph(platformId: String): String = when (platformId) {
        "youtube" -> "▶"
        "youtube_music" -> "♪"
        "instagram" -> "◎"
        "netflix" -> "N"
        "amazon_prime" -> "▷"
        "spotify" -> "≋"
        "hbo_max" -> "MAX"
        "disney_plus" -> "D+"
        "hulu" -> "h"
        "paramount_plus" -> "P+"
        "peacock" -> "P"
        "aha" -> "aha"
        "etv_win" -> "ETV"
        "sun_nxt" -> "SUN"
        "apple_tv" -> "TV+"
        "tubi" -> "tubi"
        "pluto_tv" -> "Pluto"
        "zee5" -> "Z5"
        "pandora" -> "P"
        "amazon_music" -> "♪"
        "twitch" -> "T"
        "crunchyroll" -> "C"
        else -> "●"
    }
}

/** Local artwork, not downloaded logos. Use installed application icons where available. */
fun Context.platformArtwork(platformId: String, cache: MutableMap<String, Drawable.ConstantState?>? = null): View {
    val native = Experience.of(platformId) as? Experience.NativeApp
    val installed = native?.let {
        val pkg = it.packageName
        if (cache != null && cache.containsKey(pkg)) {
            cache[pkg]?.newDrawable(resources)?.mutate()
        } else {
            val icon = try { packageManager.getApplicationIcon(pkg) }
            catch (_: android.content.pm.PackageManager.NameNotFoundException) { null }
            catch (_: SecurityException) { null }
            // Never share a Drawable instance across ImageViews. Cache only reusable constant state.
            if (icon == null || icon.constantState != null) cache?.put(pkg, icon?.constantState)
            icon
        }
    }
    return if (installed != null) {
        android.widget.ImageView(this).apply {
            setImageDrawable(installed)
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
    } else {
        text(Ui.glyph(platformId), 30f, Ui.tint(platformId), bold = true).apply {
            gravity = Gravity.CENTER
            setSingleLine(true)
            background = rounded(Ui.SURFACE_RAISED, 14)
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
    }
}

fun Context.dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

fun Context.text(value: CharSequence, sizeSp: Float, color: Int = Ui.TEXT, bold: Boolean = false): TextView =
    TextView(this).apply {
        text = value
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        if (bold) typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }

fun Context.rounded(fill: Int, radiusDp: Int, strokeColor: Int = Color.TRANSPARENT, strokeDp: Int = 0): GradientDrawable =
    GradientDrawable().apply {
        setColor(fill)
        cornerRadius = dp(radiusDp).toFloat()
        if (strokeDp > 0) setStroke(dp(strokeDp), strokeColor)
    }

/** Raised with an accent ring when focused, flat with a hairline otherwise. */
fun Context.focusBackground(radiusDp: Int, fill: Int = Ui.SURFACE, focusFill: Int = Ui.SURFACE_RAISED): Drawable =
    StateListDrawable().apply {
        fun glass(top: Int, bottom: Int, stroke: Int, width: Int) = GradientDrawable(GradientDrawable.Orientation.TL_BR, intArrayOf(top, bottom)).apply {
            cornerRadius = dp(radiusDp).toFloat()
            setStroke(dp(width), stroke)
        }
        addState(intArrayOf(android.R.attr.state_focused), glass(focusFill, Ui.SURFACE, Ui.ACCENT, 3))
        addState(intArrayOf(), glass(fill, Ui.BG, Ui.BORDER, 1))
    }

/** Makes a view selectable with the remote, growing slightly when it has focus. */
fun View.makeFocusable(scale: Float = 1.04f, onFocused: (() -> Unit)? = null, onClick: () -> Unit) {
    isFocusable = true
    isClickable = true
    if (id == View.NO_ID) id = View.generateViewId()
    setOnClickListener { onClick() }
    setOnFocusChangeListener { v, hasFocus ->
        val target = if (hasFocus) scale else 1f
        v.animate().cancel()
        v.animate().scaleX(target).scaleY(target).setDuration(100).start()
        v.elevation = if (hasFocus) v.context.dp(8).toFloat() else 0f
        if (hasFocus) onFocused?.invoke()
    }
}

fun Context.pillButton(label: String, primary: Boolean = false, onClick: () -> Unit): TextView =
    text(label, 18f, if (primary) Ui.ON_ACCENT else Ui.TEXT, bold = true).apply {
        gravity = Gravity.CENTER
        minimumHeight = dp(48)
        setPadding(dp(16), dp(12), dp(16), dp(12))
        background = if (primary) {
            StateListDrawable().apply {
                addState(intArrayOf(android.R.attr.state_focused), rounded(Ui.ACCENT, 999, Ui.TEXT, 3))
                addState(intArrayOf(), rounded(Ui.ACCENT, 999))
            }
        } else {
            focusBackground(999)
        }
        makeFocusable(1.06f, onClick = onClick)
    }

fun Context.vertical(spacingDp: Int = 0, block: LinearLayout.() -> Unit = {}): LinearLayout =
    LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        if (spacingDp > 0) {
            showDividers = LinearLayout.SHOW_DIVIDER_MIDDLE
            dividerDrawable = GradientDrawable().apply { setSize(1, dp(spacingDp)) }
        }
        block()
    }

fun Context.horizontal(spacingDp: Int = 0, block: LinearLayout.() -> Unit = {}): LinearLayout =
    LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        if (spacingDp > 0) {
            showDividers = LinearLayout.SHOW_DIVIDER_MIDDLE
            dividerDrawable = GradientDrawable().apply { setSize(dp(spacingDp), 1) }
        }
        block()
    }

fun wrap() = ViewGroup.LayoutParams.WRAP_CONTENT
fun match() = ViewGroup.LayoutParams.MATCH_PARENT

fun LinearLayout.add(view: View, width: Int = match(), height: Int = wrap(), weight: Float = 0f): View {
    addView(view, LinearLayout.LayoutParams(width, height, weight))
    return view
}

/** A row with a title, a detail line and an On/Off pill. Selecting it flips the switch. */
fun Context.switchRow(title: String, detail: String?, isOn: () -> Boolean, onChange: (Boolean) -> Unit): View {
    val state = text("", 16f, bold = true).apply {
        gravity = Gravity.CENTER
        setPadding(dp(18), dp(6), dp(18), dp(6))
    }
    fun render() {
        val on = isOn()
        state.text = if (on) "On" else "Off"
        state.setTextColor(if (on) Ui.ON_ACCENT else Ui.TEXT_MUTED)
        state.background = rounded(if (on) Ui.ACCENT else Ui.SURFACE_RAISED, 999, Ui.BORDER, if (on) 0 else 1)
    }
    val row = horizontal(16) {
        gravity = Gravity.CENTER_VERTICAL
        background = focusBackground(16)
        minimumHeight = dp(64)
        setPadding(dp(24), dp(16), dp(24), dp(16))
        add(vertical {
            add(text(title, 20f, bold = true))
            detail?.let { add(text(it, 15f, Ui.TEXT_MUTED)) }
        }, 0, wrap(), 1f)
        add(state, wrap())
    }
    row.makeFocusable(1.02f) { onChange(!isOn()); render() }
    render()
    return row
}
