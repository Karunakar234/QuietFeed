package app.quietfeed.firetv

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast

/** How a platform runs on Fire TV. */
sealed interface Experience {
    /**
     * Filtered inside QuietFeed.
     *
     * [tvInterface]: load YouTube's own TV interface (youtube.com/tv) from [startUrl]. It is the
     * interface YouTube's TV apps use, so it is driven by the remote exactly like the app: QuietFeed
     * passes the keys straight through. Otherwise the site is driven with TvNav.js's highlight.
     */
    data class InApp(val startUrl: String? = null, val tvInterface: Boolean = false) : Experience

    /**
     * Opens the platform's own Fire TV app, as the Apple TV version does. Their websites use DRM
     * players that refuse to run in an embedded view on Android, so filtering isn't possible.
     *
     * [packages]: the names the Fire TV app has shipped under, tried in order. When none is installed
     * QuietFeed looks for an installed app with the platform's own name, then opens the Appstore.
     */
    data class NativeApp(val packages: List<String>) : Experience {
        constructor(vararg names: String) : this(names.toList())
    }

    companion object {
        const val HIDE_SHORTS = "hide_shorts"
        private val AD_KEYS = setOf("skip_ads", "hide_ads")

        /**
         * In YouTube's TV interface the engine runs only its ad skipping: the shared layout rules
         * describe the mobile site, and Shorts are removed from the data by YtTv.js instead.
         */
        fun isTvInterfaceRule(rule: FilterRule): Boolean = rule.key in AD_KEYS

        /** The filter switches that do something on Fire TV for this platform. */
        fun visibleToggles(platformId: String, toggles: List<RuleToggle>): List<RuleToggle> {
            val experience = of(platformId)
            return if (experience is InApp && experience.tvInterface) {
                toggles.filter { it.key in AD_KEYS || it.key == HIDE_SHORTS }
            } else {
                toggles
            }
        }

        fun of(platformId: String): Experience = when (platformId) {
            "netflix" -> NativeApp("com.netflix.ninja")
            "amazon_prime" -> NativeApp("com.amazon.avod")
            "spotify" -> NativeApp("com.spotify.tv.android")
            "hbo_max" -> NativeApp("com.wbd.stream", "com.hbo.hbonow")
            "disney_plus" -> NativeApp("com.disney.disneyplus")
            "hulu" -> NativeApp("com.hulu.plus", "com.hulu.livingroomplus")
            "paramount_plus" -> NativeApp("com.cbs.ott", "com.cbs.app")
            "peacock" -> NativeApp("com.peacock.peacockfiretv", "com.peacocktv.peacockandroid")
            "apple_tv" -> NativeApp("com.apple.atve.amazon.appletv")
            "crunchyroll" -> NativeApp("com.crunchyroll.crunchyroid")
            "tubi" -> NativeApp("com.tubitv.ott", "com.tubitv")
            "pluto_tv" -> NativeApp("tv.pluto.android")
            "twitch" -> NativeApp("tv.twitch.android.viewer", "tv.twitch.android.app")
            "zee5" -> NativeApp("com.graymatrix.did")
            "sun_nxt" -> NativeApp("com.suntv.sunnxt")
            "aha" -> NativeApp("ahaflix.tv")
            "etv_win" -> NativeApp("com.etvwin.mobile")
            "pandora" -> NativeApp("com.pandora.android.atv", "com.pandora.android")
            "amazon_music" -> NativeApp("com.amazon.bueller.music", "com.amazon.mp3")
            // On Fire TV, YouTube Music lives inside YouTube's TV interface (there's no separate TV app).
            "youtube", "youtube_music" -> InApp(startUrl = "https://www.youtube.com/tv", tvInterface = true)
            else -> InApp()
        }
    }
}

object NativeApps {
    /** Opens the installed app, or its Appstore page when it isn't installed. */
    fun open(context: Context, platform: Platform, app: Experience.NativeApp) {
        val launch = installed(context, platform, app)
        if (launch != null) {
            try {
                context.startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            } catch (e: ActivityNotFoundException) {
                // Removed a moment ago: fall through to the Appstore.
            }
        }
        // A search by name, because a wrong package would open an empty Appstore page.
        val pages = listOf("amzn://apps/android?s=" + Uri.encode(platform.name), "amzn://apps/android?p=" + app.packages.first())
        for (page in pages) {
            try {
                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(page)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                Toast.makeText(context, "Install ${platform.name}, then open it from QuietFeed.", Toast.LENGTH_LONG).show()
                return
            } catch (e: ActivityNotFoundException) {
                continue
            }
        }
        Toast.makeText(context, "Install ${platform.name} from the Appstore, then try again.", Toast.LENGTH_LONG).show()
    }

    private fun installed(context: Context, platform: Platform, app: Experience.NativeApp): Intent? {
        val pm = context.packageManager
        for (name in app.packages) {
            (pm.getLeanbackLaunchIntentForPackage(name) ?: pm.getLaunchIntentForPackage(name))?.let { return it }
        }
        val wanted = simple(platform.name)
        for (category in listOf(Intent.CATEGORY_LEANBACK_LAUNCHER, Intent.CATEGORY_LAUNCHER)) {
            val match = pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(category), 0)
                .firstOrNull { simple(it.loadLabel(pm).toString()) == wanted } ?: continue
            return Intent(Intent.ACTION_MAIN).addCategory(category).setClassName(match.activityInfo.packageName, match.activityInfo.name)
        }
        return null
    }

    /** "ZEE5", "Zee 5" and "Sun NXT", "SunNxt" are the same app. */
    private fun simple(name: String) = name.lowercase().filter { it.isLetterOrDigit() || it == '+' }
}
