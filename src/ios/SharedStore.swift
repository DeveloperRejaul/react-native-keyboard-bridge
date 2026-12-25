import Foundation

/// Key/value storage shared by the host app and the keyboard extension — two processes, so it
/// lives in their App Group container (`KeyboardAppGroup` in both Info.plists, written by
/// `setup-ios` from app.json's `keyboard.ios.appGroup`). One file per key keeps writes atomic
/// and lets the two sides write different keys at the same time.
///
/// Changes are announced with a Darwin notification, the only kind that crosses processes. It
/// carries no payload, so each side compares the files with what it last saw.
final class SharedStore {
    static let shared = SharedStore()

    /// The App Group container, or this process's own support folder when there is none.
    static let container: URL = {
        let files = FileManager.default
        if let group = Bundle.main.object(forInfoDictionaryKey: "KeyboardAppGroup") as? String {
            if let url = files.containerURL(forSecurityApplicationGroupIdentifier: group) { return url }
            NSLog("[KeyboardBridge] App Group %@ is not available; check both targets' entitlements.", group)
        } else {
            NSLog("[KeyboardBridge] No keyboard.ios.appGroup in app.json: the app and keyboard won't share data.")
        }
        return files.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }()

    typealias Listener = (_ key: String, _ value: String?) -> Void

    private let directory = SharedStore.container.appendingPathComponent("keyboard-bridge-store")
    private let notification = "react-native-keyboard-bridge.shared-item-changed" as CFString
    private var listeners: [ObjectIdentifier: Listener] = [:]
    private var lastSeen: [String: String] = [:]

    private init() {}

    func get(_ key: String) -> String? {
        try? String(contentsOf: file(for: key), encoding: .utf8)
    }

    func set(_ key: String, _ value: String?) {
        do {
            if let value {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try value.write(to: file(for: key), atomically: true, encoding: .utf8)
            } else if FileManager.default.fileExists(atPath: file(for: key).path) {
                try FileManager.default.removeItem(at: file(for: key))
            }
        } catch {
            // In the keyboard this means "Allow Full Access" is off.
            NSLog("[KeyboardBridge] Could not write shared item: %@", error.localizedDescription)
            return
        }
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(notification), nil, nil, true)
    }

    /// Main thread only, like `removeListener`.
    func addListener(_ owner: AnyObject, _ listener: @escaping Listener) {
        if listeners.isEmpty { startObserving() }
        listeners[ObjectIdentifier(owner)] = listener
    }

    func removeListener(_ owner: AnyObject) {
        guard listeners.removeValue(forKey: ObjectIdentifier(owner)) != nil, listeners.isEmpty else { return }
        CFNotificationCenterRemoveEveryObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque())
    }

    private func startObserving() {
        lastSeen = readAll()
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in DispatchQueue.main.async { SharedStore.shared.emitChanges() } },
            notification, nil, .deliverImmediately)
    }

    private func emitChanges() {
        let current = readAll()
        let changed = Set(current.keys).union(lastSeen.keys).filter { current[$0] != lastSeen[$0] }
        lastSeen = current
        for key in changed { listeners.values.forEach { $0(key, current[key]) } }
    }

    private func readAll() -> [String: String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        var items: [String: String] = [:]
        for name in names {
            if let key = name.removingPercentEncoding { items[key] = get(key) }
        }
        return items
    }

    private func file(for key: String) -> URL {
        // Percent-encoded so any key (slashes included) is one valid file name.
        directory.appendingPathComponent(
            key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? key)
    }
}
