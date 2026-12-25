package com.reactnativecustomkeyboard

import android.inputmethodservice.InputMethodService
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import com.facebook.react.ReactHost
import com.facebook.react.ReactPackage
import com.facebook.react.bridge.JSBundleLoader
import com.facebook.react.common.annotations.FrameworkAPI
import com.facebook.react.common.annotations.UnstableReactNativeAPI
import com.facebook.react.defaults.DefaultComponentsRegistry
import com.facebook.react.defaults.DefaultReactHostDelegate
import com.facebook.react.defaults.DefaultTurboModuleManagerDelegate
import com.facebook.react.fabric.ComponentFactory
import com.facebook.react.interfaces.fabric.ReactSurface
import com.facebook.react.modules.core.DefaultHardwareBackBtnHandler
import com.facebook.react.runtime.ReactHostImpl
import com.facebook.react.runtime.hermes.HermesInstance
import com.facebook.react.shell.MainReactPackage
import kotlin.math.roundToInt

/**
 * Android IME entry point. Hosts its own standalone New-Architecture [ReactHost] (Fabric,
 * bridgeless) so the keyboard's JSX renders as real React Native inside an [InputMethodService] —
 * a context with no Activity. See docs/adr/ADR-003: the classic bridge (`ReactInstanceManager`),
 * which the original design used, was found to be hard-removed at runtime in current React
 * Native (it now unconditionally throws). [ReactHostImpl] + [ReactSurface] is the validated
 * replacement — [com.facebook.react.runtime.ReactSurfaceView] is a plain `View` with no Activity
 * dependency, confirmed by reading the framework source directly.
 *
 * This class owns rendering/lifecycle only; text editing goes through [KeyboardBridgeModule].
 */
@OptIn(UnstableReactNativeAPI::class, FrameworkAPI::class)
class CustomKeyboardService : InputMethodService(), DefaultHardwareBackBtnHandler {

  companion object {
    private const val JS_BUNDLE_ASSET_URL = "assets://index.android.bundle"
    private const val JS_MAIN_MODULE_PATH = "index"
  }

  private var reactHost: ReactHost? = null
  private var surface: ReactSurface? = null
  private var container: KeyboardContainer? = null
  private val mainHandler = Handler(Looper.getMainLooper())

  /**
   * Height of the whole IME window, and of the part of it (from the bottom) that is really
   * keyboard, in dp. 0 = not set: the window sizes to its content and all of it is keyboard.
   * Main thread only.
   */
  private var windowHeightDp = 0.0
  private var visibleHeightDp = 0.0

  /** Set by [KeyboardBridgeModule] so it can forward editor/selection changes to JS as events. */
  var editorInfoListener: ((EditorInfo) -> Unit)? = null
  var selectionListener: ((oldStart: Int, oldEnd: Int, newStart: Int, newEnd: Int) -> Unit)? = null

  override fun onCreate() {
    super.onCreate()
    windowHeightDp = KeyboardConfig.INITIAL_WINDOW_HEIGHT_DP.toDouble()
    visibleHeightDp = KeyboardConfig.INITIAL_VISIBLE_HEIGHT_DP.toDouble()
    val host = buildReactHost()
    reactHost = host
    host.start()
  }

  private fun buildReactHost(): ReactHost {
    val bundleLoader = JSBundleLoader.createAssetLoader(applicationContext, JS_BUNDLE_ASSET_URL, true)
    val delegate =
        DefaultReactHostDelegate(
            jsMainModulePath = JS_MAIN_MODULE_PATH,
            jsBundleLoader = bundleLoader,
            reactPackages =
                listOf<ReactPackage>(MainReactPackage(), KeyboardBridgePackage(this)) + KeyboardConfig.reactPackages(),
            jsRuntimeFactory = HermesInstance(),
            turboModuleManagerDelegateBuilder = DefaultTurboModuleManagerDelegate.Builder(),
        )
    val componentFactory = ComponentFactory()
    DefaultComponentsRegistry.register(componentFactory)
    return ReactHostImpl(
        applicationContext,
        delegate,
        componentFactory,
        /* allowPackagerServerAccess = */ true,
        /* useDevSupport = */ BuildConfig.DEBUG,
    )
  }

