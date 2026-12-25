package com.reactnativecustomkeyboard

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONException

/**
 * Records text copied while the keyboard is open into [SharedStore], newest first, as a JSON
 * string array. Off until enabled from JS. Never records from password fields, or clips the
 * source app marked sensitive (password managers do this).
 */
internal class ClipboardHistory(
    private val clipboard: ClipboardManager,
    private val store: SharedStore,
    private val canRecord: () -> Boolean,
) {
  private var enabled = false
  @Volatile private var storageKey = ""
  @Volatile private var maxItems = 0
  private val listener = ClipboardManager.OnPrimaryClipChangedListener { record() }

  @Synchronized
  fun enable(storageKey: String, maxItems: Int) {
    this.storageKey = storageKey
    this.maxItems = maxItems.coerceAtLeast(1)
    if (!enabled) clipboard.addPrimaryClipChangedListener(listener)
    enabled = true
  }

  @Synchronized
  fun disable() {
    if (enabled) clipboard.removePrimaryClipChangedListener(listener)
    enabled = false
  }

  private fun record() {
    if (!canRecord()) return
    val text = clipboard.primaryClip?.plainText() ?: return
    val history =
        try {
          JSONArray(store.get(storageKey) ?: "[]")
        } catch (e: JSONException) {
          Log.e("KeyboardBridge", "Clipboard history was unreadable; starting over", e)
          JSONArray()
        }
    val next = JSONArray().put(text)
    for (i in 0 until history.length()) {
      if (next.length() >= maxItems) break
      val item = history.optString(i)
      if (item.isNotBlank() && item != text) next.put(item)
    }
    store.set(storageKey, next.toString())
  }
}

/** The clip's text, or null when it is empty, not text, or marked sensitive. */
internal fun ClipData.plainText(): String? {
  if (itemCount == 0 || isSensitive()) return null
  return getItemAt(0).text?.toString()?.takeIf(String::isNotBlank)
}

private fun ClipData.isSensitive(): Boolean {
  if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false
  // The constant is API 33+, but apps set the same key on older versions too.
  val key =
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) ClipDescription.EXTRA_IS_SENSITIVE
      else "android.content.extra.IS_SENSITIVE"
  return description?.extras?.getBoolean(key, false) ?: false
}
