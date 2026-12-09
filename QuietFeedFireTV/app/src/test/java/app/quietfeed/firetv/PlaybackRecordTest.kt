package app.quietfeed.firetv

import org.junit.Assert.*
import org.junit.Test

class PlaybackRecordTest {
    private fun record(p: Double?, d: Double?) = PlaybackRecord("youtube", "", "", p, d, 0)
    @Test fun knownProgress() { assertEquals(25, record(25.0, 100.0).percent) }
    @Test fun capsAtCompletion() { assertEquals(100, record(110.0, 100.0).percent) }
    @Test fun unknownProgress() { assertNull(record(null, 100.0).percent); assertNull(record(1.0, null).percent) }
    @Test fun recordedTimestamp() {
        assertEquals("1:01:01", record(3661.0, 4000.0).recordedTimeLabel)
        assertNull(record(null, 100.0).recordedTimeLabel)
        assertNull(record(Double.NaN, 100.0).recordedTimeLabel)
        assertNull(record(-1.0, 100.0).recordedTimeLabel)
    }
    @Test fun invalidProgress() {
        assertNull(record(Double.NaN, 100.0).percent)
        assertNull(record(1.0, Double.POSITIVE_INFINITY).percent)
        assertNull(record(-1.0, 100.0).percent)
        assertNull(record(1.0, 0.0).percent)
    }
}
