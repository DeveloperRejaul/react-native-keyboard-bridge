# `react-native-keyboard-bridge` API Reference

Public API surface exported from `src/core/index.ts` — the
single published package (see ADR-006). Keep this file in sync with that
entry point (AGENTS.md Section 3).

There is no `KeyLayout`/schema type and no ready-to-use keyboard component in
this library — a keyboard is a hand-written `View`/`Text`/`TouchableOpacity`
component you write yourself, the same file running live on **both** Android
and iOS now (real React Native, Hermes + JSI + Fabric — see ADR-008). Beyond
the bridge/settings functions below, this package also supplies: the `Key`/
`KeyRow` data shape used by the gesture-matching feature, word prediction,
and iOS's setup CLI.

## `Key` / `KeyRow` / `KeyAction`
```ts
interface Key {
  id: string;             // unique within the row, e.g. "q", "shift"
  label: string;          // rendered text
  width: number;          // multiples of one standard key
  action: KeyAction;
  value?: string;         // committed text for insertChar/commitText; falls back to label
  secondaryLabel?: string;
}

interface KeyRow {
  keys: Key[];
}

type KeyAction =
  | 'insertChar' | 'commitText' | 'deleteBackward'
  | 'toggleShift' | 'toggleSymbols' | 'switchLanguage' | 'space' | 'enter';
```
This is data modeling for the gesture-matching feature below (`keysAlongPath`
returns `Key[]`) — it isn't rendered by anything and doesn't restrict script
or language: `label`/`value` are plain Unicode strings, so a `Key` can
represent any language/script (Arabic, Devanagari, CJK, Cyrillic, Bangla,
etc.) the same way.

## Geometry

### `computeGeometry(rows, rowHeight = 1): KeyGeometry[]`
Lays out a set of rows on a grid (row-major, left-to-right) in "standard key"
units. Pure/deterministic. Used by the gesture matcher below.
```ts
interface KeyGeometry { key: Key; x0: number; x1: number; y0: number; y1: number; }
```

## Gestures

### `keysAlongPath(rows, path, rowHeight = 1): Key[]`
Given a set of rows and a raw touch path (`TouchPoint[]`, same units as
geometry), returns the ordered, de-duplicated sequence of keys the path
passed over. Points outside every key are ignored. Pure function — no I/O.
```ts
interface TouchPoint { x: number; y: number; }
```

## Word prediction

### `WordPredictor` (interface)
```ts
interface WordPredictor {
  suggest(prefix: string, options?: SuggestOptions): string[];
}
interface SuggestOptions { limit?: number; } // default 3
```
Pluggable — apps may supply frequency-weighted or ML-backed implementations.

### `StaticDictionaryPredictor`
Minimal `WordPredictor` backed by an in-memory word list. Case-insensitive
prefix match, ranked shortest-then-alphabetical.

## `react-native-keyboard-bridge`

The React Native package: raw bridge functions for a hand-written keyboard
component to call directly from its own `onPress` handlers — no schema, no
ready-made component, no requirement to use anything below beyond what you
call.

