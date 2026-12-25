package com.reactnativecustomkeyboard

import android.content.Context
import android.content.SharedPreferences
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.modules.core.DeviceEventManagerModule

/**
 * Small key/value store shared by the host app and the keyboard (both run in the app's process,
 * each with its own ReactHost). Writes go to SharedPreferences; every write is pushed live to
 * each attached React context as an `onSharedItemChanged` event ({ key, value }).
 */
internal class SharedStore(private val context: ReactApplicationContext) {

  private val prefs: SharedPreferences =
      context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

  // Held strongly: SharedPreferences keeps only weak references to its listeners.
  private val listener =
      SharedPreferences.OnSharedPreferenceChangeListener { p, key ->
        if (key == null || !context.hasActiveReactInstance()) return@OnSharedPreferenceChangeListener
        val map = Arguments.createMap()
        map.putString("key", key)
        map.putString("value", p.getString(key, null))
        context
            .getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
            .emit("onSharedItemChanged", map)
      }

  init {
    prefs.registerOnSharedPreferenceChangeListener(listener)
  }

  fun get(key: String): String? = prefs.getString(key, null)

  fun set(key: String, value: String?) {
    // commit(), not apply(): listeners in other contexts read the value right away.
    if (value == null) prefs.edit().remove(key).commit() else prefs.edit().putString(key, value).commit()
  }

  fun release() {
    prefs.unregisterOnSharedPreferenceChangeListener(listener)
  }

  companion object {
    const val PREFS_NAME = "react_native_keyboard_bridge_shared"
  }
}
