package app.quietfeed.firetv

import android.app.Activity
import android.app.Dialog
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

// A small view kit for a 10-foot screen: Sapphire glass, big type, and one focus ring on everything.

fun Context.dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

fun wrap() = ViewGroup.LayoutParams.WRAP_CONTENT
fun match() = ViewGroup.LayoutParams.MATCH_PARENT

fun Context.text(value: CharSequence, sizeSp: Float, color: Int = Sapphire.TEXT, bold: Boolean = false, heavy: Boolean = false): TextView =
    TextView(this).apply {
        text = value
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        includeFontPadding = false
        if (heavy) typeface = Typeface.create("sans-serif-black", Typeface.NORMAL)
        else if (bold) typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }

fun TextView.lines(max: Int): TextView = apply { maxLines = max; ellipsize = TextUtils.TruncateAt.END }

fun Context.symbol(symbol: Symbol, color: Int = Sapphire.CYAN, sizeDp: Int = 22) = SymbolView(this, symbol, color, sizeDp)

/** Names a control so a rebuilt screen can put focus back on it. */
fun <V : View> V.key(name: String): V = apply { tag = name }

/** Makes a view selectable with the remote: it lifts and grows a little when it has focus. */
fun <V : View> V.makeFocusable(scale: Float = 1.05f, onClick: () -> Unit): V {
    isFocusable = true
    isClickable = true
    if (id == View.NO_ID) id = View.generateViewId()
    setOnClickListener { onClick() }
    setOnFocusChangeListener { v, hasFocus -> v.lift(hasFocus, scale) }
    return this
}

fun View.lift(focused: Boolean, scale: Float) {
    val target = if (focused) scale else 1f
    animate().cancel()
    if (Sapphire.reducedEffects) {
        scaleX = target
        scaleY = target
    } else {
        animate().scaleX(target).scaleY(target).setDuration(120).start()
        elevation = if (focused) context.dp(8).toFloat() else 0f
    }
}

fun Context.vertical(spacingDp: Int = 0, block: LinearLayout.() -> Unit = {}): LinearLayout = stack(LinearLayout.VERTICAL, spacingDp, block)
fun Context.horizontal(spacingDp: Int = 0, block: LinearLayout.() -> Unit = {}): LinearLayout = stack(LinearLayout.HORIZONTAL, spacingDp, block)

private fun Context.stack(direction: Int, spacingDp: Int, block: LinearLayout.() -> Unit) = LinearLayout(this).apply {
    orientation = direction
    clipChildren = false
    clipToPadding = false
    isBaselineAligned = false
    if (spacingDp > 0) {
        showDividers = LinearLayout.SHOW_DIVIDER_MIDDLE
        dividerDrawable = GradientDrawable().apply { setSize(dp(spacingDp), dp(spacingDp)) }
    }
    block()
}

fun LinearLayout.add(view: View, width: Int = match(), height: Int = wrap(), weight: Float = 0f): View {
    addView(view, LinearLayout.LayoutParams(width, height, weight))
    return view
}

fun View.pad(horizontalDp: Int, verticalDp: Int) = setPadding(context.dp(horizontalDp), context.dp(verticalDp), context.dp(horizontalDp), context.dp(verticalDp))

// MARK: Buttons

enum class ButtonKind { PRIMARY, SECONDARY, DANGER }

fun Context.button(label: String, symbol: Symbol? = null, kind: ButtonKind = ButtonKind.SECONDARY, onClick: () -> Unit): LinearLayout =
    horizontal(10) {
        val color = if (kind == ButtonKind.SECONDARY) Sapphire.TEXT else Color.WHITE
        gravity = Gravity.CENTER
        minimumHeight = dp(46)
        pad(22, 10)
        background = when (kind) {
            ButtonKind.PRIMARY -> SapphireFillDrawable(context, 999f)
            ButtonKind.DANGER -> SapphireFillDrawable(context, 999f, Sapphire.DESTRUCTIVE)
            ButtonKind.SECONDARY -> GlassDrawable(context, 999f)
        }
        symbol?.let { add(symbol(it, color, 18), wrap()) }
        add(text(label, 16f, color, bold = true).lines(1), wrap())
        contentDescription = label
        makeFocusable(1.06f, onClick)
    }

