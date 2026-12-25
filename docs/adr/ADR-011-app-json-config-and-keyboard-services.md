# ADR-011: `app.json` keyboard config, and keyboard services in the library

## Status
Accepted (maintainer-requested).

## Context
A production keyboard built on 0.1.1 carried a large `patch-package` patch for things every
keyboard needs: storage shared with the host app, key sounds, clipboard actions, a stable window
height, native UI libraries. The library also hard-coded the `"KeyboardApp"` component name.

## Decision
1. Those features move into the library as generic APIs on both platforms (see docs/api.md for the
   parity table). On iOS the app and extension are separate processes, so storage is files in an
   App Group container announced by Darwin notifications (they carry no data; each side diffs).
2. Build-time configuration lives in `app.json` under `keyboard`, because `index.js` already
   imports the app's name from it: one file names the component for JS and native. Android's
   `build.gradle` compiles it into `BuildConfig`; iOS's `setup-ios` copies the name and App Group
   into Info.plist and entitlements.
3. The keyboard uses the app's own `name` by default. The runtimes are separate, so `index.js`
   registers one name and picks the component with `isKeyboardRuntime()`. `keyboard.name`
   overrides it.
4. Extra keyboard `ReactPackage`s are opt-in by class name. Reusing the app's whole `PackageList`
   was rejected: it costs memory and startup time, and many packages expect an Activity.
5. The window has a fixed height with a separately reported visible height (`onComputeInsets`),
   because resizing the IME window makes some Samsung devices go full screen.

## Consequences
- Breaking: apps that register `"KeyboardApp"` must switch to the shared name, or set
  `"keyboard": { "name": "KeyboardApp" }`.
- The library's manifest now adds the `VIBRATE` permission (granted at install, no prompt).
- iOS runs the native modules on the main queue: they touch UIKit and `textDocumentProxy`.
- iOS has no undo API and no way to read the selected keyboard. `isKeyboardEnabled` relies on the
  undocumented `AppleKeyboards` default and degrades to `false`.
- Existing iOS projects must re-run `setup-ios`: there are new Swift files.
- Clipboard history is off until enabled, and skips password fields and sensitive clips.
