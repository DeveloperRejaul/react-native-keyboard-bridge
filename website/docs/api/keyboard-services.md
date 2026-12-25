---
sidebar_position: 4
---

# Keyboard services

What a production keyboard needs beyond typing: storage shared with your app, clipboard, sound,
vibration, height, and onboarding state. No other native package is required.

| Service | Android | iOS |
|---|---|---|
| [Shared storage](#shared-storage) | ✅ | ✅ needs an App Group; keyboard writes need Full Access |
| [Clipboard](#clipboard) | ✅ | ✅ needs Full Access |
| [Clipboard history](#clipboard-history) | ✅ | ⚠️ only copies made through your keyboard; needs Full Access |
| [Undo / redo](#undo-and-redo) | ✅ | ❌ no Apple API |
| [Key sounds](#key-sounds) | ✅ | ✅ needs Full Access in the keyboard |
| [Vibration](#vibration) | ✅ | ⚠️ one haptic tap; needs Full Access in the keyboard |
| [Keyboard height](#keyboard-height) | ✅ | ⚠️ `visible` only |
| [Enabled / selected state](#enabled-and-selected-state) | ✅ | ⚠️ enabled only |
| [Saved images](#saved-images) | ✅ | ✅ `file://` only; needs an App Group |

Unsupported calls are safe no-ops. See
[Configuration](./configuration#ios-full-access) for Full Access and App Groups.

## Shared storage

```ts
function setSharedItem(key: string, value: string | null): void; // null removes the key
function getSharedItem(key: string): Promise<string | null>;
function subscribeSharedItem(key: string, listener: (value: string | null) => void): () => void;
```

Persisted, and live in both directions: a write in the app reaches an open keyboard, and the other
way round. `subscribeSharedItem` does not deliver the current value, so read once as well:

```tsx
function useSharedItem(key: string) {
  const [value, setValue] = useState<string | null>(null);
  useEffect(() => {
    let changed = false;
    const unsubscribe = subscribeSharedItem(key, next => {
      changed = true;
      setValue(next);
    });
    getSharedItem(key).then(stored => {
      if (!changed) setValue(stored);
    });
    return unsubscribe;
  }, [key]);
  return value;
}
```

Values are strings; use `JSON.stringify` for objects. Storage is **not encrypted**, so don't put
secrets in it. Full example: [Settings & theming](../advanced/keyboard-settings).

## Clipboard

```ts
function copySelection(): void;
function cutSelection(): void;
function pasteClipboard(): void;
function getClipboardText(): Promise<string | null>;
```

Call these from inside the keyboard. Copy and cut do nothing in password fields.
`getClipboardText` resolves `null` when the clipboard is empty, marked sensitive by the app it came
from, or while a password field is focused. On iOS, reading may show the system's paste prompt.

## Clipboard history

```ts
interface ClipboardHistoryOptions {
  storageKey?: string; // default CLIPBOARD_HISTORY_KEY
  maxItems?: number;   // default 20
}
function setClipboardHistoryEnabled(enabled: boolean, options?: ClipboardHistoryOptions): void;
```

```tsx
import {
  CLIPBOARD_HISTORY_KEY,
  getSharedItem,
  setClipboardHistoryEnabled,
  setSharedItem,
} from 'react-native-keyboard-bridge';

setClipboardHistoryEnabled(true, { maxItems: 10 });

// A JSON string array, newest first:
const clips: string[] = JSON.parse((await getSharedItem(CLIPBOARD_HISTORY_KEY)) ?? '[]');

setSharedItem(CLIPBOARD_HISTORY_KEY, null); // clear
```

It records while the keyboard is open. It is **off by default** because it stores what the user
copies: tie it to a setting they control. Password fields and clips marked sensitive are skipped.
Turning it off keeps what was already recorded, so offer a "clear" button.

## Undo and redo

```ts
function undo(): void;
function redo(): void;
```

Android only, and only in editors that support it. Hide these buttons on iOS.

## Key sounds

```ts
type KeySoundId = 'classic' | 'soft' | 'mech' | 'type' | 'bubble' | 'water';
interface KeySoundOptions {
  volume?: number;         // 0–1, default 1
  rate?: number;           // 0.5–2, also shifts pitch, default 1
  respectSilent?: boolean; // default true
}
function preloadKeySound(id: KeySoundId): void;
function playKeySound(id: KeySoundId, options?: KeySoundOptions): void;
```

```tsx
useEffect(() => preloadKeySound('mech'), []); // the first play only loads the sound
const onPress = () => playKeySound('mech', { volume: 0.6 });
```

Unlike `playClickSound`, these have their own volume and ignore the system key-click setting. They
also work in your app, for previews on a settings screen.

## Vibration

```ts
interface VibrateOptions {
  amplitude?: number;      // 1–255, default 128; ignored before Android 8
  respectSilent?: boolean; // default true
}
function vibrateKey(ms: number, options?: VibrateOptions): void;
```

On iOS this is one haptic tap at `amplitude`; `ms` and `respectSilent` have no effect. For the
system's standard key haptic, use `performHapticFeedback()`. On Android the library's manifest adds
the `VIBRATE` permission, which shows no prompt.

## Keyboard height

```ts
interface KeyboardHeight {
  visible: number; // the keyboard itself, in dp
  window?: number; // the whole window; defaults to visible
}
function setKeyboardHeight(height: KeyboardHeight): void;
```

```tsx
const WINDOW = 500; // at least the tallest `visible` you will use
setKeyboardHeight({ visible: emojiOpen ? 420 : 300, window: WINDOW });
```

Keep `window` constant and change only `visible`. Resizing the window makes some devices (Samsung)
go full screen. The part of the window above `visible` is transparent, lets touches through to the
app, and can show overlays such as key pop-ups. Because the window is taller than the keyboard, use
`{ flex: 1, justifyContent: 'flex-end' }` on your root view. Set the matching
[initial heights](./configuration) in `app.json` to avoid a jump on first open.

iOS uses only `visible`: a keyboard can't draw above itself there.

## Enabled and selected state

```ts
interface KeyboardState { isEnabled: boolean; isSelected: boolean }
function isKeyboardEnabled(): Promise<boolean>;
function isKeyboardSelected(): Promise<boolean>;
function onKeyboardStateChange(listener: (state: KeyboardState) => void): () => void;
```

Call these from your app. The listener lets an onboarding screen move forward by itself; it does not
deliver the current state, so read that first. Full example:
[Let users enable it](../tutorial/settings-screen).

On iOS, `isSelected` is always `false`, and the enabled state is re-checked when your app returns to
the foreground. It relies on an undocumented system list and falls back to `false`, so never block
users on it.

## Saved images

```ts
function persistImage(uri: string): Promise<string>;
function prunePersistedImages(keepUris: string[]): void;
```

A picked photo's uri usually stops working later or in another process. `persistImage` copies it to
storage the keyboard can read and resolves the copy's `file://` uri; it rejects if the image can't be
read.

```tsx
const saved = await persistImage(pickedUri);
setSharedItem('theme-background', saved);
prunePersistedImages([saved]); // deletes every other saved image
```

Pass `prunePersistedImages` **every** uri still in use, not only the newest. On iOS only `file://`
uris work.
