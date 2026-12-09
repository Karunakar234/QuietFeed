package app.quietfeed.firetv

import org.junit.Assert.*
import org.junit.Test

class MiniPlayerLayoutTest {
    @Test fun fullHd() { assertEquals(672 to 378, MiniPlayerLayout.fit(1920, 1080, 24)) }
    @Test fun narrowHeight() { assertEquals(177 to 99, MiniPlayerLayout.fit(1920, 148, 24)) }
    @Test fun invalidBounds() {
        assertNull(MiniPlayerLayout.fit(0, 1080, 24))
        assertNull(MiniPlayerLayout.fit(40, 40, 24))
        assertNull(MiniPlayerLayout.fit(1920, 1080, -1))
    }
}
