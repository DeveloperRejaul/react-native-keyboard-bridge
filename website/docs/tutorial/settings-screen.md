---
sidebar_position: 6
title: "6. Let Users Enable It"
---

# Let Users Enable It

None of the previous five steps matter if the keyboard never gets turned on. Neither Android nor
iOS lets an app silently register itself as an active input method — this last step builds the
onboarding screen that guides a user through it, from your app's own UI.

## The settings functions

```ts showLineNumbers
function openInputMethodSettings(): void;
function showInputMethodPicker(): void;
function isKeyboardEnabled(): Promise<boolean>;
function isKeyboardSelected(): Promise<boolean>;
function onKeyboardStateChange(
  listener: (state: { isEnabled: boolean; isSelected: boolean }) => void,
): () => void;
```

These run from your **host app's** own screen — never from inside the keyboard component itself.

## A real three-state onboarding screen

```tsx showLineNumbers
import React, { useEffect, useState } from 'react';
import { Platform, View, Text, Button, StyleSheet } from 'react-native';
import {
  openInputMethodSettings,
  showInputMethodPicker,
  isKeyboardEnabled,
  isKeyboardSelected,
  onKeyboardStateChange,
} from 'react-native-keyboard-bridge';

export default function EnableKeyboardScreen() {
  const [enabled, setEnabled] = useState(false);
  const [selected, setSelected] = useState(false);

  useEffect(() => {
    isKeyboardEnabled().then(setEnabled);
    isKeyboardSelected().then(setSelected);
    // Moves the screen forward by itself when the user comes back.
    return onKeyboardStateChange((state) => {
      setEnabled(state.isEnabled);
      setSelected(state.isSelected);
    });
  }, []);

  if (selected) {
    return (
      <View style={styles.container}>
        <Text style={styles.title}>You're all set 🎉</Text>
        <Text>This keyboard is enabled and active.</Text>
      </View>
    );
  }

  if (enabled) {
    return (
      <View style={styles.container}>
        <Text style={styles.title}>Almost there</Text>
        <Text style={styles.body}>
          {Platform.OS === 'ios'
            ? 'In any text field, hold the globe key and choose this keyboard.'
            : 'Switch to this keyboard to start using it.'}
        </Text>
        {Platform.OS === 'android' && (
          <Button title="Switch keyboard" onPress={showInputMethodPicker} />
        )}
      </View>
    );
  }

  return (
    <View style={styles.container}>
      <Text style={styles.title}>Enable your keyboard</Text>
      <Text style={styles.body}>
        Turn this keyboard on in Settings, then come back here.
      </Text>
      <Button title="Open keyboard settings" onPress={openInputMethodSettings} />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24, gap: 12 },
  title: { fontSize: 20, fontWeight: '700' },
  body: { textAlign: 'center', color: '#4b5563' },
});
```

`openInputMethodSettings` opens system Settings' keyboard-management screen directly on Android —
the user toggles the keyboard on and returns. `showInputMethodPicker` then opens the system's own
keyboard-switcher sheet so they can make it active without leaving the app.

## iOS takes a shorter deep link, then manual navigation

`openInputMethodSettings` still works on iOS, but Apple exposes no deeper deep link than *this
app's own Settings page* — there's no API to jump straight to General > Keyboard > Keyboards. The
user still takes that last step themselves. Add a short caption for iOS explaining the path:
*"then go to General > Keyboard > Keyboards > Add New Keyboard and choose [Your App]."*

`isKeyboardEnabled` works on iOS, and `onKeyboardStateChange` re-checks it when your app returns to
the foreground, so the screen above moves to "Almost there". Apple has no API for the last state:
`isKeyboardSelected` is always `false` and `showInputMethodPicker` does nothing there. The enabled
check relies on an undocumented system list and falls back to `false`, so always let users skip this
screen.

## You've now used the whole library

Text editing (`commitText`, `deleteSurroundingText`), gesture matching (`keysAlongPath`,
`computeGeometry`), word prediction (`WordPredictor`, `StaticDictionaryPredictor`), native feel
(`performHapticFeedback`, `playClickSound`, `getCursorCapsMode`, `performEditorAction`), and the
settings functions that get a real user to actually use it. Next, add shared settings, clipboard and
key sounds with [Keyboard services](../api/keyboard-services). See the
[full API reference](../api/overview) for everything not covered in this walkthrough — including
the Android-only functions (`setSelection`, batch-edit, `undo`/`redo`) that are safe no-ops on
iOS but real capabilities on Android if your keyboard needs them.
