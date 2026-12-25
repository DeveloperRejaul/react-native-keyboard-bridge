package com.reactnativecustomkeyboard

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.view.inputmethod.InputMethodManager
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableArray
import com.facebook.react.modules.core.DeviceEventManagerModule
import java.io.IOException

/**
 * Runs in the *host app's own* ReactHost (registered via `MainApplication`'s `PackageList`) —
 * unlike [KeyboardBridgeModule], which only exists inside [CustomKeyboardService]'s isolated
 * IME process. Lets a host app build its own "Enable keyboard"/"Switch keyboard" onboarding UI
 * instead of just telling the user to find it in system settings themselves.
 */
class KeyboardSettingsModule(reactContext: ReactApplicationContext) :
    ReactContextBaseJavaModule(reactContext) {

  override fun getName() = "KeyboardSettings"

  private fun componentName() =
      ComponentName(reactApplicationContext, CustomKeyboardService::class.java).flattenToShortString()

  /** Opens system Settings > Languages & input > On-screen keyboard, where the user turns this
   * keyboard's toggle on (required once, the same way Gboard/any 3rd-party keyboard is enabled —
   * an app cannot enable an IME for the user, only link to where they do it themselves). */
  @ReactMethod
  fun openInputMethodSettings() {
    val intent = Intent(Settings.ACTION_INPUT_METHOD_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    reactApplicationContext.startActivity(intent)
  }

  /** Opens the system's "choose input method" chooser (the same dialog long-pressing the
   * space bar/globe key opens) so the user can switch to this keyboard — only works once it's
   * already enabled via [openInputMethodSettings]. */
  @ReactMethod
  fun showInputMethodPicker() {
    val imm =
        reactApplicationContext.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
    imm?.showInputMethodPicker()
  }

  /** Resolves whether this keyboard is turned on in system settings (not necessarily the one
   * currently typing with — see [isKeyboardSelected]). Use this to decide whether an onboarding
   * screen should still show an "Enable keyboard" step.
   *
   * Deliberately uses [InputMethodManager.getEnabledInputMethodList] rather than reading the
   * `enabled_input_methods` `Settings.Secure` key directly — Android 14+ (targetSdk 34+) makes
   * that key a "restricted setting", throwing a `SecurityException` for apps targeting it. This
   * public API reads the same information without that restriction. */
  @ReactMethod
  fun isKeyboardEnabled(promise: Promise) {
    promise.resolve(isEnabled())
  }

  /** Resolves whether this keyboard is the user's *currently active* default input method.
   * `default_input_method` isn't (currently) one of Android's restricted settings keys, but this
   * still resolves `false` instead of rejecting if a future OS version restricts it too. */
  @ReactMethod
  fun isKeyboardSelected(promise: Promise) {
    promise.resolve(isSelected())
  }

  private fun isEnabled(): Boolean {
    val imm =
        reactApplicationContext.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
    return imm?.enabledInputMethodList?.any { it.component.flattenToShortString() == componentName() }
        ?: false
  }

  private fun isSelected(): Boolean =
      try {
        Settings.Secure.getString(
            reactApplicationContext.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD) == componentName()
      } catch (e: SecurityException) {
        false
      }

  /** Required by RN's `NativeEventEmitter`; nothing to do per listener. */
  @ReactMethod
  fun addListener(eventName: String) {}

  @ReactMethod
  fun removeListeners(count: Int) {}

  // -- Enabled/selected events --------------------------------------------------------------

  private val stateObserver = KeyboardStateObserver(reactContext, ::emitKeyboardState)

  private fun emitKeyboardState() {
    if (!reactApplicationContext.hasActiveReactInstance()) return
    val map = Arguments.createMap()
    map.putBoolean("isEnabled", isEnabled())
    map.putBoolean("isSelected", isSelected())
    reactApplicationContext
        .getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
        .emit("onKeyboardStateChanged", map)
  }

  @ReactMethod
  fun startKeyboardStateUpdates() {
    stateObserver.start()
  }

  @ReactMethod
  fun stopKeyboardStateUpdates() {
    stateObserver.stop()
  }

  // -- Images -------------------------------------------------------------------------------

  @ReactMethod
  fun persistImage(uri: String, promise: Promise) {
    try {
      promise.resolve(KeyboardImages.persist(reactApplicationContext, uri))
    } catch (e: IOException) {
      promise.reject("persist_image_failed", e)
    } catch (e: SecurityException) {
      promise.reject("persist_image_failed", e)
    }
  }

  @ReactMethod
  fun prunePersistedImages(keepUris: ReadableArray) {
    val keep = (0 until keepUris.size()).mapNotNull(keepUris::getString).toSet()
    KeyboardImages.prune(reactApplicationContext, keep)
  }

  override fun invalidate() {
    stateObserver.stop()
    if (sharedStoreDelegate.isInitialized()) sharedStore.release()
    super.invalidate()
  }

  // -- Shared storage (host app <-> keyboard) ----------------------------------------------

  private val sharedStoreDelegate = lazy { SharedStore(reactApplicationContext) }
  private val sharedStore by sharedStoreDelegate

  @ReactMethod
  fun getSharedItem(key: String, promise: Promise) {
    promise.resolve(sharedStore.get(key))
  }

  @ReactMethod
  fun setSharedItem(key: String, value: String?) {
    sharedStore.set(key, value)
  }

  /** Starts `onSharedItemChanged` events for this React context. */
  @ReactMethod
  fun watchSharedItems() {
    sharedStoreDelegate.value
  }

  // -- Key sound / vibration ---------------------------------------------------------------

  @ReactMethod
  fun playKeySound(id: String, volume: Double, rate: Double, respectSilent: Boolean) {
    KeySound.play(reactApplicationContext, id, volume.toFloat(), rate.toFloat(), respectSilent)
  }

  @ReactMethod
  fun preloadKeySound(id: String) {
    KeySound.preload(reactApplicationContext, id)
  }

  @ReactMethod
  fun vibrateKey(ms: Int, amplitude: Int, respectSilent: Boolean) {
    KeySound.vibrate(reactApplicationContext, ms, amplitude, respectSilent)
  }
}