/** One choice of several: filled sapphire when it is the current one. */
fun Context.chip(label: String, symbol: Symbol? = null, selected: Boolean, onClick: () -> Unit): LinearLayout =
    horizontal(8) {
        val color = if (selected) Color.WHITE else Sapphire.TEXT
        gravity = Gravity.CENTER
        minimumHeight = dp(42)
        pad(20, 8)
        background = if (selected) SapphireFillDrawable(context, 999f) else LensDrawable(context, false)
        symbol?.let { add(symbol(it, color, 18), wrap()) }
        add(text(label, 16f, color, bold = true).lines(1), wrap())
        contentDescription = if (selected) "$label, selected" else label
        makeFocusable(1.05f, onClick)
    }

// MARK: Cards and rows

/** GlassSectionCard. */
fun Context.sectionCard(title: String? = null, symbol: Symbol? = null, tint: Int = Sapphire.CYAN, spacingDp: Int = 10, block: LinearLayout.() -> Unit): LinearLayout =
    vertical(spacingDp) {
        background = GlassDrawable(context, 22f, tint)
        pad(20, 18)
        if (title != null) add(sectionTitle(title, symbol))
        block()
    }

fun Context.sectionTitle(title: String, symbol: Symbol? = null, sizeSp: Float = 18f): View = horizontal(8) {
    gravity = Gravity.CENTER_VERTICAL
    symbol?.let { add(symbol(it, Sapphire.CYAN, 20), wrap()) }
    add(text(title, sizeSp, bold = true).lines(1), 0, wrap(), 1f)
}

fun Context.note(value: String, sizeSp: Float = 14f): TextView = text(value, sizeSp, Sapphire.TEXT_SECONDARY).apply { setLineSpacing(dp(3).toFloat(), 1f) }

/** The iPhone-style switch: sapphire with a white knob when on. */
class SwitchView(context: Context) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    var isOn = false
        set(value) { field = value; invalidate() }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) = setMeasuredDimension(context.dp(50), context.dp(30))

    override fun onDraw(canvas: Canvas) {
        val h = height.toFloat()
        val inset = h * 0.09f
        rect.set(0f, 0f, width.toFloat(), h)
        paint.color = if (isOn) Sapphire.CYAN else Sapphire.alpha(Sapphire.TEXT, 0.24f)
        canvas.drawRoundRect(rect, h / 2, h / 2, paint)
        paint.color = Color.WHITE
        canvas.drawCircle(if (isOn) width - h / 2 else h / 2, h / 2, h / 2 - inset, paint)
    }
}

/** ToggleRow: a title, a detail line and a switch. OK flips it. */
fun Context.switchRow(title: String, detail: String?, icon: View? = null, isOn: () -> Boolean, onChange: (Boolean) -> Unit): View {
    val state = SwitchView(this)
    val row = row(title, detail, icon, state) {}
    fun render() {
        state.isOn = isOn()
        row.contentDescription = "$title, " + if (state.isOn) "on" else "off"
    }
    row.makeFocusable(1.01f) { onChange(!isOn()); render() }
    render()
    return row
}

fun Context.row(title: String, detail: String? = null, icon: View? = null, trailing: View? = null, onClick: () -> Unit): LinearLayout =
    horizontal(14) {
        gravity = Gravity.CENTER_VERTICAL
        background = RowDrawable(context)
        minimumHeight = dp(54)
        pad(16, 10)
        icon?.let { add(it, wrap()) }
        add(vertical(4) {
            add(text(title, 17f, bold = true).lines(1))
            detail?.let { add(note(it, 13.5f).lines(3)) }
        }, 0, wrap(), 1f)
        trailing?.let { add(it, wrap()) }
        makeFocusable(1.01f, onClick)
    }

