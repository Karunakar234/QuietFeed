package app.quietfeed.firetv

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.LinearGradient
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.drawable.Drawable

/**
 * Sapphire glass for a 10-foot screen: the iPhone app's palette (ObsidianGlassPalette) and its drawn
 * surfaces (ObsidianGlassSurface, CrystalTile, SapphireDock). Everything is gradients and strokes,
 * never blur, so it stays smooth on a Fire TV Stick. With Reduce Visual Effects on, surfaces are solid.
 */
object Sapphire {
    val BACKGROUND = Color.rgb(239, 243, 255)
    val RAISED = Color.rgb(249, 250, 255)
    val PANEL = Color.WHITE
    val HIGHLIGHT = Color.rgb(220, 231, 255)
    val CYAN = Color.rgb(24, 69, 217)
    val BLUE = Color.rgb(0, 92, 226)
    val PURPLE = Color.rgb(113, 64, 206)
    val TEXT = Color.rgb(23, 20, 76)
    val TEXT_SECONDARY = Color.rgb(65, 69, 116)
    val DESTRUCTIVE = Color.rgb(179, 27, 57)
    val SUCCESS = Color.rgb(0, 107, 90)
    val HAIRLINE = alpha(TEXT, 0.16f)

    /** SpatialCard.spectrum: the iridescent crystal edge. */
    val SPECTRUM = intArrayOf(
        Color.WHITE, Color.rgb(112, 232, 255), Color.WHITE, Color.rgb(171, 128, 255),
        Color.rgb(255, 171, 230), Color.WHITE, Color.rgb(255, 230, 179), Color.WHITE,
    )

    /** Settings ▸ Appearance, read once per screen. */
    var reducedEffects = false
    var glass = Glass.MODERATE

    enum class Glass(val title: String, val fill: Float, val glow: Float) {
        SUBTLE("Subtle", 0.46f, 0.10f), MODERATE("Moderate", 0.62f, 0.16f), STRONG("Strong", 0.78f, 0.24f)
    }

    fun apply(prefs: Prefs) {
        reducedEffects = prefs.reducedEffects
        glass = prefs.glass
    }

    fun alpha(color: Int, value: Float): Int =
        Color.argb((value.coerceIn(0f, 1f) * 255).toInt(), Color.red(color), Color.green(color), Color.blue(color))

    /** PlatformAccentProvider: edges, glows and progress only, never whole surfaces. */
    fun accent(platformId: String): Int = when (platformId) {
        "youtube" -> Color.rgb(255, 0, 51)
        "youtube_music" -> Color.rgb(255, 23, 69)
        "spotify" -> Color.rgb(31, 214, 97)
        "instagram" -> Color.rgb(217, 69, 240)
        "facebook" -> Color.rgb(23, 120, 242)
        "reddit" -> Color.rgb(255, 69, 0)
        "x", "threads" -> Color.rgb(110, 118, 140)
        "tiktok" -> Color.rgb(255, 43, 102)
        "linkedin" -> Color.rgb(10, 102, 194)
        "pandora" -> Color.rgb(54, 102, 255)
        "netflix" -> Color.rgb(230, 10, 20)
        "amazon_prime" -> Color.rgb(26, 168, 240)
        "hbo_max" -> Color.rgb(122, 79, 242)
        "disney_plus" -> Color.rgb(51, 122, 255)
        "hulu" -> Color.rgb(28, 230, 102)
        "paramount_plus" -> Color.rgb(41, 122, 245)
        "peacock" -> Color.rgb(247, 179, 36)
        "aha" -> Color.rgb(255, 102, 0)
        "etv_win" -> Color.rgb(237, 28, 36)
        "sun_nxt" -> Color.rgb(255, 140, 13)
        "apple_tv" -> Color.rgb(130, 138, 160)
        "tubi" -> Color.rgb(255, 214, 26)
        "pluto_tv" -> Color.rgb(250, 217, 26)
        "zee5" -> Color.rgb(130, 41, 219)
        "amazon_music" -> Color.rgb(38, 217, 217)
        "twitch" -> Color.rgb(145, 69, 255)
        "crunchyroll" -> Color.rgb(245, 117, 33)
        else -> CYAN
    }
}

/** Shared plumbing: density, focus state and an outline for the lift under a focused control. */
abstract class SapphireDrawable(context: Context) : Drawable() {
    protected val density = context.resources.displayMetrics.density
    protected val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    protected val rect = RectF()
    protected var focused = false
    protected open val cornerRadius: Float = 0f