  override fun onCreateInputView(): View {
    val host = reactHost ?: buildReactHost().also { reactHost = it }
    val newSurface = host.createSurface(this, KeyboardConfig.COMPONENT_NAME, Bundle())
    surface = newSurface
    newSurface.start()
    val child = newSurface.view ?: View(this)
    (child.parent as? ViewGroup)?.removeView(child)
    val box = KeyboardContainer(this)
    box.addView(child)
    container = box
    applyWindowHeight(box)
    return box
  }

  /**
   * Fixes the IME window at [windowDp] and declares only the bottom [visibleDp] of it as keyboard:
   * the app is resized to, and keeps receiving touches above, that line. Lets a keyboard change
   * or animate its height without the system re-laying out the window.
   */
  fun setHeights(windowDp: Double, visibleDp: Double) {
    mainHandler.post {
      val windowChanged = windowDp != windowHeightDp
      if (!windowChanged && visibleDp == visibleHeightDp) return@post
      windowHeightDp = windowDp
      visibleHeightDp = visibleDp
      val box = container ?: return@post
      if (windowChanged) applyWindowHeight(box)
      // A redraw is enough for the system to call onComputeInsets again.
      box.invalidate()
    }
  }

  private fun applyWindowHeight(box: KeyboardContainer) {
    box.fixedHeightPx = dpToPx(windowHeightDp)
    val height =
        if (box.fixedHeightPx > 0) ViewGroup.LayoutParams.MATCH_PARENT
        else ViewGroup.LayoutParams.WRAP_CONTENT
    box.getChildAt(0)?.let { child -> child.layoutParams = child.layoutParams.also { it.height = height } }
    box.requestLayout()
  }

  private fun dpToPx(dp: Double): Int = (dp * resources.displayMetrics.density).roundToInt()

  /**
   * Landscape "extract" mode replaces the app with its own text box and squeezes the keyboard
   * under it, cutting off a fixed-height window. A keyboard that sets its height opts out.
   */
  override fun onEvaluateFullscreenMode(): Boolean =
      windowHeightDp <= 0 && super.onEvaluateFullscreenMode()

  override fun onComputeInsets(outInsets: Insets) {
    super.onComputeInsets(outInsets)
    val view = container ?: return
    val visiblePx = dpToPx(visibleHeightDp)
    if (visiblePx <= 0 || isFullscreenMode || view.height == 0) return
    val location = IntArray(2)
    view.getLocationInWindow(location)
    val bottom = location[1] + view.height
    val top = (bottom - visiblePx).coerceAtLeast(location[1])
    outInsets.contentTopInsets = top
    outInsets.visibleTopInsets = top
    outInsets.touchableInsets = Insets.TOUCHABLE_INSETS_REGION
    outInsets.touchableRegion.set(0, top, view.width, bottom)
  }

  override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
    super.onStartInputView(info, restarting)
    reactHost?.onHostResume(null, this)
    info?.let { editorInfoListener?.invoke(it) }
  }

  override fun onFinishInputView(finishingInput: Boolean) {
    reactHost?.onHostPause(null)
    super.onFinishInputView(finishingInput)
  }

  /** Reports cursor/selection changes — including ones from outside this keyboard (e.g. the
   * user tapping elsewhere in the field) — to JS via [KeyboardBridgeModule]'s selection event. */
  override fun onUpdateSelection(
      oldSelStart: Int,
      oldSelEnd: Int,
      newSelStart: Int,
      newSelEnd: Int,
      candidatesStart: Int,
      candidatesEnd: Int,
  ) {
    super.onUpdateSelection(oldSelStart, oldSelEnd, newSelStart, newSelEnd, candidatesStart, candidatesEnd)
    selectionListener?.invoke(oldSelStart, oldSelEnd, newSelStart, newSelEnd)
  }

  override fun onDestroy() {
    surface?.detach()
    surface = null
    container = null
    reactHost?.let {
      it.onHostDestroy(null)
      it.destroy("CustomKeyboardService destroyed", null)
    }
    reactHost = null
    super.onDestroy()
  }

  /** Required by [DefaultHardwareBackBtnHandler]; the IME's own back handling stays default. */
  override fun invokeDefaultOnBackPressed() {
    // No-op: InputMethodService already dismisses the keyboard on back press by default.
  }
}
