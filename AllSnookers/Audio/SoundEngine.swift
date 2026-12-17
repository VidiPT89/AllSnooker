import AVFoundation
import os

/// Synthesised sound with AVAudioEngine: no audio files.
/// The ambient category respects the silent switch and lets the user's music go on.
/// The graph lives on its own queue, so a slow audio service never holds the interface.
final class SoundEngine: @unchecked Sendable {
    static let shared = SoundEngine()

    enum Cue {
        case strike(Double), balls(Double), cushion(Double), pocket(Double), tray
        case chalk, tick, foul, score, win, lose, whoosh, miscue
    }

    private struct Voice {
        var freq = 0.0
        var glide = 1.0
        var amp: Double
        var decay: Double
        var delay = 0.0
        /// 0 for a sine; otherwise noise through a low-pass with this coefficient.
        var noise = 0.0
        var attack = 0.0006
        var t = 0.0
        var phase = 0.0
        var low = 0.0
    }

    private struct Synth {
        var voices: [Voice] = []
        var effects = 0.8
        var ambience = 0.0
        var ambienceLevel = 0.0
        var roll = 0.0
        var rollLevel = 0.0
        var rollLow = 0.0
        var seed: UInt32 = 91_733
        var murmur1 = 0.0
        var murmur2 = 0.0
        var murmur3 = 0.0
        var hum = 0.0
        var clock = 0.0
        var nextClick = 3.0

        mutating func white() -> Double {
            seed ^= seed << 13
            seed ^= seed >> 17
            seed ^= seed << 5
            return Double(seed) / 2_147_483_648.0 - 1
        }
    }

    private let lock = OSAllocatedUnfairLock(initialState: Synth())
    private let queue = DispatchQueue(label: "sound", qos: .userInitiated)
    private let engine = AVAudioEngine()
    private var built = false
    private var wantsToRun = false

    private init() {}

    // MARK: Control

    func configure(effects: Bool, effectsVolume: Double, ambience: Bool, ambienceVolume: Double) {
        lock.withLock {
            $0.effects = effects ? effectsVolume : 0
            $0.ambience = ambience ? ambienceVolume : 0
            if !effects { $0.voices.removeAll() }
        }
    }

    func start() {
        queue.async {
            self.wantsToRun = true
            self.run()
        }
    }

    func stop() {
        queue.async {
            self.wantsToRun = false
            if self.engine.isRunning { self.engine.pause() }
        }
    }

