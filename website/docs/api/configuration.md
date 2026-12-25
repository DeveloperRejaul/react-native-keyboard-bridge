---
sidebar_position: 3
---

# Configuration

Everything is optional. Add a `keyboard` object to your app's own `app.json`:

```json title="app.json"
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

| Field | Platform | Default | Meaning |
|---|---|---|---|
| `name` | both | the app's own `name` | Only needed to register the keyboard under a separate component name. |
| `initialWindowHeight` / `initialVisibleHeight` | Android | size to content | Heights in dp used until JS calls [`setKeyboardHeight`](./keyboard-services#keyboard-height). |
| `reactPackages` | Android | `[]` | Fully qualified `ReactPackage` classes (no-argument constructor) for native libraries used *in the keyboard UI*. |
| `ios.appGroup` | iOS | none | App Group id through which the app and the keyboard share storage and images. |

**Applying a change:** on Android, rebuild the app. On iOS, after changing `name` or
`ios.appGroup`, run `npx react-native-keyboard-bridge setup-ios`, then `bundle exec pod install`.

## One name for the app and the keyboard

The app and the keyboard run in separate JS runtimes, so a single registered name serves both, and
`isKeyboardRuntime()` tells you which one you are in:

```js title="index.js"
import { AppRegistry } from 'react-native';
import { isKeyboardRuntime } from 'react-native-keyboard-bridge';
import App from './App';
import KeyboardApp from './src/keyboard/KeyboardApp';
import { name as appName } from './app.json';

AppRegistry.registerComponent(appName, () => (isKeyboardRuntime() ? KeyboardApp : App));
```

Both sides' imports run in both runtimes. Guard app-only start-up work (analytics, push
notifications) with `if (!isKeyboardRuntime())`.

## Native libraries in the keyboard UI

- **Android:** autolinking does not reach the keyboard's own React host. Reanimated, Worklets and
  `react-native-svg` are added automatically when installed; list any other library's
  `ReactPackage` class in `reactPackages`.
- **iOS:** the extension uses the pods of its own Podfile target. `use_native_modules!` in that
  target (see [Installation](../installation#ios-setup)) links them.

Libraries that need an Activity, or a provider mounted at your app's root, won't work in the
keyboard unless you also mount that provider there.

## iOS: App Group

An iOS keyboard is a separate process. Without an App Group, the app and the keyboard each keep
their own copy of shared storage.

1. Set `keyboard.ios.appGroup` in `app.json`.
2. Run `setup-ios`, then `bundle exec pod install`. This adds the group to both targets'
   `Info.plist` and entitlements.
3. Register the same group with your Apple team (Xcode → *Signing & Capabilities*).

## iOS: Full Access

Apple blocks several features until the user turns on **Allow Full Access** for your keyboard:
clipboard, key sounds, vibration, and *writing* shared storage from the keyboard.

To offer the switch, set `RequestsOpenAccess` to `true` in
`ios/CustomKeyboardExtension/Info.plist` (`NSExtension > NSExtensionAttributes`). `setup-ios`
scaffolds it as `false`. Without Full Access those functions quietly do nothing, so typing must
never depend on them. Tell users why you ask: iOS shows a strong privacy warning.
