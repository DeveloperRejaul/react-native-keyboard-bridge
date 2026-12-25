import { NativeModules } from 'react-native';

/** Heights for `setKeyboardHeight`, in dp. */
export interface KeyboardHeight {
  /** Height of the keyboard itself; the app is laid out above it and keeps touches there. */
  visible: number;
  /** Fixed height of the whole window, at least the tallest `visible` you will use. The part
   * above `visible` can show overlays such as key pop-ups. Defaults to `visible`. */
  window?: number;
}

/**
 * Sets the keyboard's height. To change height smoothly, keep `window` constant and only change
 * `visible`: resizing the window makes some devices (Samsung) go full screen. Set
 * `keyboard.initialWindowHeight`/`initialVisibleHeight` in app.json to match to avoid a jump on first open.
 *
 * Android + iOS (partial) — iOS uses only `visible`; keyboards can't draw above themselves there.
 */
export function setKeyboardHeight({ visible, window = visible }: KeyboardHeight): void {
  NativeModules.KeyboardBridge?.setKeyboardHeights?.(window, visible);
}