fun Context.valueLabel(value: String, color: Int = Sapphire.CYAN): TextView = text(value, 15f, color, bold = true)

/** GlassEmptyState. */
fun Context.emptyState(symbol: Symbol, title: String, message: String): View = vertical(10) {
    gravity = Gravity.CENTER_HORIZONTAL
    background = GlassDrawable(context, 22f)
    pad(28, 26)
    add(FrameLayout(context).apply {
        background = CrystalDrawable(context, 16f, Sapphire.CYAN)
        addView(symbol(symbol, Sapphire.CYAN, 26), FrameLayout.LayoutParams(wrap(), wrap(), Gravity.CENTER))
    }, dp(56), dp(56))
    add(text(title, 18f, bold = true), wrap())
    add(note(message).apply { gravity = Gravity.CENTER }, wrap())
}

/** A thin progress track in one colour. */
class TrackView(context: Context, private val fraction: Double, private val color: Int, private val track: Int, private val knob: Boolean = false) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    override fun onDraw(canvas: Canvas) {
        val h = if (knob) height * 0.36f else height.toFloat()
        val y = height / 2f
        paint.shader = null
        paint.color = track
        rect.set(0f, y - h / 2, width.toFloat(), y + h / 2)
        canvas.drawRoundRect(rect, h / 2, h / 2, paint)
        val end = (width * fraction.coerceIn(0.0, 1.0)).toFloat()
        if (end > 0) {
            paint.color = color
            rect.right = maxOf(end, h)
            canvas.drawRoundRect(rect, h / 2, h / 2, paint)
        }
        if (knob) {
            val r = height / 2f - 1f
            val x = end.coerceIn(r, width - r)
            paint.color = Sapphire.alpha(Sapphire.BLUE, 0.35f)
            canvas.drawCircle(x, y, r, paint)
            paint.color = Color.WHITE
            canvas.drawCircle(x, y, r - context.dp(1), paint)
        }
    }
}

/** Artwork under a dark lower gradient, clipped to the card's corners. */
fun Context.artCard(radiusDp: Int, load: (ImageView) -> Unit, content: FrameLayout.() -> Unit): FrameLayout = FrameLayout(this).apply {
    val radius = dp(radiusDp).toFloat()
    outlineProvider = object : ViewOutlineProvider() {
        override fun getOutline(view: View, outline: Outline) = outline.setRoundRect(0, 0, view.width, view.height, radius)
    }
    clipToOutline = true
    foreground = ArtEdgeDrawable(context, radiusDp.toFloat())
    addView(ImageView(context).apply { scaleType = ImageView.ScaleType.CENTER_CROP; load(this) }, FrameLayout.LayoutParams(match(), match()))
    addView(View(context).apply {
        background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(0x00000000, 0x33000000, 0xCC000000.toInt()))
    }, FrameLayout.LayoutParams(match(), match()))
    content()
}

// MARK: Scrolling

/** Keeps a heading's worth of space around the focused control, and the page top when near it. */
class PageScroll(context: Context) : ScrollView(context) {
    init {
        isFocusable = false
        descendantFocusability = ViewGroup.FOCUS_AFTER_DESCENDANTS
        isFillViewport = true
        clipToPadding = false
        clipChildren = false
        isVerticalScrollBarEnabled = false
        overScrollMode = View.OVER_SCROLL_NEVER
    }

    override fun computeScrollDeltaToGetChildRectOnScreen(rect: Rect): Int {
        val padded = Rect(rect)
        padded.top = if (padded.top < height / 2) 0 else padded.top - context.dp(56)
        padded.bottom += context.dp(28)
        // A control taller than the screen can't have both; show its start.
        if (padded.height() > height) padded.bottom = padded.top + height
        return super.computeScrollDeltaToGetChildRectOnScreen(padded)
    }
}

class RowScroll(context: Context) : HorizontalScrollView(context) {
    init {
        isFocusable = false
        descendantFocusability = ViewGroup.FOCUS_AFTER_DESCENDANTS
        clipToPadding = false
        clipChildren = false
        isHorizontalScrollBarEnabled = false
        overScrollMode = View.OVER_SCROLL_NEVER
    }