    protected fun px(dp: Float) = dp * density
    protected fun radius() = minOf(cornerRadius, minOf(bounds.width(), bounds.height()) / 2f)

    override fun isStateful() = true
    override fun onStateChange(state: IntArray): Boolean {
        val now = state.any { it == android.R.attr.state_focused }
        if (now == focused) return false
        focused = now
        invalidateSelf()
        return true
    }

    override fun onBoundsChange(bounds: Rect) = prepare(bounds)

    /** Gradients are built here, once per size, so drawing allocates nothing. */
    protected open fun prepare(b: Rect) {}

    override fun getOutline(outline: Outline) {
        outline.setRoundRect(bounds, radius())
        outline.alpha = 0.6f
    }

    protected fun fill(canvas: Canvas, inset: Float, shader: Shader?, color: Int = Color.BLACK) {
        paint.style = Paint.Style.FILL
        shape(canvas, inset, shader, color)
    }

    protected fun stroke(canvas: Canvas, inset: Float, width: Float, shader: Shader?, color: Int = Color.BLACK) {
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = width
        shape(canvas, inset + width / 2, shader, color)
    }

    private fun shape(canvas: Canvas, inset: Float, shader: Shader?, color: Int) {
        // The paint's alpha also scales a shader, so it must be opaque when one is set.
        paint.color = if (shader != null) Color.BLACK else color
        paint.shader = shader
        rect.set(bounds)
        rect.inset(inset, inset)
        val r = (radius() - inset).coerceAtLeast(0f)
        canvas.drawRoundRect(rect, r, r, paint)
        paint.shader = null
    }

    /** One unmistakable focus mark everywhere: a sapphire ring with a white line inside it. */
    protected fun focusRing(canvas: Canvas) {
        stroke(canvas, 0f, px(3f), null, Sapphire.CYAN)
        stroke(canvas, px(3f), px(1.5f), null, Color.WHITE)
    }

    protected fun vertical(b: Rect, colors: IntArray, stops: FloatArray? = null) =
        LinearGradient(0f, b.top.toFloat(), 0f, b.bottom.toFloat(), colors, stops, Shader.TileMode.CLAMP)

    protected fun spectrum(b: Rect) = SweepGradient(b.exactCenterX(), b.exactCenterY(), Sapphire.SPECTRUM, null)

    override fun setAlpha(alpha: Int) {}
    override fun setColorFilter(colorFilter: ColorFilter?) {}
    @Deprecated("Deprecated in Java")
    override fun getOpacity() = PixelFormat.TRANSLUCENT
}

/** ObsidianAmbientBackground: pearl, two atmospheric glows and one thin wave of light. */
class BackgroundDrawable(context: Context) : SapphireDrawable(context) {
    private var base: Shader? = null
    private val glows = mutableListOf<Shader>()
    private var wave: Shader? = null
    private val path = Path()

    override fun isStateful() = false

    override fun prepare(b: Rect) {
        val w = b.width().toFloat()
        val h = b.height().toFloat()
        base = vertical(b, intArrayOf(Sapphire.RAISED, Sapphire.BACKGROUND, Sapphire.BACKGROUND))
        glows.clear()
        fun glow(x: Float, y: Float, r: Float, color: Int, a: Float) {
            glows += RadialGradient(w * x, h * y, w * r, Sapphire.alpha(color, a), Sapphire.alpha(color, 0f), Shader.TileMode.CLAMP)
        }
        glow(0.62f, 0f, 0.42f, Sapphire.CYAN, 0.10f)
        glow(0.02f, 0.55f, 0.36f, Sapphire.BLUE, 0.10f)
        glow(0.98f, 0.95f, 0.40f, Sapphire.PURPLE, 0.12f)
        wave = LinearGradient(0f, 0f, w, 0f, intArrayOf(0, Sapphire.alpha(Sapphire.CYAN, 0.30f), 0), null, Shader.TileMode.CLAMP)
        path.reset()
        path.moveTo(0f, h * 0.20f)
        path.cubicTo(w * 0.28f, h * 0.08f, w * 0.62f, h * 0.30f, w, h * 0.14f)
    }

    override fun draw(canvas: Canvas) {
        fill(canvas, 0f, base)
        if (Sapphire.reducedEffects) return
        glows.forEach { fill(canvas, 0f, it) }
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = px(1.2f)
        paint.color = Color.BLACK
        paint.shader = wave
        canvas.drawPath(path, paint)
        paint.shader = null
    }

