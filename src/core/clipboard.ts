import { NativeModules } from 'react-native';

interface ClipboardNativeModule {
  copySelection?(): void;
  cutSelection?(): void;
  pasteClipboard?(): void;
  getClipboardText?(): Promise<string | null>;
  setClipboardHistoryEnabled?(enabled: boolean, storageKey: string, maxItems: number): void;
  undo?(): void;
  redo?(): void;
}

const native = (): ClipboardNativeModule | undefined => NativeModules.KeyboardBridge;

/** Default `storageKey` of `setClipboardHistoryEnabled`. */
export const CLIPBOARD_HISTORY_KEY = 'keyboard-bridge-clipboard-history';

/** Options for `setClipboardHistoryEnabled`. */
export interface ClipboardHistoryOptions {
  /** Shared-storage key to record under, default `CLIPBOARD_HISTORY_KEY`. */
  storageKey?: string;
  /** Default 20. */
  maxItems?: number;
}

/** Copies the selected text. Does nothing in password fields. On iOS needs "Allow Full
 * Access". */
export function copySelection(): void {
  native()?.copySelection?.();
}

/** Copies, then deletes, the selected text. Does nothing in password fields. On iOS needs "Allow Full
 * Access". */
export function cutSelection(): void {
  native()?.cutSelection?.();
}

/** Inserts the clipboard's text at the cursor. On iOS needs "Allow Full Access". */
export function pasteClipboard(): void {
  native()?.pasteClipboard?.();
}

/** Resolves the clipboard's text; `null` when empty, marked sensitive by the app it came from,
 * or while a password field is focused. On iOS needs "Allow Full Access", and may show the system
 * paste prompt. */
export function getClipboardText(): Promise<string | null> {
  return native()?.getClipboardText?.() ?? Promise.resolve(null);
}

/**
 * Starts or stops recording text copied while the keyboard is open. Off by default: this stores
 * what the user copies on the device, so tie it to a setting they control. Clips marked sensitive
 * and anything copied while a password field is focused are skipped.
 *
 * The history is a JSON string array, newest first, in shared storage: read it with
 * `getSharedItem`/`subscribeSharedItem`, clear it with `setSharedItem(key, null)`. Stopping keeps
 * what was already recorded.
 *
 * Android + iOS (partial) — iOS records only text copied with `copySelection`/`cutSelection`:
 * reading other apps' copies would show a paste prompt each time.
 */
export function setClipboardHistoryEnabled(
  enabled: boolean,
  options: ClipboardHistoryOptions = {},
): void {
  const { storageKey = CLIPBOARD_HISTORY_KEY, maxItems = 20 } = options;
  native()?.setClipboardHistoryEnabled?.(enabled, storageKey, maxItems);
}

/** Undoes the last edit, if the focused editor supports it. Android only — iOS gives
 * keyboards no undo API. */
export function undo(): void {
  native()?.undo?.();
}

/** Redoes the last undone edit, if the focused editor supports it. Android only — iOS gives
 * keyboards no undo API. */
export function redo(): void {
  native()?.redo?.();
}
