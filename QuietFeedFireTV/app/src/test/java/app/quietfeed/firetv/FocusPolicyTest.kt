package app.quietfeed.firetv

import org.junit.Assert.*
import org.junit.Test

class FocusPolicyTest {
    @Test fun selectedPlatformBlocked() { assertTrue(FocusPolicy.focusBlocked(true, true, 1)) }
    @Test fun exceptionsAndExpiry() {
        assertFalse(FocusPolicy.focusBlocked(true, false, 100))
        assertFalse(FocusPolicy.focusBlocked(false, true, 100))
        assertFalse(FocusPolicy.focusBlocked(true, true, 0))
    }
    @Test fun launchLimit() {
        assertFalse(FocusPolicy.limitReached(0, 100))
        assertFalse(FocusPolicy.limitReached(3, 2))
        assertTrue(FocusPolicy.limitReached(3, 3))
        assertTrue(FocusPolicy.limitReached(3, 4))
    }
}
