package app.quietfeed.firetv

import android.app.AlertDialog
import android.content.Context
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.ScrollView

/** Remote-operated local search; provider credentials and online queries never enter this UI. */
class RemoteSearchKeyboard(
    private val context: Context,
    private val initial: String,
    private val recent: List<String>,
    private val platforms: List<String>,
    private val onSearch: (String) -> Unit
) {
    fun show() = with(context) {
        val input = EditText(this).apply {
            setSingleLine(true)
            hint = "App, saved title or collection"
            setText(initial.take(200))
            setSelection(text.length)
            setTextSize(23f)
            filters = arrayOf(android.text.InputFilter.LengthFilter(200))
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            showSoftInputOnFocus = false
        }
        val content = vertical(10) {
            setPadding(dp(16), dp(12), dp(16), dp(12))
        }
        val scroll = ScrollView(this).apply { addView(content); isFillViewport = true }
        val dialog = AlertDialog.Builder(this).setTitle("Search QuietFeed")
            .setView(scroll).setNegativeButton("Close", null).create()
        fun submit(value: String = input.text.toString()) {
            val valid = LocalSearch.normalize(value)
            if (valid == null) { input.error = "Enter a search"; return }
            dialog.dismiss()
            onSearch(valid)
        }
        fun append(value: String) {
            val start = input.selectionStart.coerceIn(0, input.length())
            val end = input.selectionEnd.coerceIn(0, input.length())
            val lo = minOf(start, end)
            val hi = maxOf(start, end)
            if (input.length() - (hi - lo) + value.length <= 200) {
                input.text.replace(lo, hi, value)
                input.setSelection(lo + value.length)
            }
        }
        fun erase() {
            val start = input.selectionStart.coerceIn(0, input.length())
            val end = input.selectionEnd.coerceIn(0, input.length())
            if (start != end) input.text.delete(minOf(start, end), maxOf(start, end))
            else if (start > 0) {
                val previous = Character.offsetByCodePoints(input.text, start, -1)
                input.text.delete(previous, start)
                input.setSelection(previous)
            }
        }
        input.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_SEARCH) { submit(); true } else false
        }
        content.add(input)
        val rows = listOf("ABCDEF", "GHIJKL", "MNOPQR", "STUVWX", "YZ0123", "456789")
        var first: View? = null
        rows.forEach { letters ->
            val keys = letters.map { char ->
                pillButton(char.toString()) { append(char.toString()) }.apply { minimumHeight = dp(48) }
            }
            if (first == null) first = keys.first()
            content.add(horizontal(6) {
                keys.forEach { add(it, 0, wrap(), 1f) }
            })
            keys.forEachIndexed { index, key ->
                key.nextFocusLeftId = keys.getOrNull(index - 1)?.id ?: key.id
                key.nextFocusRightId = keys.getOrNull(index + 1)?.id ?: key.id
            }
        }
        content.add(horizontal(6) {
            add(pillButton("Space") { append(" ") }, 0, wrap(), 1f)
            add(pillButton("Delete") { erase() }, 0, wrap(), 1f)
            add(pillButton("Clear") { input.text.clear() }, 0, wrap(), 1f)
        })
        content.add(horizontal(6) {
            add(pillButton("Search", primary = true) { submit() }, 0, wrap(), 1f)
            add(pillButton("System keyboard") {
                input.showSoftInputOnFocus = true
                input.requestFocus()
                (getSystemService(Context.INPUT_METHOD_SERVICE) as? android.view.inputmethod.InputMethodManager)
                    ?.showSoftInput(input, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT)
            }, 0, wrap(), 1f)
        })
        fun suggestions(label: String, values: List<String>) {
            if (values.isEmpty()) return
            content.add(text(label, 20f, Ui.TEXT_MUTED, bold = true))
            values.distinct().take(10).forEach { value ->
                content.add(pillButton(value) { submit(value) }.apply {
                    maxLines = 2
                    gravity = Gravity.CENTER_VERTICAL
                })
            }
        }
        suggestions("Recent searches", recent)
        suggestions("Quick app search", platforms)
        dialog.setOnShowListener {
            dialog.window?.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN)
            first?.requestFocus()
        }
        dialog.show()
        dialog
    }
}