    @Deprecated("Deprecated in Java")
    override fun getOpacity() = PixelFormat.OPAQUE
}

/**
 * ObsidianGlassSurface: translucent pearl, a soft brand-coloured light from the top corner, a top sheen
 * and a thin reflective edge. Turns solid white with the sapphire ring when it has focus.
 */
class GlassDrawable(
    context: Context,
    radiusDp: Float,
    private val tint: Int = Sapphire.CYAN,
    private val selected: Boolean = false,
    private val dock: Boolean = false,
) : SapphireDrawable(context) {
    override val cornerRadius = radiusDp * density
    private var glow: Shader? = null
    private var sheen: Shader? = null
    private var edge: Shader? = null
    private var iridescent: Shader? = null

    override fun prepare(b: Rect) {
        val level = Sapphire.glass
        glow = RadialGradient(
            b.left.toFloat(), b.top.toFloat(), px(190f),
            Sapphire.alpha(tint, level.glow * if (selected) 1.6f else 1f), Sapphire.alpha(tint, 0f), Shader.TileMode.CLAMP,
        )
        sheen = vertical(b, intArrayOf(0xBFFFFFFF.toInt(), 0x00FFFFFF, 0x00FFFFFF), floatArrayOf(0f, 0.5f, 1f))
        edge = vertical(b, intArrayOf(Color.WHITE, Sapphire.alpha(Sapphire.BLUE, 0.28f), Sapphire.alpha(Sapphire.PURPLE, 0.26f), Color.WHITE))
        iridescent = spectrum(b)
    }

    override fun draw(canvas: Canvas) {
        val plain = Sapphire.reducedEffects
        fill(canvas, 0f, null, if (plain || focused) Sapphire.PANEL else Sapphire.alpha(Sapphire.PANEL, Sapphire.glass.fill))
        if (!plain) {
            fill(canvas, 0f, glow)
            fill(canvas, 0f, sheen)
        }
        when {
            focused -> focusRing(canvas)
            selected -> stroke(canvas, 0f, px(1.5f), null, Sapphire.alpha(tint, 0.6f))
            plain -> stroke(canvas, 0f, px(1f), null, Sapphire.HAIRLINE)
            else -> {
                stroke(canvas, 0f, px(1f), edge)
                if (dock) stroke(canvas, px(1.5f), px(1f), iridescent)
            }
        }
    }
}

/** A row inside a glass card: nothing until focused, then white with the ring. */
class RowDrawable(context: Context, radiusDp: Float = 14f) : SapphireDrawable(context) {
    override val cornerRadius = radiusDp * density
    override fun draw(canvas: Canvas) {
        fill(canvas, 0f, null, if (focused) Color.WHITE else Sapphire.alpha(Color.WHITE, 0.42f))
        if (focused) focusRing(canvas)
    }
}

/** CrystalTile: pearl face over a tinted lower thickness, cyan and pink edge light, spectral rim. */
class CrystalDrawable(context: Context, radiusDp: Float, private val tint: Int) : SapphireDrawable(context) {
    override val cornerRadius = radiusDp * density
    private var base: Shader? = null
    private var face: Shader? = null
    private var inner: Shader? = null
    private var left: Shader? = null
    private var bottom: Shader? = null
    private var gleam: Shader? = null
    private var rim: Shader? = null

    override fun prepare(b: Rect) {
        val h = b.height().toFloat()
        val w = b.width().toFloat()
        base = vertical(b, intArrayOf(Sapphire.alpha(tint, 0.35f), Sapphire.alpha(Sapphire.PURPLE, 0.45f)))
        face = vertical(b, intArrayOf(Color.WHITE, Color.rgb(237, 240, 255)))
        inner = RadialGradient(b.exactCenterX(), b.bottom.toFloat(), maxOf(w, h) * 0.7f, Sapphire.alpha(tint, 0.30f), Sapphire.alpha(tint, 0f), Shader.TileMode.CLAMP)
        left = LinearGradient(b.left.toFloat(), 0f, b.left + w * 0.35f, 0f, Color.argb(76, 115, 230, 255), Color.argb(0, 115, 230, 255), Shader.TileMode.CLAMP)
        bottom = vertical(b, intArrayOf(0x00FFABE6, 0x00FFABE6, 0x4DFFABE6), floatArrayOf(0f, 0.6f, 1f))
        gleam = LinearGradient(0f, b.top + h * 0.03f, 0f, b.top + h * 0.16f, intArrayOf(0x00FFFFFF, 0xE6FFFFFF.toInt(), 0x00FFFFFF), null, Shader.TileMode.CLAMP)
        rim = spectrum(b)
    }

