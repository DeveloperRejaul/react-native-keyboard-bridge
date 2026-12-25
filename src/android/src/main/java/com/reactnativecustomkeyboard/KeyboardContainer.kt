package com.reactnativecustomkeyboard

import android.content.Context
import android.widget.FrameLayout

/**
 * Wraps the keyboard's React surface with an exact height. Without it the surface can measure
 * itself to the whole screen when re-measured before Fabric layout, and some OEMs (Samsung) then
 * expand the IME window to full screen.
 */
internal class KeyboardContainer(context: Context) : FrameLayout(context) {
  /** 0 = size to content. */
  var fixedHeightPx: Int = 0

  override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
    if (fixedHeightPx <= 0) return super.onMeasure(widthMeasureSpec, heightMeasureSpec)
    // Never taller than the space offered: in landscape the bottom rows would be cut off.
    val available =
        if (MeasureSpec.getMode(heightMeasureSpec) == MeasureSpec.UNSPECIFIED) Int.MAX_VALUE
        else MeasureSpec.getSize(heightMeasureSpec)
    val height = minOf(fixedHeightPx, available)
    super.onMeasure(widthMeasureSpec, MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY))
  }
}
