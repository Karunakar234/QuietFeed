package app.quietfeed.firetv

import android.app.Activity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import android.widget.EditText
import android.widget.HorizontalScrollView
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Before
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

/** Local emulator checks: no provider logins or network playback required. */
@RunWith(AndroidJUnit4::class)
class RemoteNavigationTest {
    private val instrumentation get() = InstrumentationRegistry.getInstrumentation()
    private val context get() = instrumentation.targetContext
    private lateinit var original: Map<String, *>
    private val rawPrefs get() = context.getSharedPreferences("quietfeed", 0)

    @Before fun seed() {
        original = rawPrefs.all.toMap()
        rawPrefs.edit().clear().commit()
        Prefs(context).apply {
            didOnboard = true
            setEnabled("youtube", true)
            setEnabled("instagram", true)
            setFavorite("youtube", true)
        }
    }

    @After fun restore() {
        val editor = rawPrefs.edit().clear()
        original.forEach { (key, value) ->
            when (value) {
                is String -> editor.putString(key, value)
                is Boolean -> editor.putBoolean(key, value)
                is Int -> editor.putInt(key, value)
                is Long -> editor.putLong(key, value)
                is Float -> editor.putFloat(key, value)
                is Set<*> -> editor.putStringSet(key, value.filterIsInstance<String>().toSet())
            }
        }
        editor.commit()
    }

    private fun descendants(root: View): Sequence<View> = sequence {
        yield(root)
        if (root is ViewGroup) for (i in 0 until root.childCount) yieldAll(descendants(root.getChildAt(i)))
    }
    private fun root(activity: Activity): View = activity.window.decorView
    private fun label(root: View, value: String): TextView =
        descendants(root).filterIsInstance<TextView>().first { it.text.toString() == value }
    private fun action(view: View): View {
        var current = view
        while (!current.isClickable && current.parent is View) current = current.parent as View
        assertTrue(current.isClickable)
        return current
    }
    private fun key(code: Int) {
        instrumentation.sendKeyDownUpSync(code)
        instrumentation.waitForIdleSync()
    }

    @Test fun tabsHaveExplicitRemoteLinks() {
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            instrumentation.waitForIdleSync()
            scenario.onActivity { activity ->
                val home = label(root(activity), "Home")
                val filters = label(root(activity), "Filters")
                assertEquals(filters.id, home.nextFocusRightId)
                assertEquals(home.id, filters.nextFocusLeftId)
                assertTrue(home.requestFocus())
            }
            key(KeyEvent.KEYCODE_DPAD_RIGHT)
            scenario.onActivity { activity -> assertEquals("Filters", (activity.currentFocus as TextView).text.toString()) }
        }
    }

    @Test fun shelfCardsHaveBoundariesAndSelectionDetails() {
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            var firstId = View.NO_ID
            var lastId = View.NO_ID
            instrumentation.waitForIdleSync()
            scenario.onActivity { activity ->
                val shelves = descendants(root(activity)).filterIsInstance<HorizontalScrollView>().toList()
                assertTrue(shelves.size >= 2)
                val cards = descendants(shelves.last()).filter { it.isClickable && it.isFocusable && it.contentDescription != null }.toList()
                assertEquals(2, cards.size)
                assertEquals(cards.first().id, cards.first().nextFocusLeftId)
                assertEquals(cards.last().id, cards.first().nextFocusRightId)
                assertEquals(cards.last().id, cards.last().nextFocusRightId)
                firstId = cards.first().id
                lastId = cards.last().id
                assertTrue("First shelf card accepts focus", cards.first().requestFocus())
            }
            key(KeyEvent.KEYCODE_DPAD_RIGHT)
            scenario.onActivity { activity ->
                assertEquals("Right moves to the next shelf card", lastId, activity.currentFocus?.id)
                val selected = activity.currentFocus!!.contentDescription.toString().substringBefore(",")
                val heading = descendants(root(activity)).filterIsInstance<TextView>().first { it.tag == "home-selected-title" }
                assertEquals("Selected app panel updates", selected, heading.text.toString())
            }
            key(KeyEvent.KEYCODE_DPAD_RIGHT)
            scenario.onActivity { activity -> assertEquals("Right edge stays on the shelf", lastId, activity.currentFocus?.id) }
            key(KeyEvent.KEYCODE_DPAD_LEFT)
            scenario.onActivity { activity -> assertEquals("Left returns to first card", firstId, activity.currentFocus?.id) }
            key(KeyEvent.KEYCODE_DPAD_LEFT)
            scenario.onActivity { activity -> assertEquals("Left edge stays on the shelf", firstId, activity.currentFocus?.id) }
        }
    }

    @Test fun settingsBackRestoresCategorySelection() {
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            scenario.onActivity { activity -> label(root(activity), "Settings").performClick() }
            instrumentation.waitForIdleSync()
            scenario.onActivity { activity -> action(label(root(activity), "Favorites")).performClick() }
            instrumentation.waitForIdleSync()
            key(KeyEvent.KEYCODE_BACK)
            scenario.onActivity { activity ->
                assertTrue(descendants(activity.currentFocus!!).filterIsInstance<TextView>().any { it.text.toString() == "Favorites" })
            }
            key(KeyEvent.KEYCODE_BACK)
            scenario.onActivity { activity -> assertNotNull(label(root(activity), "Your apps")) }
        }
    }

    @Test fun onboardingSkipAndRecreatePreserveChoices() {
        Prefs(context).resetAll()
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            scenario.onActivity { activity -> label(root(activity), "Get started").performClick() }
            instrumentation.waitForIdleSync()
            scenario.onActivity { activity ->
                assertFalse(label(root(activity), "Continue").isEnabled)
                label(root(activity), "Select all").performClick()
            }
            scenario.recreate()
            instrumentation.waitForIdleSync()
            scenario.onActivity { activity ->
                assertTrue(label(root(activity), "Continue").isEnabled)
                label(root(activity), "Skip for now").performClick()
                assertNotNull(label(root(activity), "Choose apps"))
                assertTrue(Prefs(context).didOnboard)
            }
        }
    }

    @Test fun keyboardEditsAndSubmitsLocalText() {
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            var result: String? = null
            scenario.onActivity { activity ->
                val dialog = RemoteSearchKeyboard(activity, "", emptyList(), emptyList()) { result = it }.show()
                val view = dialog.window!!.decorView
                val input = descendants(view).filterIsInstance<EditText>().first()
                label(view, "A").performClick()
                label(view, "B").performClick()
                label(view, "Delete").performClick()
                label(view, "C").performClick()
                assertEquals("AC", input.text.toString())
                label(view, "Search").performClick()
                assertEquals("AC", result)
            }
        }
    }
}
