import React
import UIKit

/// What `KeyboardBridge` (extension) and `KeyboardSettings` (host app) have in common: shared
/// storage, key sounds and vibration. Not a module itself — the two subclass it.
class SharedServicesModule: RCTEventEmitter {
    override static func requiresMainQueueSetup() -> Bool { true }

    /// UIKit, `textDocumentProxy` and AVAudioPlayer are used directly, so everything runs on main.
    override var methodQueue: DispatchQueue { .main }

    override func supportedEvents() -> [String]! { ["onSharedItemChanged"] }

    override func invalidate() {
        DispatchQueue.main.async { [self] in SharedStore.shared.removeListener(self) }
        super.invalidate()
    }

    @objc func getSharedItem(_ key: String, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        resolve(SharedStore.shared.get(key))
    }

    @objc func setSharedItem(_ key: String, value: String?) {
        SharedStore.shared.set(key, value)
    }

    @objc func watchSharedItems() {
        SharedStore.shared.addListener(self) { [weak self] key, value in
            self?.sendEvent(withName: "onSharedItemChanged", body: ["key": key, "value": value ?? NSNull()] as [String: Any])
        }
    }

    @objc func playKeySound(_ id: String, volume: NSNumber, rate: NSNumber, respectSilent: Bool) {
        KeySound.shared.play(id, volume: volume.doubleValue, rate: rate.doubleValue, respectSilent: respectSilent)
    }

    @objc func preloadKeySound(_ id: String) {
        KeySound.shared.preload(id)
    }

    /// iOS has no timed vibration for apps: one tap at the given strength.
    @objc func vibrateKey(_ ms: NSNumber, amplitude: NSNumber, respectSilent: Bool) {
        UIImpactFeedbackGenerator(style: .medium)
            .impactOccurred(intensity: CGFloat(min(max(amplitude.doubleValue / 255, 0), 1)))
    }
}
