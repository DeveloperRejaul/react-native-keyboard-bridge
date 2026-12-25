import { NativeModules } from 'react-native';
import { listen } from './native';

/**
 * Wraps the native `KeyboardSettings` module (see this package's `android/`
 * `KeyboardSettingsModule.kt` and `ios/KeyboardSettingsModule.swift`) — unlike
 * `./bridge`'s functions, these run from the *host app's own* screen (e.g. an onboarding step in
 * `App.tsx`), not from inside the keyboard itself, since enabling/switching a keyboard is
 * something only the app the user already has open can prompt them to do.
 *
 * iOS has no `showInputMethodPicker` or `isKeyboardSelected`: Apple exposes no API for either (see
 * the parity table in docs/api.md). Every function here is
 * still safe to call on any platform: each one is individually optional-chained, so a method the
 * current platform's native module doesn't implement is a no-op (or resolves a safe default)
 * instead of throwing.
 */
interface KeyboardSettingsNativeModule {
  openInputMethodSettings?(): void;
  showInputMethodPicker?(): void;
  isKeyboardEnabled?(): Promise<boolean>;
  isKeyboardSelected?(): Promise<boolean>;
  startKeyboardStateUpdates?(): void;
  stopKeyboardStateUpdates?(): void;
  persistImage?(uri: string): Promise<string>;
  prunePersistedImages?(keepUris: string[]): void;
}

/** Whether this keyboard is turned on in system settings, and is the active one. */
export interface KeyboardState {
  isEnabled: boolean;
  isSelected: boolean;
}

const native = NativeModules.KeyboardSettings as KeyboardSettingsNativeModule | undefined;

/**
 * Opens system Settings > Languages & input > On-screen keyboard, where the user turns this
 * keyboard's toggle on. Required once before it can be selected — an app cannot enable an IME
 * for the user, only take them to where they do it themselves (same as Gboard's own prompt).
 * On iOS this opens the app's own Settings page instead — the closest Apple allows — from which
 * the user still navigates to General > Keyboard > Keyboards themselves.
 */
export function openInputMethodSettings(): void {
  native?.openInputMethodSettings?.();
}

/**
 * Opens the system's "choose input method" chooser — the same dialog long-pressing the
 * space bar/globe key opens — so the user can switch to this keyboard. Only works once it's
 * already enabled (see `openInputMethodSettings`). Android only — iOS has no equivalent API for
 * a containing app; switching there only happens from inside the keyboard extension itself.
 */
export function showInputMethodPicker(): void {
  native?.showInputMethodPicker?.();
}

/** Resolves whether this keyboard is turned on in system settings (not necessarily the one
 * currently active — see `isKeyboardSelected`). Use to decide whether to still show an "Enable
 * keyboard" onboarding step. 
 *
 * Android + iOS — Apple has no public API for this; iOS reads the system's list of keyboards from
 * the `AppleKeyboards` user default, and resolves `false` if that ever stops being readable. */
export function isKeyboardEnabled(): Promise<boolean> {
  return native?.isKeyboardEnabled?.() ?? Promise.resolve(false);
}

/** Resolves whether this keyboard is the user's currently active default input method. Android
 * only — resolves `false` on iOS. */
export function isKeyboardSelected(): Promise<boolean> {
  return native?.isKeyboardSelected?.() ?? Promise.resolve(false);
}

let stateListeners = 0;

/** Fires when the user enables, disables or switches to/from this keyboard — so an onboarding
 * screen can update without polling. Does not deliver the current state; read that with
 * `isKeyboardEnabled`/`isKeyboardSelected`. Returns an unsubscribe function.
 *
 * Android + iOS (partial) — iOS re-checks when the app returns to the foreground, and `isSelected`
 * is always `false` there. */
export function onKeyboardStateChange(listener: (state: KeyboardState) => void): () => void {
  const subscription = listen(native, 'onKeyboardStateChanged', listener);
  stateListeners += 1;
  if (stateListeners === 1) native?.startKeyboardStateUpdates?.();
  let active = true;
  return () => {
    if (!active) return;
    active = false;
    subscription.remove();
    stateListeners -= 1;
    if (stateListeners === 0) native?.stopKeyboardStateUpdates?.();
  };
}

/** Copies a picked image (`content://` or `file://`) into the app's private storage, where the
 * keyboard can still read it later, and resolves the copy's `file://` uri. Rejects if it can't be
 * read. On iOS only `file://` uris work, and the keyboard needs `keyboard.ios.appGroup` to see it. */
export function persistImage(uri: string): Promise<string> {
  return native?.persistImage?.(uri) ?? Promise.resolve(uri);
}

/** Deletes every image saved by `persistImage` except `keepUris`. */
export function prunePersistedImages(keepUris: string[]): void {
  native?.prunePersistedImages?.(keepUris);
}
