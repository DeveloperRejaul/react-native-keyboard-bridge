package com.reactnativecustomkeyboard

import android.util.Log
import com.facebook.react.ReactPackage

/**
 * The consuming app's keyboard configuration, compiled in from the `keyboard` object of its
 * `app.json` (see this module's build.gradle and docs/api.md).
 */
internal object KeyboardConfig {
  private const val TAG = "KeyboardBridge"
  private val DEFAULT_PACKAGES =
      listOf(
          "com.swmansion.worklets.WorkletsPackage",
          "com.swmansion.reanimated.ReanimatedPackage",
          "com.horcrux.svg.SvgPackage",
      )

  /** The name the app registered its keyboard under with `AppRegistry.registerComponent`. */
  const val COMPONENT_NAME: String = BuildConfig.KEYBOARD_NAME

  /** Window height (dp) used until JS calls `setKeyboardHeight`; 0 = size to content. */
  const val INITIAL_WINDOW_HEIGHT_DP: Int = BuildConfig.INITIAL_WINDOW_HEIGHT_DP

  /** Visible height (dp) used until JS calls `setKeyboardHeight`; 0 = the whole window. */
  const val INITIAL_VISIBLE_HEIGHT_DP: Int = BuildConfig.INITIAL_VISIBLE_HEIGHT_DP

  /**
   * Native packages available to the keyboard's own ReactHost, which autolinking does not reach.
   * Common UI libraries are picked up when the app ships them; others are listed by the app.
   * Loaded by reflection so this library depends on none of them.
   */
  fun reactPackages(): List<ReactPackage> {
    val configured = BuildConfig.KEYBOARD_REACT_PACKAGES.split(',').filter(String::isNotBlank)
    return (DEFAULT_PACKAGES + configured).distinct().mapNotNull { name ->
      try {
        Class.forName(name).getDeclaredConstructor().newInstance() as ReactPackage
      } catch (e: ReflectiveOperationException) {
        // A default package that is absent simply isn't installed; anything else is a mistake.
        if (e !is ClassNotFoundException || name in configured) {
          Log.e(TAG, "Could not load keyboard ReactPackage $name", e)
        }
        null
      }
    }
  }
}