    override fun computeScrollDeltaToGetChildRectOnScreen(rect: Rect): Int {
        val padded = Rect(rect)
        padded.left -= context.dp(40)
        padded.right += context.dp(40)
        return super.computeScrollDeltaToGetChildRectOnScreen(padded)
    }
}

/** Full-height Sapphire artwork for the welcome screen, fading into the page at its edges. */
class HeroArtView(context: Context) : ImageView(context) {
    private val paint = Paint()
    private val fades = mutableListOf<Shader>()

    init {
        scaleType = ScaleType.CENTER_CROP
        setImageResource(R.drawable.sapphire_hero)
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        val on = Sapphire.BACKGROUND
        val off = Sapphire.alpha(on, 0f)
        fades.clear()
        fades += LinearGradient(0f, 0f, w * 0.34f, 0f, on, off, Shader.TileMode.CLAMP)
        fades += LinearGradient(w * 0.93f, 0f, w.toFloat(), 0f, off, on, Shader.TileMode.CLAMP)
        fades += LinearGradient(0f, 0f, 0f, h * 0.14f, Sapphire.RAISED, Sapphire.alpha(Sapphire.RAISED, 0f), Shader.TileMode.CLAMP)
        fades += LinearGradient(0f, h * 0.80f, 0f, h.toFloat(), off, on, Shader.TileMode.CLAMP)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        for (fade in fades) {
            paint.shader = fade
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        }
    }
}

/** SapphireShieldHero: a shield in tilted orbits, with an arc that shows the real Focus state. */
class ShieldView(context: Context) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    private val path = android.graphics.Path()
    var progress = 0f
        set(value) { field = value; invalidate() }
    var active = false
        set(value) { field = value; invalidate() }

    override fun onDraw(canvas: Canvas) {
        val s = minOf(width, height).toFloat()
        val c = s / 2
        paint.style = Paint.Style.STROKE
        paint.shader = null
        paint.strokeWidth = s * 0.014f
        for ((w, h, tilt) in listOf(Triple(0.96f, 0.32f, -18f), Triple(0.88f, 0.28f, 24f))) {
            canvas.save()
            canvas.rotate(tilt, c, c)
            paint.color = Sapphire.alpha(if (tilt < 0) Sapphire.BLUE else Sapphire.PURPLE, 0.38f)
            rect.set(c - s * w / 2, c - s * h / 2, c + s * w / 2, c + s * h / 2)
            canvas.drawOval(rect, paint)
            canvas.restore()
        }
        paint.strokeWidth = s * 0.042f
        paint.strokeCap = Paint.Cap.ROUND
        rect.set(s * 0.12f, s * 0.12f, s * 0.88f, s * 0.88f)
        paint.color = Sapphire.HAIRLINE
        canvas.drawOval(rect, paint)
        if (progress > 0) {
            paint.color = Color.BLACK
            paint.shader = LinearGradient(0f, 0f, s, s, Sapphire.CYAN, Sapphire.PURPLE, Shader.TileMode.CLAMP)
            canvas.drawArc(rect, -90f, 360f * progress.coerceIn(0f, 1f), false, paint)
        }
        val u = s * 0.42f / 24f
        canvas.save()
        canvas.translate(c - 12f * u, c - 12f * u)
        canvas.scale(u, u)
        path.reset()
        path.moveTo(12f, 1f); path.lineTo(21f, 4.4f); path.lineTo(21f, 11f)
        path.cubicTo(21f, 17.4f, 17f, 21.2f, 12f, 23f); path.cubicTo(7f, 21.2f, 3f, 17.4f, 3f, 11f); path.lineTo(3f, 4.4f); path.close()
        paint.style = Paint.Style.FILL
        paint.color = Color.BLACK
        paint.shader = LinearGradient(3f, 1f, 21f, 23f, intArrayOf(Color.rgb(140, 179, 255), Sapphire.CYAN, Sapphire.PURPLE), null, Shader.TileMode.CLAMP)
        canvas.drawPath(path, paint)
        paint.shader = null
        paint.color = Color.WHITE
        if (active) {
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 2.6f
            paint.strokeJoin = Paint.Join.ROUND
            path.reset(); path.moveTo(8f, 12f); path.lineTo(11f, 15f); path.lineTo(16.4f, 9f)
            canvas.drawPath(path, paint)
        } else {
            canvas.drawRect(8.6f, 8.4f, 10.9f, 15.6f, paint)
            canvas.drawRect(13.1f, 8.4f, 15.4f, 15.6f, paint)
        }
        canvas.restore()
    }
}

