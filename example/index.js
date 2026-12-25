/**
 * @format
 */

import { AppRegistry } from 'react-native';
import { isKeyboardRuntime } from 'react-native-keyboard-bridge';
import App from './App';
import KeyboardApp from './src/keyboard/KeyboardApp';
import { name as appName } from './app.json';

// One name for both: the app and the keyboard run in separate JS runtimes, so each registers its
// own component under it. See docs/adr/ADR-011.
AppRegistry.registerComponent(appName, () =>
  isKeyboardRuntime() ? KeyboardApp : App,
);
