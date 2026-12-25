---
sidebar_position: 6
---

# Upgrading

## 0.1.x → 0.2.0

**1. Register the keyboard under your app's name (breaking).** The library now looks up `name` from
`app.json` instead of the fixed `"KeyboardApp"`. Replace both old registrations in `index.js`:

```diff
-AppRegistry.registerComponent(appName, () => App);
-AppRegistry.registerComponent('KeyboardApp', () => KeyboardApp);
+AppRegistry.registerComponent(appName, () => (isKeyboardRuntime() ? KeyboardApp : App));
```

Import `isKeyboardRuntime` from `react-native-keyboard-bridge`. To keep the old registration
instead, add this to `app.json`:

```json
{ "keyboard": { "name": "KeyboardApp" } }
```

**2. iOS: refresh the extension.** It has new source files and settings:

```bash
npx react-native-keyboard-bridge setup-ios
cd ios && bundle exec pod install && cd ..
npx react-native-keyboard-bridge build-keyboard
```

`setup-ios` recreates the extension target, so redo any change you made to that target by hand in
Xcode. Your extension's `Info.plist` is kept.

**3. Android: rebuild the app.** The library's manifest now adds the `VIBRATE` permission (no
prompt).

**4. Optional: drop code you no longer need.** Shared storage, clipboard, key sounds, vibration,
height control and onboarding state are [built in](./api/keyboard-services).

See the [changelog](https://github.com/DeveloperRejaul/react-native-keyboard-bridge/blob/main/CHANGELOG.md)
for everything else.
