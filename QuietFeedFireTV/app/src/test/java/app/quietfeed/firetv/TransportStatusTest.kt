package app.quietfeed.firetv

import org.junit.Assert.*
import org.junit.Test

class TransportStatusTest {
    @Test fun knownDuration() { assertEquals(TransportStatus("1:00 / 2:00", 500, true), TransportStatus.from(60.0, 120.0)) }
    @Test fun unknownDuration() { assertEquals(TransportStatus("0:30 / —", 0, false), TransportStatus.from(30.0, Double.NaN)) }
    @Test fun invalidPosition() { assertEquals(TransportStatus("— / 2:00", 0, false), TransportStatus.from(-1.0, 120.0)) }
    @Test fun clampAndHours() { assertEquals(TransportStatus("2:00:00 / 1:00:00", 1000, true), TransportStatus.from(7200.0, 3600.0)) }
}
