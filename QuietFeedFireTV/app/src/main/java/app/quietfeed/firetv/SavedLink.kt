package app.quietfeed.firetv

import android.net.Uri

data class SavedLink(val platformId: String, val url: String, val title: String, val collection: String = "Watch Later") {
    companion object {
        // Persist only known public media identifiers, never arbitrary session URLs or query strings.
        fun canonical(platformId: String, raw: String): String? {
            if (raw.length > 4096) return null
            val u = Uri.parse(raw)
            if (u.scheme != "https" || u.userInfo != null || u.port != -1) return null
            val host = u.host?.lowercase() ?: return null
            if (platformId in listOf("youtube", "youtube_music") && host in listOf("www.youtube.com", "m.youtube.com", "youtube.com")) {
                val id = when {
                    u.path == "/watch" -> u.getQueryParameter("v")
                    u.path == "/tv" || u.path == "/tv/" -> Regex("^/?watch\\?v=([A-Za-z0-9_-]{11})(?:&.*)?$").matchEntire(u.fragment.orEmpty())?.groupValues?.get(1)
                    else -> null
                } ?: return null
                if (!Regex("[A-Za-z0-9_-]{11}").matches(id)) return null
                return "https://www.youtube.com/tv#/watch?v=$id"
            }
            if (platformId == "instagram" && host in listOf("instagram.com", "www.instagram.com")) {
                val match = Regex("^/(p|reel)/([A-Za-z0-9_-]{1,64})/?$").matchEntire(u.path.orEmpty()) ?: return null
                return "https://www.instagram.com/${match.groupValues[1]}/${match.groupValues[2]}/"
            }
            return null
        }
    }
}
