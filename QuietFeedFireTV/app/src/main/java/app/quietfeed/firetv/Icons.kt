package app.quietfeed.firetv

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.view.View

/** Line symbols on a 24-unit grid, standing in for the SF Symbols the iPhone app uses. */
enum class Symbol {
    HOME, SLIDERS, SHIELD, CHART, LIBRARY, GEAR, PLAY, PAUSE, BOOKMARK, BOOKMARK_FILL, SPARKLE, PLAY_RECT,
    HEADPHONES, PEOPLE, MOON, CHECK, CHEVRON, GRID, TV, FILM, LIVE, MUSIC, TIMER, HOURGLASS, STACK, WAND,
    INFO, MINUS, RELOAD, CLOSE, ARROW_OUT, STAR, TRASH, SIZE, DROP, MENU, REWIND, FORWARD, PLAY_PAUSE
}

class SymbolView(context: Context, private var symbol: Symbol, private var color: Int, private val sizeDp: Int) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val path = Path()
    private val rect = RectF()

    fun set(symbol: Symbol, color: Int = this.color) {
        this.symbol = symbol
        this.color = color
        invalidate()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val size = context.dp(sizeDp)
        setMeasuredDimension(resolveSize(size, widthMeasureSpec), resolveSize(size, heightMeasureSpec))
    }

    override fun onDraw(canvas: Canvas) {
        val size = minOf(width, height).toFloat()
        canvas.save()
        canvas.translate((width - size) / 2f, (height - size) / 2f)
        canvas.scale(size / 24f, size / 24f)
        paint.color = color
        paint.strokeWidth = 1.9f
        paint.strokeCap = Paint.Cap.ROUND
        paint.strokeJoin = Paint.Join.ROUND
        draw24(canvas)
        canvas.restore()
    }

    private fun line(c: Canvas, vararg p: Float, close: Boolean = false, fill: Boolean = false) {
        path.reset()
        path.moveTo(p[0], p[1])
        for (i in 2 until p.size step 2) path.lineTo(p[i], p[i + 1])
        if (close) path.close()
        paint.style = if (fill) Paint.Style.FILL_AND_STROKE else Paint.Style.STROKE
        c.drawPath(path, paint)
    }

    private fun circle(c: Canvas, x: Float, y: Float, r: Float, fill: Boolean = false) {
        paint.style = if (fill) Paint.Style.FILL else Paint.Style.STROKE
        c.drawCircle(x, y, r, paint)
    }

    private fun box(c: Canvas, l: Float, t: Float, r: Float, b: Float, radius: Float, fill: Boolean = false) {
        paint.style = if (fill) Paint.Style.FILL else Paint.Style.STROKE
        rect.set(l, t, r, b)
        c.drawRoundRect(rect, radius, radius, paint)
    }

    private fun arc(c: Canvas, l: Float, t: Float, r: Float, b: Float, start: Float, sweep: Float) {
        paint.style = Paint.Style.STROKE
        rect.set(l, t, r, b)
        c.drawArc(rect, start, sweep, false, paint)
    }

    private fun draw24(c: Canvas) {
        when (symbol) {
            Symbol.HOME -> { line(c, 3f, 11f, 12f, 3.5f, 21f, 11f); line(c, 5.5f, 9.5f, 5.5f, 20f, 10f, 20f, 10f, 14.5f, 14f, 14.5f, 14f, 20f, 18.5f, 20f, 18.5f, 9.5f) }
            Symbol.SLIDERS -> for ((y, x) in listOf(6f to 15.5f, 12f to 8.5f, 18f to 14f)) {
                line(c, 3.5f, y, x - 2.4f, y); line(c, x + 2.4f, y, 20.5f, y); circle(c, x, y, 2.3f)
            }
            Symbol.SHIELD -> { shield(c); line(c, 8.6f, 12f, 11.2f, 14.6f, 15.6f, 9.6f) }
            Symbol.CHART -> { box(c, 4f, 13f, 7f, 20f, 1f, true); box(c, 10.5f, 8f, 13.5f, 20f, 1f, true); box(c, 17f, 4f, 20f, 20f, 1f, true) }
            Symbol.LIBRARY -> { box(c, 3f, 9f, 21f, 20.5f, 2.6f); line(c, 5.5f, 6.2f, 18.5f, 6.2f); line(c, 8f, 3.4f, 16f, 3.4f); line(c, 10.5f, 12.4f, 10.5f, 17.2f, 14.6f, 14.8f, close = true, fill = true) }
            Symbol.GEAR -> {
                circle(c, 12f, 12f, 3.1f)
                circle(c, 12f, 12f, 7f)
                for (i in 0 until 8) { c.save(); c.rotate(i * 45f, 12f, 12f); line(c, 12f, 2.6f, 12f, 4.6f); c.restore() }
            }
            Symbol.PLAY -> line(c, 7.5f, 5f, 7.5f, 19f, 18.5f, 12f, close = true, fill = true)
            Symbol.PAUSE -> { box(c, 6.5f, 5f, 10f, 19f, 1.2f, true); box(c, 14f, 5f, 17.5f, 19f, 1.2f, true) }
            Symbol.BOOKMARK -> line(c, 6.5f, 4f, 17.5f, 4f, 17.5f, 20f, 12f, 15.6f, 6.5f, 20f, close = true)
            Symbol.BOOKMARK_FILL -> line(c, 6.5f, 4f, 17.5f, 4f, 17.5f, 20f, 12f, 15.6f, 6.5f, 20f, close = true, fill = true)
            Symbol.SPARKLE -> {
                path.reset(); path.moveTo(12f, 3f)
                path.quadTo(13f, 11f, 21f, 12f); path.quadTo(13f, 13f, 12f, 21f)
                path.quadTo(11f, 13f, 3f, 12f); path.quadTo(11f, 11f, 12f, 3f); path.close()
                paint.style = Paint.Style.FILL; c.drawPath(path, paint)
            }
            Symbol.PLAY_RECT -> { box(c, 3f, 5f, 21f, 19f, 3f); line(c, 10.2f, 9.4f, 10.2f, 14.6f, 14.6f, 12f, close = true, fill = true) }
            Symbol.HEADPHONES -> { arc(c, 4f, 4f, 20f, 20f, 180f, 180f); line(c, 4f, 12f, 4f, 15f); line(c, 20f, 12f, 20f, 15f); box(c, 3.4f, 14f, 7.6f, 20.4f, 1.8f, true); box(c, 16.4f, 14f, 20.6f, 20.4f, 1.8f, true) }
            Symbol.PEOPLE -> { circle(c, 9f, 8.2f, 3.4f); arc(c, 2.6f, 13.6f, 15.4f, 26f, 180f, 180f); arc(c, 13.4f, 5f, 19.6f, 11.2f, -100f, 190f); arc(c, 12f, 13.8f, 21.4f, 26f, 270f, 90f) }
            Symbol.MOON -> {
                path.reset(); path.moveTo(14.5f, 3.4f)
                path.cubicTo(4f, 3.6f, 1.5f, 15f, 9.5f, 19.4f); path.cubicTo(13.6f, 21.6f, 18.4f, 20f, 20.4f, 16.2f)
                path.cubicTo(13f, 17f, 9.6f, 9.6f, 14.5f, 3.4f); path.close()
                paint.style = Paint.Style.FILL; c.drawPath(path, paint)
            }
            Symbol.CHECK -> line(c, 5f, 12.6f, 10f, 17.4f, 19f, 6.8f)
            Symbol.CHEVRON -> line(c, 9.5f, 5.5f, 16f, 12f, 9.5f, 18.5f)
            Symbol.GRID -> for (x in listOf(4f, 13.5f)) for (y in listOf(4f, 13.5f)) box(c, x, y, x + 6.5f, y + 6.5f, 1.8f)
            Symbol.TV -> { box(c, 3f, 4.5f, 21f, 16.5f, 2.6f); line(c, 8.5f, 20f, 15.5f, 20f) }
            Symbol.FILM -> { box(c, 3.5f, 5f, 20.5f, 19f, 2f); line(c, 7.6f, 5f, 7.6f, 19f); line(c, 16.4f, 5f, 16.4f, 19f); line(c, 7.6f, 12f, 16.4f, 12f) }
            Symbol.LIVE -> { circle(c, 12f, 12f, 2f, true); arc(c, 7f, 7f, 17f, 17f, -50f, 100f); arc(c, 7f, 7f, 17f, 17f, 130f, 100f); arc(c, 3f, 3f, 21f, 21f, -45f, 90f); arc(c, 3f, 3f, 21f, 21f, 135f, 90f) }
            Symbol.MUSIC -> { circle(c, 7.4f, 17.4f, 2.7f, true); circle(c, 16.8f, 15.6f, 2.7f, true); line(c, 9.4f, 17f, 9.4f, 6.4f, 18.8f, 4.4f, 18.8f, 15.4f) }
            Symbol.TIMER -> { circle(c, 12f, 13.4f, 7.6f); line(c, 12f, 9.4f, 12f, 13.4f, 14.8f, 15f); line(c, 9.6f, 2.8f, 14.4f, 2.8f) }
            Symbol.HOURGLASS -> { line(c, 6f, 3.4f, 18f, 3.4f); line(c, 6f, 20.6f, 18f, 20.6f); line(c, 7.4f, 3.4f, 7.4f, 7.4f, 16.6f, 16.6f, 16.6f, 20.6f); line(c, 16.6f, 3.4f, 16.6f, 7.4f, 7.4f, 16.6f, 7.4f, 20.6f) }
            Symbol.STACK -> { box(c, 3.5f, 9f, 20.5f, 20f, 2.4f); line(c, 6f, 6f, 18f, 6f); line(c, 8.5f, 3.2f, 15.5f, 3.2f) }
            Symbol.WAND -> { line(c, 4f, 20f, 14f, 10f); line(c, 17.5f, 3.4f, 17.5f, 8.6f); line(c, 14.9f, 6f, 20.1f, 6f); line(c, 19.4f, 13f, 19.4f, 16f); line(c, 17.9f, 14.5f, 20.9f, 14.5f); line(c, 9f, 3.6f, 9f, 6.6f); line(c, 7.5f, 5.1f, 10.5f, 5.1f) }
            Symbol.INFO -> { circle(c, 12f, 12f, 8.6f); line(c, 12f, 11.4f, 12f, 16.2f); circle(c, 12f, 7.9f, 1.2f, true) }
            Symbol.MINUS -> { circle(c, 12f, 12f, 8.6f); line(c, 8.4f, 12f, 15.6f, 12f) }
            Symbol.RELOAD -> { arc(c, 4.4f, 4.4f, 19.6f, 19.6f, -20f, 290f); line(c, 20.4f, 4.6f, 19.4f, 9.6f, 14.6f, 8.6f) }
            Symbol.CLOSE -> { line(c, 6f, 6f, 18f, 18f); line(c, 18f, 6f, 6f, 18f) }
            Symbol.ARROW_OUT -> { line(c, 6.4f, 17.6f, 17.6f, 6.4f); line(c, 9f, 6.4f, 17.6f, 6.4f, 17.6f, 15f) }
            Symbol.STAR -> star(c)
            Symbol.TRASH -> { line(c, 4.4f, 6.4f, 19.6f, 6.4f); line(c, 9.4f, 6.4f, 9.4f, 3.6f, 14.6f, 3.6f, 14.6f, 6.4f); line(c, 6.2f, 6.4f, 7.2f, 20.4f, 16.8f, 20.4f, 17.8f, 6.4f); line(c, 10.4f, 10.4f, 10.4f, 16.4f); line(c, 13.6f, 10.4f, 13.6f, 16.4f) }
            Symbol.MENU -> { line(c, 4f, 7f, 20f, 7f); line(c, 4f, 12f, 20f, 12f); line(c, 4f, 17f, 20f, 17f) }
            Symbol.REWIND -> { line(c, 11f, 6f, 11f, 18f, 3f, 12f, close = true, fill = true); line(c, 20f, 6f, 20f, 18f, 12f, 12f, close = true, fill = true) }
            Symbol.FORWARD -> { line(c, 4f, 6f, 4f, 18f, 12f, 12f, close = true, fill = true); line(c, 13f, 6f, 13f, 18f, 21f, 12f, close = true, fill = true) }
            Symbol.PLAY_PAUSE -> { line(c, 3.5f, 6f, 3.5f, 18f, 11.5f, 12f, close = true, fill = true); line(c, 16f, 6f, 16f, 18f); line(c, 20.5f, 6f, 20.5f, 18f) }
            Symbol.SIZE -> { line(c, 4f, 9.4f, 4f, 4f, 9.4f, 4f); line(c, 20f, 14.6f, 20f, 20f, 14.6f, 20f); line(c, 4f, 4f, 10f, 10f); line(c, 20f, 20f, 14f, 14f) }
            Symbol.DROP -> {
                path.reset(); path.moveTo(12f, 3f); path.cubicTo(8f, 8.4f, 5.6f, 11.4f, 5.6f, 14.6f)
                path.cubicTo(5.6f, 23f, 18.4f, 23f, 18.4f, 14.6f); path.cubicTo(18.4f, 11.4f, 16f, 8.4f, 12f, 3f); path.close()
                paint.style = Paint.Style.STROKE; c.drawPath(path, paint)
            }
        }
    }

    private fun shield(c: Canvas) {
        path.reset(); path.moveTo(12f, 2.8f); path.lineTo(19.8f, 5.6f); path.lineTo(19.8f, 11.4f)
        path.cubicTo(19.8f, 16.6f, 16.4f, 19.8f, 12f, 21.4f); path.cubicTo(7.6f, 19.8f, 4.2f, 16.6f, 4.2f, 11.4f)
        path.lineTo(4.2f, 5.6f); path.close()
        paint.style = Paint.Style.STROKE; c.drawPath(path, paint)
    }

    private fun star(c: Canvas) {
        path.reset()
        for (i in 0 until 10) {
            val r = if (i % 2 == 0) 9.4f else 3.9f
            val a = Math.toRadians(-90.0 + i * 36.0)
            val x = 12f + (r * Math.cos(a)).toFloat()
            val y = 12.6f + (r * Math.sin(a)).toFloat()
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        paint.style = Paint.Style.FILL; c.drawPath(path, paint)
    }
}

