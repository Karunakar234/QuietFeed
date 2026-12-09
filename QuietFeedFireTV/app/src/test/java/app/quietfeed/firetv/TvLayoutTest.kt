package app.quietfeed.firetv

import org.junit.Assert.assertEquals
import org.junit.Test

class TvLayoutTest {
    @Test fun shelfWidthsBounded() {
        assertEquals(132, TvLayout.shelfCardWidth(320))
        assertEquals(186, TvLayout.shelfCardWidth(720))
        assertEquals(280, TvLayout.shelfCardWidth(1920))
    }

    @Test fun compact() { assertEquals(2, TvLayout.columns(480)); assertEquals(2, TvLayout.columns(719)) }
    @Test fun standard() { assertEquals(3, TvLayout.columns(720)); assertEquals(3, TvLayout.columns(1099)) }
    @Test fun wide() { assertEquals(4, TvLayout.columns(1100)); assertEquals(4, TvLayout.columns(1920)) }
}
