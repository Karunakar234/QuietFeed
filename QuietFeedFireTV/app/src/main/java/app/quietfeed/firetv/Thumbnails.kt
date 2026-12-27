package app.quietfeed.firetv

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import android.util.LruCache
import android.widget.ImageView
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/** Loads video thumbnails off the main thread and keeps a few in memory. The local artwork stays if one fails. */
object Thumbnails {
    private val workers = Executors.newFixedThreadPool(2)
    private val main = Handler(Looper.getMainLooper())
    private val cache = object : LruCache<String, Bitmap>(12 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.byteCount / 1024
    }

    fun into(view: ImageView, url: String) {
        view.setTag(url)
        cache.get(url)?.let { view.setImageBitmap(it); return }
        workers.execute {
            val bitmap = try { load(url) } catch (e: Exception) { null } ?: return@execute
            main.post {
                cache.put(url, bitmap)
                if (view.tag == url) view.setImageBitmap(bitmap)
            }
        }
    }

    private fun load(url: String): Bitmap? {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = 8000
        connection.readTimeout = 8000
        return try { connection.inputStream.use { BitmapFactory.decodeStream(it) } } finally { connection.disconnect() }
    }
}