/** PlatformBrandIcon: the same drawn marks as iPhone, on rounded tiles of one size. No logo files are bundled. */
class BrandIconView(context: Context, private val platformId: String, private val sizeDp: Int) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val path = Path()
    private val rect = RectF()

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val size = context.dp(sizeDp)
        setMeasuredDimension(resolveSize(size, widthMeasureSpec), resolveSize(size, heightMeasureSpec))
    }

    private fun fill(color: Int) { paint.shader = null; paint.style = Paint.Style.FILL; paint.color = color }
    private fun line(color: Int, width: Float) { paint.shader = null; paint.style = Paint.Style.STROKE; paint.strokeWidth = width; paint.color = color }

    private fun tile(c: Canvas, s: Float, color: Int) {
        fill(color); rect.set(0f, 0f, s, s); c.drawRoundRect(rect, s * 0.24f, s * 0.24f, paint)
    }

    private fun play(c: Canvas, cx: Float, cy: Float, r: Float, color: Int) {
        fill(color); path.reset()
        path.moveTo(cx - r * 0.75f, cy - r); path.lineTo(cx - r * 0.75f, cy + r); path.lineTo(cx + r, cy); path.close()
        c.drawPath(path, paint)
    }

    private fun letters(c: Canvas, s: Float, value: String, color: Int, background: Int, scale: Float = 0.62f, dx: Float = 0f, dy: Float = 0f) {
        tile(c, s, background)
        glyphs(c, s, value, color, scale, dx, dy)
    }

    private fun glyphs(c: Canvas, s: Float, value: String, color: Int, scale: Float, dx: Float = 0f, dy: Float = 0f) {
        fill(color)
        paint.typeface = BLACK
        paint.textAlign = Paint.Align.CENTER
        paint.textSize = s * scale
        // Long lettermarks (hulu, tubi, prime) must stay inside the tile whatever font the TV uses.
        val width = paint.measureText(value)
        if (width > s * 0.86f) paint.textSize *= s * 0.86f / width
        val m = paint.fontMetrics
        c.drawText(value, s / 2 + dx * s, s / 2 - (m.ascent + m.descent) / 2 + dy * s, paint)
    }

    private fun note(c: Canvas, s: Float, color: Int, dx: Float, dy: Float) {
        c.save(); c.translate(dx * s, dy * s)
        fill(color); c.drawCircle(s * 0.42f, s * 0.68f, s * 0.12f, paint)
        line(color, s * 0.09f)
        paint.strokeCap = Paint.Cap.ROUND; paint.strokeJoin = Paint.Join.ROUND
        path.reset(); path.moveTo(s * 0.50f, s * 0.68f); path.lineTo(s * 0.50f, s * 0.25f)
        path.quadTo(s * 0.54f, s * 0.42f, s * 0.70f, s * 0.42f)
        c.drawPath(path, paint)
        c.restore()
    }

    override fun onDraw(canvas: Canvas) {
        val s = minOf(width, height).toFloat()
        canvas.save()
        canvas.translate((width - s) / 2f, (height - s) / 2f)
        val white = Color.WHITE
        val black = Color.BLACK
        when (platformId) {
            "youtube" -> {
                tile(canvas, s, Color.rgb(255, 0, 0)); fill(white)
                rect.set(s * 0.19f, s * 0.28f, s * 0.81f, s * 0.72f); canvas.drawRoundRect(rect, s * 0.12f, s * 0.12f, paint)
                play(canvas, s * 0.50f, s / 2, s * 0.11f, Color.rgb(255, 0, 0))
            }
            "youtube_music" -> {
                tile(canvas, s, Color.rgb(15, 15, 15)); fill(Color.rgb(255, 0, 0)); canvas.drawCircle(s / 2, s / 2, s * 0.38f, paint)
                line(white, maxOf(1f, s * 0.045f)); canvas.drawCircle(s / 2, s / 2, s * 0.22f, paint)
                play(canvas, s * 0.505f, s / 2, s * 0.09f, white)
            }
            "spotify" -> {
                tile(canvas, s, black); fill(Color.rgb(31, 214, 97)); canvas.drawCircle(s / 2, s / 2, s * 0.36f, paint)
                canvas.save(); canvas.rotate(6f, s / 2, s / 2)
                line(black, s * 0.06f); paint.strokeCap = Paint.Cap.ROUND
                for ((w, y) in listOf(0.42f to 0.40f, 0.36f to 0.51f, 0.28f to 0.61f)) {
                    path.reset(); path.moveTo(s * (0.5f - w / 2), s * y); path.quadTo(s * 0.5f, s * (y - 0.07f), s * (0.5f + w / 2), s * (y + 0.02f)); canvas.drawPath(path, paint)
                }
                canvas.restore()
            }
            "instagram" -> {
                paint.style = Paint.Style.FILL; paint.color = black
                paint.shader = LinearGradient(0f, 0f, s, s, intArrayOf(Color.rgb(175, 82, 222), Color.rgb(255, 45, 85), Color.rgb(255, 149, 0)), null, Shader.TileMode.CLAMP)
                rect.set(0f, 0f, s, s); canvas.drawRoundRect(rect, s * 0.25f, s * 0.25f, paint)
                line(white, maxOf(1f, s * 0.07f)); rect.set(s * 0.19f, s * 0.19f, s * 0.81f, s * 0.81f); canvas.drawRoundRect(rect, s * 0.19f, s * 0.19f, paint)
                line(white, maxOf(1f, s * 0.06f)); canvas.drawCircle(s / 2, s / 2, s * 0.16f, paint)
                fill(white); canvas.drawCircle(s * 0.70f, s * 0.30f, s * 0.045f, paint)
            }
            "facebook" -> {
                tile(canvas, s, Color.rgb(8, 102, 255)); canvas.save(); canvas.clipRect(0f, 0f, s, s * 0.985f)
                glyphs(canvas, s, "f", white, 0.92f, 0.06f, 0.10f); canvas.restore()
            }
            "x" -> letters(canvas, s, "\uD835\uDD4F", white, black, 0.56f)
            "threads" -> letters(canvas, s, "@", white, black, 0.66f, dy = -0.03f)
            "tiktok" -> {
                tile(canvas, s, black)
                note(canvas, s, Color.rgb(38, 245, 240), -0.025f, -0.025f); note(canvas, s, Color.rgb(255, 43, 84), 0.025f, 0.025f); note(canvas, s, white, 0f, 0f)
            }
            "linkedin" -> letters(canvas, s, "in", white, Color.rgb(10, 102, 194), 0.60f)
            "reddit" -> reddit(canvas, s)
            "pandora" -> letters(canvas, s, "P", Color.rgb(13, 140, 242), white)
            "netflix" -> letters(canvas, s, "N", Color.rgb(230, 10, 20), black)
            "amazon_prime" -> letters(canvas, s, "prime", Color.rgb(26, 168, 240), white, 0.30f)
            "hbo_max" -> letters(canvas, s, "HBO", white, black, 0.36f)
            "disney_plus" -> letters(canvas, s, "D+", white, Color.rgb(3, 74, 87), 0.48f)
            "hulu" -> letters(canvas, s, "hulu", Color.rgb(28, 232, 133), black, 0.36f)
            "paramount_plus" -> letters(canvas, s, "P+", white, Color.rgb(0, 89, 255), 0.48f)
            "peacock" -> {
                tile(canvas, s, black); glyphs(canvas, s, "P", white, 0.52f, dy = -0.08f)
                listOf(Color.rgb(255, 204, 0), Color.rgb(255, 149, 0), Color.rgb(255, 59, 48), Color.rgb(175, 82, 222), Color.rgb(0, 122, 255), Color.rgb(52, 199, 89))
                    .forEachIndexed { i, tint -> fill(tint); canvas.drawCircle(s * (0.2f + i * 0.12f), s * 0.78f, s * 0.045f, paint) }
            }
            "aha" -> letters(canvas, s, "aha", white, Color.rgb(255, 102, 0), 0.38f)
            "etv_win" -> letters(canvas, s, "ETV", white, Color.rgb(237, 28, 36), 0.36f)
            "sun_nxt" -> letters(canvas, s, "SUN", white, Color.rgb(255, 140, 13), 0.34f)
            "apple_tv" -> {
                tile(canvas, s, black); line(white, s * 0.06f); rect.set(s * 0.18f, s * 0.26f, s * 0.82f, s * 0.68f)
                canvas.drawRoundRect(rect, s * 0.08f, s * 0.08f, paint); glyphs(canvas, s, "tv", white, 0.28f, dy = -0.04f)
                fill(white); canvas.drawRect(s * 0.36f, s * 0.75f, s * 0.64f, s * 0.80f, paint)
            }
            "tubi" -> letters(canvas, s, "tubi", black, Color.rgb(255, 214, 26), 0.36f)
            "pluto_tv" -> letters(canvas, s, "P", black, Color.rgb(250, 217, 26))
            "zee5" -> letters(canvas, s, "Z5", white, Color.rgb(130, 41, 219), 0.46f)
            "amazon_music" -> { tile(canvas, s, Color.rgb(13, 26, 51)); note(canvas, s, Color.rgb(38, 217, 217), 0f, 0f) }
            "twitch" -> {
                tile(canvas, s, Color.rgb(145, 69, 255)); fill(white)
                rect.set(s * 0.22f, s * 0.24f, s * 0.78f, s * 0.66f); canvas.drawRoundRect(rect, s * 0.12f, s * 0.12f, paint)
                path.reset(); path.moveTo(s * 0.32f, s * 0.60f); path.lineTo(s * 0.32f, s * 0.80f); path.lineTo(s * 0.52f, s * 0.64f); path.close(); canvas.drawPath(path, paint)
            }
            "crunchyroll" -> letters(canvas, s, "CR", white, Color.rgb(245, 117, 33), 0.44f)
            else -> letters(canvas, s, "•", Sapphire.TEXT_SECONDARY, Sapphire.HIGHLIGHT)
        }
        canvas.restore()
    }

    /** White head with orange eyes, ears and antenna on an orange tile. */
    private fun reddit(c: Canvas, s: Float) {
        val orange = Color.rgb(255, 69, 0)
        tile(c, s, orange)
        line(Color.WHITE, s * 0.045f); paint.strokeCap = Paint.Cap.ROUND
        c.drawLine(s * 0.50f, s * 0.40f, s * 0.58f, s * 0.20f, paint)
        fill(Color.WHITE)
        c.drawCircle(s * 0.61f, s * 0.20f, s * 0.06f, paint)
        c.drawCircle(s * 0.25f, s * 0.48f, s * 0.07f, paint)
        c.drawCircle(s * 0.75f, s * 0.48f, s * 0.07f, paint)
        rect.set(s * 0.21f, s * 0.38f, s * 0.79f, s * 0.78f); c.drawOval(rect, paint)
        fill(orange)
        c.drawCircle(s * 0.39f, s * 0.55f, s * 0.05f, paint)
        c.drawCircle(s * 0.61f, s * 0.55f, s * 0.05f, paint)
        rect.set(s * 0.40f, s * 0.66f, s * 0.60f, s * 0.695f); c.drawRoundRect(rect, s * 0.02f, s * 0.02f, paint)
    }

    private companion object {
        val BLACK: Typeface = Typeface.create("sans-serif-black", Typeface.NORMAL)
    }
}
