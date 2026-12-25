import React
import UIKit

/// Runs in the host app's own process (see `KeyboardSettingsModule.m`'s `RCT_EXTERN_MODULE`
/// wiring into the app target) — unlike the rest of `packages/ios/Sources`, which only runs
/// inside the keyboard extension's own process. Exposes what iOS actually allows a containing
/// app to do about its own keyboard extension, which is much less than Android allows (see
/// docs/api.md's "Native modules > iOS" section):
///
/// - Enabling the keyboard: iOS has no API to enable an extension programmatically, or even to
///   deep-link straight to Settings > General > Keyboard > Keyboards — only to this app's own
///   Settings page, from which the user still navigates the rest of the way themselves.
/// - Switching keyboards: there is no host-app-facing equivalent of Android's
///   `showInputMethodPicker()` at all. Switching only happens from *inside* the keyboard
///   extension itself, via the system's globe key (see `KeyboardViewController`'s
///   `handleInputModeList(from:with:)` button).
/// - Checking enabled state: no public API, so `isKeyboardEnabled` looks for this app's extension
///   in the `AppleKeyboards` user default. Which keyboard is *selected* can't be read at all.
@objc(KeyboardSettings)
final class KeyboardSettingsModule: SharedServicesModule {
  private var stateObserver: NSObjectProtocol?
  private var lastEnabled: Bool?

  override func supportedEvents() -> [String]! {
    super.supportedEvents() + ["onKeyboardStateChanged"]
  }

  /// Opens this app's own Settings page — the closest iOS allows a containing app to get to
  /// enabling its keyboard extension. The user still has to tap through to General > Keyboard >
  /// Keyboards > Add New Keyboard themselves.
  @objc(openInputMethodSettings)
  func openInputMethodSettings() {
    DispatchQueue.main.async {
      guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
      UIApplication.shared.open(url)
    }
  }

  /// Bundle identifiers of the keyboard extensions embedded in this app.
  private static let extensionIds: Set<String> = {
    guard let folder = Bundle.main.builtInPlugInsURL,
      let items = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    else { return [] }
    return Set(items.compactMap { url in
      let bundle = Bundle(url: url)
      let info = bundle?.object(forInfoDictionaryKey: "NSExtension") as? [String: Any]
      let isKeyboard = info?["NSExtensionPointIdentifier"] as? String == "com.apple.keyboard-service"
      return isKeyboard ? bundle?.bundleIdentifier : nil
    })
  }()

  private func isEnabled() -> Bool {
    let keyboards = UserDefaults.standard.object(forKey: "AppleKeyboards") as? [String] ?? []
    return !Self.extensionIds.isDisjoint(with: keyboards)
  }

  @objc func isKeyboardEnabled(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
    resolve(isEnabled())
  }

  @objc func isKeyboardSelected(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
    resolve(false)
  }

  /// The user has to leave for Settings to change this, so check on return.
  @objc func startKeyboardStateUpdates() {
    guard stateObserver == nil else { return }
    lastEnabled = isEnabled()
    stateObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in
      guard let self, self.isEnabled() != self.lastEnabled else { return }
      let enabled = self.isEnabled()
      self.lastEnabled = enabled
      self.sendEvent(withName: "onKeyboardStateChanged", body: ["isEnabled": enabled, "isSelected": false])
    }
  }

  @objc func stopKeyboardStateUpdates() {
    stateObserver.map(NotificationCenter.default.removeObserver)
    stateObserver = nil
  }

  override func invalidate() {
    DispatchQueue.main.async { [self] in stopKeyboardStateUpdates() }
    super.invalidate()
  }

  // -- Images: kept in the App Group container, where the extension can read them --------------

  private static let imagesFolder = SharedStore.container.appendingPathComponent("keyboard-bg")

  @objc func persistImage(_ uri: String, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
    guard let source = URL(string: uri), source.isFileURL else {
      return reject("persist_image_failed", "Expected a file:// uri", nil)
    }
    do {
      try FileManager.default.createDirectory(at: Self.imagesFolder, withIntermediateDirectories: true)
      let copy = Self.imagesFolder.appendingPathComponent("\(UUID().uuidString).img")
      try FileManager.default.copyItem(at: source, to: copy)
      resolve(copy.absoluteString)
    } catch {
      reject("persist_image_failed", error.localizedDescription, error)
    }
  }

  @objc func prunePersistedImages(_ keepUris: [String]) {
    let keep = Set(keepUris.compactMap { URL(string: $0)?.lastPathComponent })
    let files = (try? FileManager.default.contentsOfDirectory(at: Self.imagesFolder, includingPropertiesForKeys: nil)) ?? []
    for file in files where !keep.contains(file.lastPathComponent) {
      try? FileManager.default.removeItem(at: file)
    }
  }
}
