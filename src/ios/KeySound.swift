import AVFoundation

/// Synthesized key clicks — the same waveforms as Android's `KeySound.kt`. Main thread only.
final class KeySound {
    static let shared = KeySound()

    private static let sampleRate = 44_100.0
    /// Enough overlapping voices per sound for fast typing.
    private static let voices = 4
    private var players: [String: [AVAudioPlayer]] = [:]
    private var next: [String: Int] = [:]
    private var respectsSilent: Bool?

    private init() {}

    func preload(_ id: String) {
        _ = voices(for: id, rate: 1)
    }

    func play(_ id: String, volume: Double, rate: Double, respectSilent: Bool) {
        guard volume > 0 else { return }
        applySession(respectSilent: respectSilent)
        let rate = min(max(rate, 0.5), 2)
        let pool = voices(for: id, rate: rate)
        guard !pool.isEmpty else { return }
        let index = next[id, default: 0] % pool.count
        next[id] = index + 1
        let player = pool[index]
        player.volume = Float(min(volume, 1))
        player.currentTime = 0
        player.play()
    }

    /// `.ambient` follows the silent switch, `.playback` ignores it; both mix with other audio.
    private func applySession(respectSilent: Bool) {
        guard respectsSilent != respectSilent else { return }
        respectsSilent = respectSilent
        do {
            try AVAudioSession.sharedInstance().setCategory(
                respectSilent ? .ambient : .playback, options: .mixWithOthers)
        } catch {
            NSLog("[KeyboardBridge] Could not set audio category: %@", error.localizedDescription)
        }
    }

    private func voices(for id: String, rate: Double) -> [AVAudioPlayer] {
        // Written into the WAV header, a different sample rate shifts pitch and speed together,
        // like Android's SoundPool rate. (AVAudioPlayer.rate would keep the pitch.)
        let key = "\(id)@\(Int(rate * 100))"
        if let pool = players[key] { return pool }
        let wav = Self.wav(Self.synthesize(id), sampleRate: UInt32(Self.sampleRate * rate))
        let pool = (0..<Self.voices).compactMap { _ in try? AVAudioPlayer(data: wav) }
        pool.forEach { $0.prepareToPlay() }
        // Only one rate per sound is in use at a time; drop the others.
        players = players.filter { !$0.key.hasPrefix("\(id)@") }
        players[key] = pool
        return pool
    }

    private static func synthesize(_ id: String) -> [Int16] {
        let ms = ["water": 160, "bubble": 120, "type": 120, "mech": 110][id] ?? 90
        func tone(_ hz: Double, _ t: Double) -> Double { sin(2 * .pi * hz * t) }
        func noise() -> Double { .random(in: -1...1) }
        func envelope(_ t: Double, _ attack: Double, _ decay: Double) -> Double {
            (t < attack ? t / attack : 1) * exp(-t / decay)
        }
        return (0..<Int(sampleRate) * ms / 1000).map { i in
            let t = Double(i) / sampleRate
            let v: Double
            switch id {
            case "soft":
                v = tone(520, t) * envelope(t, 0.004, 0.022) * 0.7
            case "mech":
                let release = t > 0.045 ? noise() * exp(-(t - 0.045) / 0.005) * 0.5 : 0
                v = noise() * exp(-t / 0.004) * 0.7 + tone(300, t) * exp(-t / 0.03) * 0.6 + release
            case "type":
                let release = t > 0.03 ? noise() * exp(-(t - 0.03) / 0.009) * 0.6 : 0
                v = noise() * exp(-t / 0.006) * 0.8 + tone(1500, t) * exp(-t / 0.012) * 0.3 + release
            case "bubble":
                v = tone(400 + 900 * min(t / 0.08, 1), t) * envelope(t, 0.003, 0.03) * 0.8
            case "water":
                v = tone(1100 - 700 * min(t / 0.12, 1), t) * envelope(t, 0.002, 0.05) * 0.8
            default: // classic
                v = tone(1800, t) * exp(-t / 0.012) * 0.6 + noise() * exp(-t / 0.003) * 0.4
            }
            return Int16(min(max(v, -1), 1) * 32_000)
        }
    }

    /// 16-bit mono PCM WAV.
    private static func wav(_ samples: [Int16], sampleRate: UInt32) -> Data {
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let size = UInt32(samples.count * 2)
        data.append(contentsOf: Array("RIFF".utf8)); append(36 + size)
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1)); append(sampleRate); append(sampleRate * 2)
        append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(size)
        samples.forEach { append($0) }
        return data
    }
}
