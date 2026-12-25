# Changelog

All notable changes to `react-native-keyboard-bridge` are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.2.1] - 2026-12-25

### Fixed

- Android: `isEmail` was `false` for email fields on web pages.

## [0.2.0] - 2026-12-25

### Added

- `keyboard` config in `app.json`: initial
  heights, an optional separate component name and extra native packages. See ADR-011.
- Live shared storage between app and keyboard (`getSharedItem`, `setSharedItem`,
  `subscribeSharedItem`), `setKeyboardHeight`, `playKeySound`/`preloadKeySound`/`vibrateKey`,
  `copySelection`/`cutSelection`/`pasteClipboard`/`getClipboardText`, opt-in clipboard history,
  `undo`/`redo`, `onKeyboardStateChange`, `persistImage`/`prunePersistedImages`.
- `isKeyboardRuntime`.
- iOS: `keyboard.ios.appGroup` in `app.json`, and implementations of `hideKeyboard`,
  `setComposingText`/`finishComposingText`, `performEditorAction` (return) and
  `isKeyboardEnabled`. `undo`/`redo` remain Android only; see the parity table in `docs/api.md`.
- Android: Reanimated, Worklets and react-native-svg work in the keyboard when installed.

- Docs: new Configuration, Keyboard services and Upgrading pages; a test keeps `docs/api.md` in step
  with the exports.

### Changed

- **Breaking:** the keyboard component is now looked up under `app.json`'s `name`, not
  `"KeyboardApp"`. Register `isKeyboardRuntime() ? KeyboardApp : App` under it, or keep the old
  name with `"keyboard": { "name": "KeyboardApp" }`. On iOS, re-run `setup-ios`.
- iOS: re-run `setup-ios` after upgrading; the extension has new source files.
- iOS: native modules run on the main queue.
- Android: the library's manifest declares the `VIBRATE` permission.

### Fixed

- `build-keyboard --entry-file <file>` without an output path overwrote the entry file.
- Android: a keyboard with a fixed height was cut off in landscape (extract mode is now disabled
  for it).

## [0.1.1] - 2026-09-28

### Fixed

- `npm publish` ran from `src/`, which had no `README.md`/`LICENSE` of its own, so npm's package
  page showed no README. The release workflow now copies both from the repo root into `src/`
  immediately before publishing.
- `homepage` in `package.json` pointed at the old docs URL from before the docs site moved to
  `keyboardbridge.github.io`.
- Added `sideEffects: false` (`src/core/index.ts` is pure re-exports) so bundlers can tree-shake
  unused exports.

## [0.1.0] - 2026-09-28

Initial release.

### Added

- JS bridge (`commitText`, `deleteSurroundingText`, `setSelection`, and the
  full `InputConnection`/`UITextDocumentProxy`-backed API surface) — see
  `docs/api.md`.
- Android native module: `CustomKeyboardService` hosts a real, live React
  Native (New Architecture) runtime inside the IME process, autolinked with
  zero manual native wiring.
- iOS native module: `RNKeyboardBootstrap`/`KeyboardBridgeModule` host the
  same real React Native runtime (Hermes + JSI + Fabric) inside the Custom
  Keyboard Extension process — see ADR-008.
- `npx react-native-keyboard-bridge setup-ios` / `build-keyboard` CLI for the
  one-time Xcode extension target setup and JS bundling iOS requires.
- Gesture/swipe-typing engine and word-prediction interfaces
  (`computeGeometry`, `keysAlongPath`, `WordPredictor`,
  `StaticDictionaryPredictor`).
- DEBUG-only Metro live reload for `KeyboardApp.tsx` on both platforms —
  see ADR-009.
- Full documentation site with an installation guide, a 6-part tutorial, an
  API reference, and an advanced section covering production project
  structure and user-configurable settings/theming.

[Unreleased]: https://github.com/DeveloperRejaul/react-native-keyboard-bridge/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/DeveloperRejaul/react-native-keyboard-bridge/compare/v0.1.1...v0.2.0
[0.1.1]: https://github.com/DeveloperRejaul/react-native-keyboard-bridge/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/DeveloperRejaul/react-native-keyboard-bridge/releases/tag/v0.1.0
