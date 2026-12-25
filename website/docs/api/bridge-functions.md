---
sidebar_position: 2
---

# Bridge functions

Plain functions wrapping the native `KeyboardBridge` module directly, no object/class to
instantiate:

```tsx showLineNumbers
import { commitText } from 'react-native-keyboard-bridge';
<TouchableOpacity onPress={() => commitText('a')}><Text>a</Text></TouchableOpacity>
```

```ts showLineNumbers
function commitText(text: string): void;
function deleteSurroundingText(before: number, after: number): void;
function setSelection(start: number, end: number): void;
function getTextBeforeCursor(length: number): Promise<string>;
function getTextAfterCursor(length: number): Promise<string>;
function getSelectedText(): Promise<string>;
function getExtractedText(): Promise<ExtractedText | null>;
function sendKeyEvent(keyCode: number): void;
function performEditorAction(actionCode: number): void;
function setComposingText(text: string, newCursorPosition?: number): void; // default 1
function setComposingRegion(start: number, end: number): void;
function finishComposingText(): void;
function beginBatchEdit(): void;
function endBatchEdit(): void;
function switchToPreviousInputMethod(): void;
function switchToNextInputMethod(): void;
function hideKeyboard(): void;
function getCursorCapsMode(reqModes?: number): Promise<number>; // defaults to CapsModeRequest.SENTENCES
function getCurrentEditorInfo(): Promise<EditorInfoDescriptor | null>;
function onEditorInfoChange(listener: (info: EditorInfoDescriptor) => void): () => void;
function onSelectionChange(listener: (change: SelectionChangeDescriptor) => void): () => void;
function performHapticFeedback(): void;
function playClickSound(effect?: string): void; // one of SoundEffect
```

`bridge.ts` runs on **both** platforms: Android's `CustomKeyboardService` and iOS's
`KeyboardViewController` both host real React Native and both register a native module named
`KeyboardBridge`. Outside either IME/extension process every function here is a safe no-op instead
of throwing, so a component that calls them doesn't need to guard for it.

## Bridge-function parity table

`UITextDocumentProxy`/`UIInputViewController` (the only API surface a keyboard extension gets on
iOS) is a much smaller surface than Android's `InputConnection`, so parity isn't 1:1. Functions
with no iOS implementation are still defined in the iOS native module, as **safe no-ops**
(resolving a safe default when they return a value) — not left `undefined` — so a shared
`KeyboardApp.tsx` never needs to guard for it.

| Function | iOS | Notes |
|---|---|---|
| `commitText` | ✅ | `textDocumentProxy.insertText` |
| `deleteSurroundingText` | ⚠️ partial | `before` via repeated `deleteBackward()`; `after` silently ignored (no forward-delete API) |
| `getTextBeforeCursor` | ✅ | `textDocumentProxy.documentContextBeforeInput` |
| `getTextAfterCursor` | ✅ | `textDocumentProxy.documentContextAfterInput` |
| `getSelectedText` | ✅ | `textDocumentProxy.selectedText` |
| `getCursorCapsMode` | ⚠️ approximated | heuristic over `documentContextBeforeInput`, not Android's exact locale-aware algorithm |
| `switchToNextInputMethod` | ✅ | `UIInputViewController.advanceToNextInputMode()` |
| `switchToPreviousInputMethod` | ⚠️ approximated | iOS has no distinct "previous" — calls the same `advanceToNextInputMode()` |
| `performHapticFeedback` | ✅* | `UIImpactFeedbackGenerator`; *silently no-ops without user-granted "Allow Full Access" (Apple restriction) |
| `playClickSound` | ⚠️ partial | `UIDevice.playInputClick()`; `effect` argument accepted but ignored (iOS has one click sound, not per-key-type) |
| `setSelection` | ❌ | no absolute-offset selection API |
| `getExtractedText` | ❌ | no `ExtractedText`-shaped API |
| `sendKeyEvent` | ❌ | no key-event-injection API |
| `performEditorAction` | ⚠️ approximated | types a return, which fires the field's own action; `actionCode` ignored |
| `setComposingText` / `finishComposingText` | ✅ | `setMarkedText` / `unmarkText` |
| `setComposingRegion` | ❌ | no API to mark existing text |
| `beginBatchEdit` / `endBatchEdit` | ❌ | no batch-edit concept |
| `getCurrentEditorInfo` / `onEditorInfoChange` / `onSelectionChange` | ❌ | no `EditorInfo` descriptor or event-emitter mechanism wired up on the iOS side |
| `hideKeyboard` | ✅ | `dismissKeyboard()` |
| `isKeyboardRuntime` | ✅ | |
| `getSharedItem` / `setSharedItem` / `subscribeSharedItem` | ✅* | App Group container; needs `keyboard.ios.appGroup`. *The keyboard needs Full Access to write |
| `setKeyboardHeight` | ⚠️ partial | `visible` only; keyboards can't draw above themselves |
| `playKeySound` / `preloadKeySound` | ✅* | *needs Full Access in the keyboard |
| `vibrateKey` | ⚠️ partial* | one haptic tap at `amplitude`; `ms`/`respectSilent` ignored |
| `copySelection` / `cutSelection` / `pasteClipboard` / `getClipboardText` | ✅* | *needs Full Access; reading may show the system paste prompt |
| `setClipboardHistoryEnabled` | ⚠️ partial* | records only copies made through this keyboard |
| `undo` / `redo` | ❌ | no undo API for extensions |
| `isKeyboardEnabled` / `onKeyboardStateChange` | ⚠️ partial | reads the undocumented `AppleKeyboards` default; re-checked when the app returns to the foreground |
| `isKeyboardSelected` | ❌ | always `false`; no API |
| `persistImage` / `prunePersistedImages` | ✅ | `file://` uris only; copied into the App Group container |

