package app.quietfeed.firetv
import org.junit.Assert.*
import org.junit.Test
class LocalSearchTest {
    @Test fun normalized() { assertEquals("video", LocalSearch.normalize(" video ")) }
    @Test fun invalid() { assertNull(LocalSearch.normalize(" ")); assertNull(LocalSearch.normalize("x".repeat(201))); assertNull(LocalSearch.normalize("a\nb")) }
    @Test fun matchesAcrossFields() { assertTrue(LocalSearch.matches("music evening", "Evening playlist", "Music")); assertFalse(LocalSearch.matches("music missing", "Music")) }
}
