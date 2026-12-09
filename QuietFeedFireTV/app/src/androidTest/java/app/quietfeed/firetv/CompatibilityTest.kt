package app.quietfeed.firetv

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import android.net.Uri

@RunWith(AndroidJUnit4::class)
class CompatibilityTest {
    private val context get() = InstrumentationRegistry.getInstrumentation().targetContext
    @Test fun registryLoadsAndHasUniqueIds() {
        val platforms = RuleStore.get(context).platforms
        assertTrue(platforms.size >= 22)
        assertEquals(platforms.size, platforms.map { it.id }.distinct().size)
    }
    @Test fun canonicalLinksStripTracking() {
        assertEquals("https://www.youtube.com/tv#/watch?v=abcdefghijk",
            SavedLink.canonical("youtube", "https://www.youtube.com/watch?v=abcdefghijk&token=private"))
        assertEquals("https://www.instagram.com/p/abc/",
            SavedLink.canonical("instagram", "https://www.instagram.com/p/abc/?tracking=1"))
    }
    @Test fun unsafeLinksRejected() {
        assertNull(SavedLink.canonical("youtube", "http://www.youtube.com/watch?v=abcdefghijk"))
        assertNull(SavedLink.canonical("youtube", "https://youtube.com.evil.test/watch?v=abcdefghijk"))
        assertNull(SavedLink.canonical("youtube", "https://user@youtube.com/watch?v=abcdefghijk"))
    }
    @Test fun guardRejectsInsecureNavigation() {
        val platform = requireNotNull(RuleStore.get(context).platform("youtube"))
        val guard = NavigationGuard(platform, emptyList())
        assertEquals(NavigationGuard.Decision.Cancel, guard.decide(Uri.parse("http://youtube.com/"), true))
        assertEquals(NavigationGuard.Decision.Cancel, guard.decide(Uri.parse("data:text/html,hello"), true))
        assertFalse(guard.isTrustedMessageOrigin("youtube.com.evil.test", true))
        assertFalse(guard.isTrustedMessageOrigin("youtube.com", false))
    }
    @Test fun allProvidersHaveCapabilityLabels() {
        val platforms = RuleStore.get(context).platforms
        assertEquals(8, platforms.count { Experience.of(it.id) is Experience.NativeApp })
        assertEquals(11, platforms.count { Experience.compatibilityLabel(it.id) == "Experimental web" })
        assertTrue(platforms.all { Experience.compatibilityLabel(it.id).isNotBlank() })
    }
    @Test fun externalProvidersExposeNoFilters() {
        assertTrue(Experience.visibleToggles("amazon_prime", RuleStore.get(context).toggles("amazon_prime")).isEmpty())
    }
}