// MARK: Dialog

class Choice(val label: String, val symbol: Symbol, val danger: Boolean = false, val action: () -> Unit)

/** What can be done with one app or video: a short list, the likeliest first and already focused. */
fun Activity.choose(title: String, icon: View, choices: List<Choice>) {
    val dialog = Dialog(this, R.style.Theme_QuietFeed_Dialog)
    val rows = choices.map { choice ->
        val color = if (choice.danger) Sapphire.DESTRUCTIVE else Sapphire.CYAN
        row(choice.label, null, symbol(choice.symbol, color)) { dialog.dismiss(); choice.action() }
    }
    val panel = vertical(10) {
        background = GradientDrawable().apply { setColor(Sapphire.BACKGROUND); cornerRadius = dp(26).toFloat(); setStroke(dp(1), Color.WHITE) }
        pad(24, 22)
        add(horizontal(14) {
            gravity = Gravity.CENTER_VERTICAL
            add(icon, wrap())
            add(text(title, 20f, bold = true).lines(2), 0, wrap(), 1f)
        })
        rows.forEach { add(it) }
    }
    dialog.setContentView(panel, ViewGroup.LayoutParams(dp(430), wrap()))
    dialog.window?.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
    dialog.show()
    rows.first().requestFocus()
}

/** One line of the hint bar: a key's name on a small key cap, then what it does here. */
fun Context.hint(key: String, does: String): View = hint(text(key, 12f, Sapphire.TEXT, bold = true), does)

/** Drawn, not typed: some TVs show arrow characters as coloured emoji. */
fun Context.hint(vararg keys: Symbol, does: String): View =
    hint(horizontal(5) { keys.forEach { add(symbol(it, Sapphire.TEXT, 14), wrap()) } }, does)

private fun Context.hint(cap: View, does: String): View = horizontal(7) {
    gravity = Gravity.CENTER_VERTICAL
    add(cap.apply {
        pad(8, 3)
        background = GradientDrawable().apply { setColor(Color.WHITE); cornerRadius = dp(7).toFloat(); setStroke(dp(1), Sapphire.HAIRLINE) }
    }, wrap())
    add(text(does, 13f, Sapphire.TEXT_SECONDARY), wrap())
}

/** A glass confirmation. Cancel has focus first, so a stray OK press never deletes anything. */
fun Activity.confirm(title: String, message: String, action: String, danger: Boolean = false, onConfirm: () -> Unit) {
    val dialog = Dialog(this, R.style.Theme_QuietFeed_Dialog)
    val cancel = button("Cancel") { dialog.dismiss() }
    val panel = vertical(14) {
        background = GradientDrawable().apply { setColor(Sapphire.RAISED); cornerRadius = dp(26).toFloat(); setStroke(dp(1), Color.WHITE) }
        pad(30, 26)
        add(text(title, 22f, bold = true))
        add(note(message, 16f))
        add(View(context), match(), dp(4))
        add(horizontal(14) {
            gravity = Gravity.END
            add(cancel, wrap())
            add(button(action, kind = if (danger) ButtonKind.DANGER else ButtonKind.PRIMARY) { dialog.dismiss(); onConfirm() }, wrap())
        })
    }
    dialog.setContentView(panel, ViewGroup.LayoutParams(dp(520), wrap()))
    dialog.window?.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
    dialog.show()
    cancel.requestFocus()
}