### Raw bridge functions
Plain functions wrapping the native `KeyboardBridge` module directly, no
object/class to instantiate:
```tsx
import { commitText } from 'react-native-keyboard-bridge';
<TouchableOpacity onPress={() => commitText('a')}><Text>a</Text></TouchableOpacity>
```
```ts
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
This file (`bridge.ts`) runs on **both** platforms now (see ADR-008): Android's
`CustomKeyboardService` and iOS's `KeyboardViewController` both host real React Native and both
register a native module named `KeyboardBridge` (`android/`'s `KeyboardBridgeModule.kt` and
`ios/`'s `KeyboardBridgeModule.swift`). Outside either IME/extension process every function here
is a safe no-op instead of throwing, so a component that calls them doesn't need to guard for it.

### Bridge-function parity table
`UITextDocumentProxy`/`UIInputViewController` (the only API surface a keyboard extension gets on
iOS) is a much smaller surface than Android's `InputConnection`, so parity isn't 1:1. Functions
with no iOS implementation are still defined in the iOS native module, as **safe no-ops**
(resolving a safe default when they return a value) — not left `undefined` — the same convention
`src/core/bridge.ts` itself already follows when its native module isn't
available, so a shared `KeyboardApp.tsx` never needs to guard for it.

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

❌ rows are Android only; the iOS native module's same-named method is a silent no-op (or
resolves a safe default, e.g. `null`/`''`, for value-returning ones).

`sendKeyEvent`/`performEditorAction` cover the cases `commitText`/
`deleteSurroundingText` don't: some editors (search boxes, single-line forms)
respond to a real hardware-style key event or their own IME action instead of
inserted text. `switchToPreviousInputMethod`/`hideKeyboard` back a
"globe"/"hide keyboard" key. `getCursorCapsMode` lets a keyboard
auto-capitalize the next letter the way system keyboards do.

Four constant maps are exported alongside these, so callers don't have to
remember Android's raw integer codes:
```ts
const KeyEventCodes: { ENTER, DEL, TAB, SPACE, ESCAPE, FORWARD_DEL, DPAD_LEFT, DPAD_RIGHT, DPAD_UP, DPAD_DOWN };
const EditorActions: { UNSPECIFIED, NONE, GO, SEARCH, SEND, NEXT, DONE, PREVIOUS };
const CapsModeRequest: { CHARACTERS, WORDS, SENTENCES };
const SoundEffect: { STANDARD, SPACEBAR, DELETE, RETURN, INVALID };
```

### `openInputMethodSettings` / `showInputMethodPicker` / `isKeyboardEnabled` / `isKeyboardSelected`
Run from the *host app's own* screen (e.g. an onboarding step in `App.tsx`),
not from inside the keyboard — enabling/switching a keyboard is something
only the app the user already has open can prompt them to do.
```ts
function openInputMethodSettings(): void;
function showInputMethodPicker(): void;
function isKeyboardEnabled(): Promise<boolean>;
function isKeyboardSelected(): Promise<boolean>;
```
`openInputMethodSettings` works on both platforms: Android opens system
Settings' keyboard-management screen directly; iOS can only open this app's
own Settings page (Apple exposes no deeper deep link), from which the user
still navigates to General > Keyboard > Keyboards themselves.
`showInputMethodPicker` and `isKeyboardSelected` are Android only (a no-op and `false` on iOS);
`isKeyboardEnabled` works on both, see the parity table.

### Keyboard configuration (`app.json`)
Optional `keyboard` object in the consuming app's `app.json` — the same file `index.js` already
imports the app's own component name from:
```json
{
  "name": "MyApp",
  "keyboard": {
    "initialWindowHeight": 500,
    "initialVisibleHeight": 300,
    "reactPackages": ["com.example.SomePackage"],
    "ios": { "appGroup": "group.com.example.myapp" }
  }
}
```
```js
import { isKeyboardRuntime } from 'react-native-keyboard-bridge';
import { name as appName } from './app.json';
// The app and the keyboard run in separate JS runtimes, so one name serves both.
AppRegistry.registerComponent(appName, () => (isKeyboardRuntime() ? KeyboardApp : App));
```
| Field | Default | Meaning |
|---|---|---|
| `name` | the app's own `name` | Only needed to register the keyboard under a separate component name. Android reads it at build time; on iOS re-run `setup-ios` after changing either name. |
| `initialWindowHeight` / `initialVisibleHeight` | size to content | Android. Heights in dp used until JS calls `setKeyboardHeight`. |
| `reactPackages` | `[]` | Android. Fully qualified `ReactPackage` classes (no-argument constructor) for native libraries used *in the keyboard UI* — autolinking does not reach the keyboard's own ReactHost. Reanimated, Worklets and react-native-svg are added automatically when installed. |
| `ios.appGroup` | none | iOS. App Group id through which app and keyboard share storage and images. `setup-ios` adds it to both targets' Info.plist and entitlements; it must also be registered to your Apple team. |

### Shared storage, clipboard, feedback, height, state
See the parity table above for iOS differences.
```ts
function isKeyboardRuntime(): boolean;

// Host app <-> keyboard, persisted, live. Not encrypted.
function getSharedItem(key: string): Promise<string | null>;
function setSharedItem(key: string, value: string | null): void;
function subscribeSharedItem(key: string, listener: (value: string | null) => void): () => void;

// Inside the keyboard
function setKeyboardHeight(height: KeyboardHeight): void;
function copySelection(): void;
function cutSelection(): void;
function pasteClipboard(): void;
function getClipboardText(): Promise<string | null>;
function setClipboardHistoryEnabled(enabled: boolean, options?: ClipboardHistoryOptions): void;
function undo(): void;
function redo(): void;

// Either side (e.g. sound previews in the app)
type KeySoundId = 'classic' | 'soft' | 'mech' | 'type' | 'bubble' | 'water';
function playKeySound(id: KeySoundId, options?: KeySoundOptions): void;
function preloadKeySound(id: KeySoundId): void;
function vibrateKey(ms: number, options?: VibrateOptions): void;

// Inside the host app
function onKeyboardStateChange(listener: (state: KeyboardState) => void): () => void;
function persistImage(uri: string): Promise<string>;
function prunePersistedImages(keepUris: string[]): void;

