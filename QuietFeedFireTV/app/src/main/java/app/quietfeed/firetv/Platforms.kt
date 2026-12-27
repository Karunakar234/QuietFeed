package app.quietfeed.firetv

/** PlatformCategory: the headings on All apps and Settings. */
enum class Category(val title: String, val symbol: Symbol) {
    SOCIAL("Social", Symbol.PEOPLE), VIDEO("Video", Symbol.PLAY_RECT), LIVE("Live", Symbol.LIVE),
    STREAMING("Streaming", Symbol.TV), INDIAN("Indian", Symbol.FILM), MUSIC("Music", Symbol.MUSIC), MORE("More", Symbol.GRID);

    companion object {
        fun of(id: String): Category = when (id) {
            "instagram", "facebook", "x", "reddit", "threads", "tiktok", "linkedin" -> SOCIAL
            "youtube", "tubi" -> VIDEO
            "twitch", "pluto_tv" -> LIVE
            "netflix", "amazon_prime", "hbo_max", "disney_plus", "hulu", "paramount_plus", "peacock", "apple_tv", "crunchyroll" -> STREAMING
            "aha", "etv_win", "sun_nxt", "zee5" -> INDIAN
            "youtube_music", "spotify", "pandora", "amazon_music" -> MUSIC
            else -> MORE
        }

        fun group(platforms: List<Platform>): List<Pair<Category, List<Platform>>> =
            entries.map { c -> c to platforms.filter { of(it.id) == c } }.filter { it.second.isNotEmpty() }
    }
}

/** Home's channel picker. */
enum class Channel(val title: String, val symbol: Symbol) {
    ALL("For you", Symbol.SPARKLE), WATCH("Watch", Symbol.PLAY_RECT), LISTEN("Listen", Symbol.HEADPHONES), SOCIAL("Social", Symbol.PEOPLE);

    fun includes(id: String): Boolean = this == ALL || this == when (Category.of(id)) {
        Category.MUSIC -> LISTEN
        Category.SOCIAL -> SOCIAL
        else -> WATCH
    }
}

/** What each platform is for, as on iPhone's Home cards. */
fun highlights(id: String): String = when (id) {
    "instagram" -> "Photos & videos"
    "youtube" -> "Videos & channels"
    "youtube_music" -> "Music, mixes & radio"
    "netflix", "amazon_prime" -> "Movies • Series"
    "spotify" -> "Music & podcasts"
    "reddit" -> "Communities & discussions"
    "facebook" -> "Friends & videos"
    "x" -> "Posts & news"
    "threads" -> "Conversations"
    "tiktok" -> "Short videos"
    "linkedin" -> "Jobs & network"
    "pandora", "amazon_music" -> "Music & radio"
    "hbo_max" -> "HBO • Max Originals"
    "disney_plus" -> "Disney • Marvel"
    "hulu" -> "Shows • Movies"
    "paramount_plus" -> "Movies • Live TV"
    "peacock" -> "Shows • Sports"
    "aha" -> "Telugu • Tamil"
    "etv_win" -> "Telugu movies • Shows"
    "sun_nxt" -> "South Indian • Live TV"
    "zee5" -> "Movies • Shows"
    "apple_tv" -> "Movies • Originals"
    "tubi" -> "Free movies • TV"
    "pluto_tv" -> "Free live TV"
    "twitch" -> "Live streams"
    "crunchyroll" -> "Anime"
    else -> ""
}

/** FilterPresetKind and FilterPresetLogic. */
enum class Preset(val title: String, val detail: String) {
    MINIMAL("Minimal", "Hide short-form feeds while leaving most provider content unchanged."),
    BALANCED("Balanced", "Restore QuietFeed’s tested defaults for each supported provider."),
    DISTRACTION_FREE("Distraction Free", "Enable every bundled content-control rule for enabled providers.");

    fun values(toggles: List<RuleToggle>): Map<String, Boolean> = toggles.associate {
        it.key to when (this) {
            MINIMAL -> it.key == "hide_shorts" || it.key == "hide_reels"
            BALANCED -> it.defaultOn
            DISTRACTION_FREE -> true
        }
    }
}