❌ rows are Android only; the iOS native module's same-named method is a silent no-op (or resolves
a safe default, e.g. `null`/`''`, for value-returning ones).

`sendKeyEvent`/`performEditorAction` cover the cases `commitText`/`deleteSurroundingText` don't:
some editors (search boxes, single-line forms) respond to a real hardware-style key event or their
own IME action instead of inserted text. `switchToPreviousInputMethod`/`hideKeyboard` back a
"globe"/"hide keyboard" key. `getCursorCapsMode` lets a keyboard auto-capitalize the next letter
the way system keyboards do.

Four constant maps are exported alongside these, so callers don't have to remember Android's raw
integer codes:

```ts showLineNumbers
const KeyEventCodes: { ENTER, DEL, TAB, SPACE, ESCAPE, FORWARD_DEL, DPAD_LEFT, DPAD_RIGHT, DPAD_UP, DPAD_DOWN };
const EditorActions: { UNSPECIFIED, NONE, GO, SEARCH, SEND, NEXT, DONE, PREVIOUS };
const CapsModeRequest: { CHARACTERS, WORDS, SENTENCES };
const SoundEffect: { STANDARD, SPACEBAR, DELETE, RETURN, INVALID };
```

## Settings functions

Run from the *host app's own* screen (e.g. an onboarding step in `App.tsx`), not from inside the
keyboard — enabling/switching a keyboard is something only the app the user already has open can
prompt them to do.

```ts showLineNumbers
function openInputMethodSettings(): void;
function showInputMethodPicker(): void;
function isKeyboardEnabled(): Promise<boolean>;
function isKeyboardSelected(): Promise<boolean>;
```

`openInputMethodSettings` works on both platforms: Android opens system Settings'
keyboard-management screen directly; iOS can only open this app's own Settings page (Apple exposes
no deeper deep link), from which the user still navigates to General > Keyboard > Keyboards
themselves. `showInputMethodPicker` and `isKeyboardSelected` are Android only (a no-op and `false` on iOS);
`isKeyboardEnabled` works on both, see the parity table.

## Editor state

```ts showLineNumbers
interface ExtractedText { text: string; selectionStart: number; selectionEnd: number; startOffset: number }
interface SelectionChangeDescriptor { oldSelStart: number; oldSelEnd: number; newSelStart: number; newSelEnd: number }
interface EditorInfoDescriptor {
  inputType: number; imeOptions: number; imeAction: number; actionId: number; fieldId: number;
  packageName: string | null; hintText: string | null; label: string | null; privateImeOptions: string | null;
  isPassword: boolean; isNumber: boolean; isPhone: boolean; isDatetime: boolean; isEmail: boolean;
  isUri: boolean; isMultiline: boolean;
}
```

Android only. Use `onEditorInfoChange` to switch layout per field (`isNumber`, `isEmail`) and to turn
off suggestions when `isPassword` is true.

## See also

- [Keyboard services](./keyboard-services): shared storage, clipboard, sounds, height, state, images
- [Configuration](./configuration): `app.json`, App Groups, Full Access