    private func run() {
        guard wantsToRun, !engine.isRunning else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // The audio service did not answer. Asking it for the hardware now would end the app: play in silence, try at the next start.
            return
        }
        if !built { build(rate: session.sampleRate) }
        try? engine.start()
    }

    private func build(rate hardware: Double) {
        built = true
        let rate = hardware > 0 ? hardware : 44_100
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
        let node = AVAudioSourceNode(format: mono) { [lock] _, _, frames, list -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard let out = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            lock.withLock { s in
                for i in 0..<Int(frames) { out[i] = Float(tanh(SoundEngine.render(&s, 1 / rate))) }
            }
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: mono)
        let centre = NotificationCenter.default
        centre.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
            self?.queue.async { self?.run() }
        }
        centre.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            self?.queue.async { self?.run() }
        }
    }

    // MARK: Audio thread

    private static func render(_ s: inout Synth, _ dt: Double) -> Double {
        var sum = 0.0
        var i = 0
        while i < s.voices.count {
            var v = s.voices[i]
            if v.delay > 0 {
                v.delay -= dt
                s.voices[i] = v
                i += 1
                continue
            }
            let envelope = v.amp * min(v.t / v.attack, 1) * exp(-v.t / v.decay)
            if v.noise > 0 {
                v.low += (s.white() - v.low) * v.noise
                sum += v.low * envelope
            } else {
                v.phase += 2 * .pi * v.freq * (1 + (v.glide - 1) * min(v.t / (v.decay * 3), 1)) * dt
                sum += sin(v.phase) * envelope
            }
            v.t += dt
            if v.t > v.decay * 7 {
                s.voices.swapAt(i, s.voices.count - 1)
                s.voices.removeLast()
            } else {
                s.voices[i] = v
                i += 1
            }
        }
        var out = sum * s.effects

        // Balls rolling on cloth
        s.rollLevel += (s.roll - s.rollLevel) * 0.0012
        if s.rollLevel > 0.0005 {
            s.rollLow += (s.white() - s.rollLow) * 0.035
            out += s.rollLow * s.rollLevel * 0.5 * s.effects
        }

        // A quiet room: a murmur, a lamp that hums and a game far away
        s.ambienceLevel += (s.ambience - s.ambienceLevel) * 0.00004
        if s.ambienceLevel > 0.001 {
            s.clock += dt
            s.murmur1 += (s.white() - s.murmur1) * 0.030
            s.murmur2 += (s.murmur1 - s.murmur2) * 0.030
            s.murmur3 += (s.murmur2 - s.murmur3) * 0.006
            let swell = 0.65 + 0.35 * sin(s.clock * 0.31) * sin(s.clock * 0.083 + 1.1)
            s.hum += 2 * .pi * 100 * dt
            out += ((s.murmur2 - s.murmur3) * 0.55 * swell + sin(s.hum) * 0.0016) * s.ambienceLevel
            if s.clock > s.nextClick {
                s.nextClick = s.clock + 4 + 7 * (s.white() + 1)
                let far = 0.018 * s.ambienceLevel / max(0.05, s.effects)
                if s.effects > 0 {
                    s.voices.append(Voice(freq: 2300, amp: far, decay: 0.012))
                    s.voices.append(Voice(freq: 2550, amp: far * 0.7, decay: 0.010, delay: 0.16))
                }
            }
        }
        return out
    }

    // MARK: Effects

    /// Total speed of the balls in play, for the sound of rolling.
    func roll(_ level: Double) { lock.withLock { $0.roll = min(0.5, level * 0.05) } }

    func play(_ cue: Cue) {
        let voices = SoundEngine.voices(cue)
        lock.withLock { s in
            guard s.effects > 0 else { return }
            if s.voices.count > 90 { s.voices.removeFirst(voices.count) }
            s.voices.append(contentsOf: voices)
        }
    }

    private static func voices(_ cue: Cue) -> [Voice] {
        switch cue {
        case .strike(let k):
            return [Voice(freq: 420 + 260 * k, glide: 0.6, amp: 0.10 + 0.34 * k, decay: 0.018),
                    Voice(freq: 1250 + 500 * k, amp: 0.05 + 0.20 * k, decay: 0.008),
                    Voice(amp: 0.10 + 0.5 * k, decay: 0.006, noise: 0.5)]
        case .balls(let k):
            // Hard resin: short, bright and a little inharmonic.
            let a = 0.03 + 0.42 * k
            return [Voice(freq: 2650 + 350 * k, amp: a, decay: 0.010 + 0.004 * k),
                    Voice(freq: 4180 + 300 * k, amp: a * 0.55, decay: 0.006),
                    Voice(freq: 6900, amp: a * 0.25, decay: 0.003),
                    Voice(amp: a * 0.5, decay: 0.002, noise: 0.9)]
        case .cushion(let k):
            return [Voice(freq: 105 + 40 * k, glide: 0.7, amp: 0.05 + 0.36 * k, decay: 0.045),
                    Voice(amp: 0.06 + 0.4 * k, decay: 0.020, noise: 0.08)]
        case .pocket(let k):
            return [Voice(freq: 170, glide: 0.5, amp: 0.30 + 0.2 * k, decay: 0.06),
                    Voice(freq: 92, glide: 0.8, amp: 0.34, decay: 0.09, delay: 0.05),
                    Voice(amp: 0.35, decay: 0.05, noise: 0.10),
                    Voice(amp: 0.22, decay: 0.07, delay: 0.09, noise: 0.06)]
        case .tray:
            return [Voice(amp: 0.22, decay: 0.16, noise: 0.05, attack: 0.05),
                    Voice(freq: 2300, amp: 0.07, decay: 0.010, delay: 0.26), Voice(freq: 2150, amp: 0.04, decay: 0.008, delay: 0.33)]
        case .chalk:
            return (0..<3).map { Voice(amp: 0.16, decay: 0.035, delay: Double($0) * 0.11, noise: 0.45, attack: 0.02) }
        case .tick:
            return [Voice(freq: 1500, amp: 0.06, decay: 0.006)]
        case .miscue:
            return [Voice(freq: 900, glide: 0.5, amp: 0.2, decay: 0.03), Voice(amp: 0.4, decay: 0.015, noise: 0.6)]
        case .foul:
            return [Voice(freq: 233, amp: 0.16, decay: 0.16, attack: 0.01), Voice(freq: 196, amp: 0.18, decay: 0.28, delay: 0.16, attack: 0.01)]
        case .score:
            return [Voice(freq: 784, amp: 0.10, decay: 0.12, attack: 0.004), Voice(freq: 1175, amp: 0.10, decay: 0.20, delay: 0.07, attack: 0.004)]
        case .win:
            return [523.25, 659.25, 783.99, 1046.5, 1318.5].enumerated().flatMap { i, f in
                [Voice(freq: f, amp: 0.15, decay: 0.42, delay: Double(i) * 0.11, attack: 0.006),
                 Voice(freq: f * 2, amp: 0.05, decay: 0.25, delay: Double(i) * 0.11, attack: 0.006)]
            }
        case .lose:
            return [392, 349.2, 293.7].enumerated().map { Voice(freq: $1, amp: 0.13, decay: 0.40, delay: Double($0) * 0.2, attack: 0.01) }
        case .whoosh:
            return [Voice(amp: 0.25, decay: 0.12, noise: 0.07, attack: 0.10)]
        }
    }
}
