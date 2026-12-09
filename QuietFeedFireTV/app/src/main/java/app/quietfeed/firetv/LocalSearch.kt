package app.quietfeed.firetv

/** Local-only search; no provider requests or inferred search endpoints. */
object LocalSearch {
    fun normalize(raw: String): String? = raw.trim().takeIf { it.isNotEmpty() && it.length <= 200 && it.none { c -> c.isISOControl() } }
    fun matches(query: String, vararg fields: String): Boolean {
        val valid = normalize(query) ?: return false
        val words = valid.split(Regex("\\s+"))
        return words.all { word -> fields.any { it.contains(word, ignoreCase = true) } }
    }
}
