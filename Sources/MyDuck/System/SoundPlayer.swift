import AVFoundation
import DuckKit

/// Plays the duck's synthesized quacks. Silent unless enabled in settings.
@MainActor
final class SoundPlayer {
    var isEnabled = false
    var volume: Double = 0.5
    private var players: [Int: AVAudioPlayer] = [:]
    private var lastPlayed: Date = .distantPast

    func handle(_ event: DuckEvent) {
        guard case .quack(let pitch) = event else { return }
        play(pitch: pitch)
    }

    /// Plays a quack. `force` ignores the enabled switch (used by "Test Sound").
    func play(pitch: Double, force: Bool = false) {
        guard isEnabled || force else { return }
        // Never let quacks pile up.
        guard Date().timeIntervalSince(lastPlayed) > 0.25 else { return }
        lastPlayed = Date()
        let key = Int((pitch * 100).rounded())
        let player: AVAudioPlayer
        if let cached = players[key] {
            player = cached
        } else {
            guard let made = try? AVAudioPlayer(data: QuackSynth.wav(pitch: pitch)) else { return }
            made.prepareToPlay()
            players[key] = made
            player = made
        }
        player.volume = Float(clamp(volume, 0, 1))
        player.currentTime = 0
        player.play()
    }
}

/// Synthesizes a short, cartoony quack: a buzzy source shaped by nasal formant filters.
enum QuackSynth {
    static func wav(pitch: Double, sampleRate: Double = 44_100) -> Data {
        let duration = 0.24
        let count = Int(sampleRate * duration)
        var source = [Double](repeating: 0, count: count)
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let u = t / duration
            let f0 = (560 - 240 * u) * pitch * (1 + 0.03 * sin(2 * .pi * 28 * t))
            phase += f0 / sampleRate
            let frac = phase - floor(phase)
            let saw = 2 * frac - 1
            let square: Double = frac < 0.35 ? 1 : -1
            let attack = min(1, t / 0.012)
            let release = u < 0.75 ? 1 : max(0, 1 - (u - 0.75) / 0.25)
            let dip = 1 - 0.35 * exp(-pow((u - 0.42) / 0.08, 2)) // "qua-ack"
            source[i] = (0.6 * saw + 0.4 * square) * attack * release * dip
        }
        let f1 = bandpass(source, frequency: 1100, q: 3, sampleRate: sampleRate)
        let f2 = bandpass(source, frequency: 2500, q: 5, sampleRate: sampleRate)
        let f3 = bandpass(source, frequency: 700, q: 2, sampleRate: sampleRate)
        var mixed = (0..<count).map { 0.9 * f1[$0] + 0.6 * f2[$0] + 0.4 * f3[$0] + 0.08 * source[$0] }
        let peak = mixed.map(abs).max() ?? 1
        if peak > 0 { mixed = mixed.map { $0 / peak * 0.85 } }
        let fade = Int(sampleRate * 0.004)
        for i in 0..<fade { mixed[count - 1 - i] *= Double(i) / Double(fade) }
        return pcm16WAV(mixed, sampleRate: Int(sampleRate))
    }

    private static func bandpass(_ x: [Double], frequency: Double, q: Double, sampleRate: Double) -> [Double] {
        let w0 = 2 * .pi * frequency / sampleRate
        let alpha = sin(w0) / (2 * q)
        let a0 = 1 + alpha
        let b0 = alpha / a0, b2 = -alpha / a0
        let a1 = -2 * cos(w0) / a0, a2 = (1 - alpha) / a0
        var y = [Double](repeating: 0, count: x.count)
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        for i in 0..<x.count {
            let out = b0 * x[i] + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = x[i]
            y2 = y1; y1 = out
            y[i] = out
        }
        return y
    }

    private static func pcm16WAV(_ samples: [Double], sampleRate: Int) -> Data {
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let dataSize = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + dataSize))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(dataSize))
        for s in samples { append(Int16(clamp(s, -1, 1) * Double(Int16.max))) }
        return data
    }
}
