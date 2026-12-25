package com.reactnativecustomkeyboard

import android.content.Context
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.provider.Settings

/** Calls [onChange] whenever the user enables/disables or switches input methods. */
internal class KeyboardStateObserver(private val context: Context, private val onChange: () -> Unit) {
  private var registered = false
  private val observer =
      object : ContentObserver(Handler(Looper.getMainLooper())) {
        override fun onChange(selfChange: Boolean) = this@KeyboardStateObserver.onChange()
      }

  @Synchronized
  fun start() {
    if (registered) return
    registered = true
    for (key in listOf(Settings.Secure.ENABLED_INPUT_METHODS, Settings.Secure.DEFAULT_INPUT_METHOD)) {
      context.contentResolver.registerContentObserver(Settings.Secure.getUriFor(key), false, observer)
    }
  }

  @Synchronized
  fun stop() {
    if (registered) context.contentResolver.unregisterContentObserver(observer)
    registered = false
  }
}