interface KeyboardHeight { visible: number; window?: number }              // window defaults to visible
interface ClipboardHistoryOptions { storageKey?: string; maxItems?: number } // CLIPBOARD_HISTORY_KEY, 20
interface KeySoundOptions { volume?: number; rate?: number; respectSilent?: boolean } // 1, 1, true
interface VibrateOptions { amplitude?: number; respectSilent?: boolean }   // 128, true
interface KeyboardState { isEnabled: boolean; isSelected: boolean }
```
- `setKeyboardHeight`: keep `window` constant and change only `visible` to animate height without
  the system re-laying out the window.
- **iOS Full Access**: rows marked * need the user to turn on "Allow Full Access", which the
  extension can only offer with `RequestsOpenAccess` set to `true` in its Info.plist. Without it
  they quietly do nothing.
- `setClipboardHistoryEnabled` is off by default and records what the user copies to on-device
  storage (`CLIPBOARD_HISTORY_KEY`, a JSON string array), so tie it to a user setting. Password
  fields and clips marked sensitive are skipped.

## Native modules

### Android (`src/android`)
`CustomKeyboardService` hosts its own standalone `ReactHost` (New
Architecture, Fabric) inside the `InputMethodService` — see ADR-003.
`KeyboardBridgeModule` exposes all of the raw bridge functions above to JS as
`NativeModules.KeyboardBridge` — see the JS wrappers above.
`KeyboardSettingsModule.kt` (registered on the *host app's* own ReactHost,
not the IME's) exposes `openInputMethodSettings`/`showInputMethodPicker`/
`isKeyboardEnabled`/`isKeyboardSelected`. Autolinked automatically as this
dependency's `packageInstance` (see `react-native.config.js` and ADR-006) —
no manual registration in the consuming app's `MainApplication`.
`CustomKeyboardService`'s own `<service>` declaration lives in this module's
own `AndroidManifest.xml` and merges into the consuming app's manifest
automatically (Gradle manifest merging); the consuming app still supplies its
own `res/xml/method.xml`/`keyboard_service_label` (keyboard branding/subtypes
are app-specific, not library defaults).

### iOS (`src/ios`)
`KeyboardViewController` boots real React Native — `RNKeyboardBootstrap`
wraps `RCTReactNativeFactory`/`RCTAppDependencyProvider` and requests a
keyboard surface (named by `app.json`) via `RCTRootViewFactory.view(withModuleName:)` (no
`UIWindow` needed, unlike the factory's usual `startReactNative` entry point
— extensions don't have one). See ADR-008 (supersedes ADR-005's
JavaScriptCore mini-runtime, itself supersedes ADR-001/ADR-004).
`KeyboardBridgeModule.swift`/`.m` is the iOS counterpart to `android/`'s
`KeyboardBridgeModule.kt` — registered as `NativeModules.KeyboardBridge`
automatically (Objective-C runtime class scanning, no package list needed),
reaching the active keyboard's `textDocumentProxy` via
`KeyboardViewController.current` (a `static weak var`, since a bridge module
has no view of its own) — see the parity table above for exactly which
bridge functions this covers. `performHapticFeedback` uses
`UIImpactFeedbackGenerator`; `playClickSound` uses `UIDevice.playInputClick()`
(`KeyboardViewController` conforms to `UIInputViewAudioFeedback` for this to
work, per Apple's own custom-keyboard guidance).

`KeyboardSettingsModule.swift`/`.m` runs in the *host app's* own ReactHost, not the extension's.
Both modules inherit storage, sounds and vibration from `SharedServicesModule.swift`
(`SharedStore.swift`, `KeySound.swift`), which `setup-ios` compiles into both targets.

### CLI (`bin/cli.js`)
Installed as the `react-native-keyboard-bridge` binary — run via
`npx react-native-keyboard-bridge <command>` from your app's root, or (in
this repo) `node src/bin/cli.js <command>`.

- **`setup-ios [iosDir]`** (default `iosDir`: `./ios`) — creates or refreshes
  the `CustomKeyboardExtension` Xcode target, wired to this package's Swift
  sources; scaffolds a starter `Info.plist`/`main.jsbundle` under
  `<iosDir>/CustomKeyboardExtension/` if missing, and prints a Podfile
  snippet to add if the extension target has no `use_react_native!` block
  yet. Idempotent by recreation (see ADR-006) — safe to re-run after updating
  this package. This is the one manual step iOS can't avoid: Apple requires
  a distinct App Extension target, which no CocoaPod/npm install can
  fabricate on its own.
- **`build-keyboard [outFile] [--entry-file <file>] [--dev]`** — wraps the
  standard `react-native bundle` CLI (see ADR-008; no custom compiler of our
  own anymore). Run it (default `outFile`:
  `ios/CustomKeyboardExtension/main.jsbundle`) whenever your JS changes —
  this output is committed, app-owned generated content, not something
  Xcode's build produces itself.

## Not yet implemented
- XCTest coverage for `RNKeyboardBootstrap`/`KeyboardBridgeModule` — see
  ADR-008's "Consequences". Verification so far has been a real Simulator
  run (screenshots + `lldb`/log inspection, see ADR-007), not automated
  tests.
- Real-device memory verification for iOS's now-full-RN extension — see
  ADR-008's "Consequences": Simulator doesn't enforce Apple's actual
  extension memory ceiling.