    override fun draw(canvas: Canvas) {
        if (Sapphire.reducedEffects) {
            fill(canvas, 0f, null, Sapphire.PANEL)
            if (focused) focusRing(canvas) else stroke(canvas, 0f, px(1f), null, Sapphire.HAIRLINE)
            return
        }
        fill(canvas, 0f, base)
        canvas.save()
        // The face stops 3 dp short of the bottom, which leaves the visible glass thickness.
        canvas.scale(1f, (bounds.height() - px(3f)) / bounds.height(), bounds.exactCenterX(), bounds.top.toFloat())
        fill(canvas, 0f, face)
        fill(canvas, 0f, inner)
        fill(canvas, 0f, left)
        fill(canvas, 0f, bottom)
        fill(canvas, px(5f), gleam)
        if (!focused) {
            stroke(canvas, 0f, px(1.4f), null, Color.WHITE)
            stroke(canvas, px(1.4f), px(1.25f), rim)
        }
        canvas.restore()
        if (focused) focusRing(canvas)
    }
}

/** The filled sapphire capsule: primary buttons, Play and the selected channel. */
class SapphireFillDrawable(context: Context, radiusDp: Float, private val color: Int = Sapphire.CYAN) : SapphireDrawable(context) {
    override val cornerRadius = radiusDp * density
    private var body: Shader? = null
    private var gloss: Shader? = null
    private var rim: Shader? = null

    override fun prepare(b: Rect) {
        val light = if (color == Sapphire.CYAN) Color.rgb(36, 104, 255) else color
        body = LinearGradient(b.left.toFloat(), b.top.toFloat(), b.right.toFloat(), b.bottom.toFloat(), intArrayOf(light, color, light), null, Shader.TileMode.CLAMP)
        gloss = vertical(b, intArrayOf(0x73FFFFFF, 0x00FFFFFF, 0x00FFFFFF, 0x4D70E8FF), floatArrayOf(0f, 0.42f, 0.7f, 1f))
        rim = spectrum(b)
    }

    override fun draw(canvas: Canvas) {
        fill(canvas, 0f, if (Sapphire.reducedEffects) null else body, color)
        if (!Sapphire.reducedEffects) fill(canvas, 0f, gloss)
        if (focused) {
            // A blue ring would vanish on blue, so focus is a dark ring with a wide white one inside.
            stroke(canvas, 0f, px(2.5f), null, Sapphire.TEXT)
            stroke(canvas, px(2.5f), px(2.5f), null, Color.WHITE)
        } else {
            stroke(canvas, 0f, px(1.4f), if (Sapphire.reducedEffects) null else rim, Color.WHITE)
        }
    }
}

/** UnifiedFooterSelection: the pale lens behind the current tab. */
class LensDrawable(context: Context, private val active: Boolean) : SapphireDrawable(context) {
    override val cornerRadius = 999f * density
    private var body: Shader? = null
    private var rim: Shader? = null

    override fun prepare(b: Rect) {
        body = vertical(b, intArrayOf(0xF0FFFFFF.toInt(), Sapphire.alpha(Sapphire.BLUE, 0.16f), 0xC0FFFFFF.toInt()))
        rim = spectrum(b)
    }

    override fun draw(canvas: Canvas) {
        if (focused) {
            fill(canvas, 0f, null, Color.WHITE)
            focusRing(canvas)
        } else if (active) {
            if (Sapphire.reducedEffects) {
                stroke(canvas, 0f, px(2f), null, Sapphire.CYAN)
            } else {
                fill(canvas, 0f, body)
                stroke(canvas, 0f, px(1.2f), null, Sapphire.alpha(Sapphire.BLUE, 0.30f))
                stroke(canvas, px(1.2f), px(1f), rim)
            }
        }
    }
}

/** Glass edge drawn over artwork, with the ring when focused. Used as a card's foreground layer. */
class ArtEdgeDrawable(context: Context, radiusDp: Float) : SapphireDrawable(context) {
    override val cornerRadius = radiusDp * density
    private var rim: Shader? = null
    override fun prepare(b: Rect) { rim = spectrum(b) }
    override fun draw(canvas: Canvas) {
        if (focused) { focusRing(canvas); return }
        stroke(canvas, 0f, px(1.6f), null, Color.WHITE)
        if (!Sapphire.reducedEffects) stroke(canvas, px(1.6f), px(1.4f), rim)
    }
}
