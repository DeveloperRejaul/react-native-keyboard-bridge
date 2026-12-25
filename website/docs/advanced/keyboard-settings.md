---
sidebar_position: 3
title: "3. User-Configurable Settings & Theming"
---

# User-Configurable Settings & Theming

Users expect to pick a theme or turn haptics off in your app and have the keyboard follow. The app
and the keyboard have separate JS runtimes (and on iOS, separate processes), so they share no
state. [Shared storage](../api/keyboard-services#shared-storage) connects them: it is persisted, and
a change reaches an open keyboard live.

On iOS, set `keyboard.ios.appGroup` first; see [Configuration](../api/configuration#ios-app-group).

## Define the shape of your settings

```ts showLineNumbers title="src/keyboard/settings/types.ts"
export type KeyboardThemeName = 'light' | 'dark' | 'ocean';

export interface KeyboardPreferences {
  theme: KeyboardThemeName;
  hapticsEnabled: boolean;
  soundEnabled: boolean;
}

export const DEFAULT_PREFERENCES: KeyboardPreferences = {
  theme: 'light',
  hapticsEnabled: true,
  soundEnabled: true,
};
```

```ts showLineNumbers title="src/keyboard/settings/themes.ts"
import type { KeyboardThemeName } from './types';

export interface KeyboardTheme {
  background: string;
  keyBackground: string;
  keyText: string;
  keyActiveBackground: string;
}

export const THEMES: Record<KeyboardThemeName, KeyboardTheme> = {
  light: {
    background: '#d1d5db',
    keyBackground: '#ffffff',
    keyText: '#1c1c1e',
    keyActiveBackground: '#a9b4c0',
  },
  dark: {
    background: '#1c1c1e',
    keyBackground: '#3a3a3c',
    keyText: '#ffffff',
    keyActiveBackground: '#636366',
  },
  ocean: {
    background: '#012c82',
    keyBackground: '#ffffff',
    keyText: '#012c82',
    keyActiveBackground: '#9abcf2',
  },
};
```

## A settings hook for both sides

```ts showLineNumbers title="src/keyboard/settings/usePreferences.ts"
import { useCallback, useEffect, useState } from 'react';
import { getSharedItem, setSharedItem, subscribeSharedItem } from 'react-native-keyboard-bridge';
import { DEFAULT_PREFERENCES, type KeyboardPreferences } from './types';

const STORAGE_KEY = 'keyboard-preferences';

// Merging with the defaults keeps older saved data valid when you add a setting.
const parse = (raw: string | null): KeyboardPreferences =>
  raw ? { ...DEFAULT_PREFERENCES, ...JSON.parse(raw) } : DEFAULT_PREFERENCES;

export function usePreferences() {
  const [prefs, setPrefs] = useState<KeyboardPreferences>(DEFAULT_PREFERENCES);

  useEffect(() => {
    let changed = false;
    const unsubscribe = subscribeSharedItem(STORAGE_KEY, (raw) => {
      changed = true;
      setPrefs(parse(raw));
    });
    getSharedItem(STORAGE_KEY).then((raw) => {
      if (!changed) setPrefs(parse(raw));
    });
    return unsubscribe;
  }, []);

  const update = useCallback(
    (patch: Partial<KeyboardPreferences>) => {
      const next = { ...prefs, ...patch };
      setPrefs(next);
      setSharedItem(STORAGE_KEY, JSON.stringify(next));
    },
    [prefs],
  );

  return { prefs, update };
}
```

## A settings screen in the host app

```tsx showLineNumbers title="App.tsx (excerpt)"
import { View, Text, Switch, Button } from 'react-native';
import { usePreferences } from './src/keyboard/settings/usePreferences';

export default function SettingsScreen() {
  const { prefs, update } = usePreferences();

  return (
    <View style={{ padding: 16, gap: 16 }}>
      <Text style={{ fontWeight: '700' }}>Keyboard settings</Text>

      <View style={{ flexDirection: 'row', gap: 8 }}>
        {(['light', 'dark', 'ocean'] as const).map((theme) => (
          <Button key={theme} title={theme} onPress={() => update({ theme })} />
        ))}
      </View>

      <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
        <Text>Haptic feedback</Text>
        <Switch
          value={prefs.hapticsEnabled}
          onValueChange={(hapticsEnabled) => update({ hapticsEnabled })}
        />
      </View>

      <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
        <Text>Click sound</Text>
        <Switch
          value={prefs.soundEnabled}
          onValueChange={(soundEnabled) => update({ soundEnabled })}
        />
      </View>
    </View>
  );
}
```

## Reading preferences inside the keyboard

The same hook works in the keyboard. Changes made in the app show up immediately, even while the
keyboard is open:

```tsx showLineNumbers title="src/keyboard/KeyboardApp.tsx (excerpt)"
import { View, StyleSheet } from 'react-native';
import { performHapticFeedback, playClickSound } from 'react-native-keyboard-bridge';
import { THEMES } from './settings/themes';
import { usePreferences } from './settings/usePreferences';

export default function KeyboardApp() {
  const { prefs } = usePreferences();
  const theme = THEMES[prefs.theme];

  function onKeyPress() {
    if (prefs.hapticsEnabled) performHapticFeedback();
    if (prefs.soundEnabled) playClickSound();
    // ...commitText / deleteSurroundingText, same as always
  }

  return <View style={[styles.container, { backgroundColor: theme.background }]}>{/* rows */}</View>;
}

const styles = StyleSheet.create({
  container: { paddingVertical: 4 },
});
```

Pass `theme` down to `KeyButton` (see [Project Structure](./project-structure)) so
`keyBackground`/`keyText`/`keyActiveBackground` replace the hardcoded colors used in the tutorial
and production examples — the same component, now themeable.

## Good to know

- **iOS:** the keyboard can always read settings, but can only *write* them with Full Access. Keep
  your settings screen in the app.
- For a photo background, save it with [`persistImage`](../api/keyboard-services#saved-images) and
  store the returned uri in your preferences.
- Shared storage isn't encrypted. Don't store secrets or typed text in it.
