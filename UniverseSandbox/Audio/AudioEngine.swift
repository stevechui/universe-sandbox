import AVFoundation
import CoreAudio
import os

/// Synthesized "Space Jazz" loop and astrophysics sound effects (no audio assets required).
final class AudioEngine {
    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private let synth = Synth()
    private var started = false
    /// Audio session activation and engine start can take hundreds of ms: never do it on the main thread.
    private let setupQueue = DispatchQueue(label: "audio.setup", qos: .userInitiated)

    /// Starts the (silent) engine in the background at launch so the first tap is instant.
    func prewarm() { ensureRunning() }

    var musicEnabled = false {
        didSet { synth.withLock { $0.musicOn = musicEnabled }; if musicEnabled { ensureRunning() } }
    }
    var sfxEnabled = true

    private func ensureRunning() {
        guard !started else { return }
        started = true
        setupQueue.async { [self] in startEngine() }
    }

    private func startEngine() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let format = engine.outputNode.inputFormat(forBus: 0)
        let sr = format.sampleRate > 0 ? format.sampleRate : 44_100
        synth.withLock { $0.sampleRate = sr }
        let mono = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        let synth = self.synth
        let node = AVAudioSourceNode(format: mono) { _, _, frameCount, abl -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            guard let ptr = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            synth.withLock { $0.render(into: ptr, frames: Int(frameCount)) }
            return noErr
        }
        source = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: mono)
        engine.mainMixerNode.outputVolume = 0.8
        try? engine.start()
    }

    private func sfx(_ make: (inout SynthState) -> Void) {
        guard sfxEnabled else { return }
        ensureRunning()
        synth.withLock(make)
    }

    func click() { sfx { $0.add(.init(wave: .sine, freq: 1_800, freqEnd: 1_200, dur: 0.05, amp: 0.12, attack: 0.001)) } }

    func spawn() {
        sfx {
            $0.add(.init(wave: .sine, freq: 440, freqEnd: 1_320, dur: 0.25, amp: 0.18, attack: 0.005))
            $0.add(.init(wave: .sine, freq: 660, freqEnd: 1_980, dur: 0.3, amp: 0.08, attack: 0.02))
        }
    }

    func collision(energy: Double) {
        let big: Double = max(0.3, min(1.0, (log10(max(energy, 1)) - 20) / 15))
        let bigF = Float(big)
        let boomFreq: Double = 120 * (1.3 - big * 0.6)
        let boomAmp: Float = 0.55 * bigF + 0.15
        let rumbleAmp: Float = 0.35 * bigF + 0.1
        sfx {
            $0.add(.init(wave: .sine, freq: boomFreq, freqEnd: 28, dur: 1.4 + big, amp: boomAmp, attack: 0.002))
            $0.add(.init(wave: .noise, freq: 0, freqEnd: 0, dur: 0.9 + big, amp: rumbleAmp, attack: 0.001, lowpass: 0.08))
            $0.add(.init(wave: .noise, freq: 0, freqEnd: 0, dur: 0.25, amp: 0.25, attack: 0.001, lowpass: 0.6))
        }
    }

    func freeze() {
        sfx {
            for (i, f) in [2_093.0, 2_637.0, 3_136.0, 4_186.0].enumerated() {
                $0.add(.init(wave: .sine, freq: f, freqEnd: f, dur: 0.9, amp: 0.06, attack: 0.002, delay: Double(i) * 0.06))
            }
        }
    }

    func laser(on: Bool, intensity: Double) {
        guard sfxEnabled || !on else { return }
        if on { ensureRunning() }
        synth.withLock { $0.laserTarget = on ? Float(0.08 + 0.1 * intensity) : 0 }
    }

    func steam(on: Bool) {
        guard started else { return }
        synth.withLock { $0.steamTarget = (on && sfxEnabled) ? 0.12 : 0 }
    }
}

/// Lock-protected synth state, rendered on the audio thread.
final class Synth: @unchecked Sendable {
    private var state = SynthState()
    private let lock = OSAllocatedUnfairLock()
    func withLock(_ body: (inout SynthState) -> Void) {
        lock.lock(); defer { lock.unlock() }
        body(&state)
    }
}

struct Voice {
    enum Wave { case sine, noise, rhodes, bass, horn, ride }
    var wave: Wave
    var freq: Double
    var freqEnd: Double
    var dur: Double
    var amp: Float
    var attack: Double
    var lowpass: Float = 1
    var delay: Double = 0
    var t: Double = 0
    var phase: Double = 0
    var lp: Float = 0
}

struct SynthState {
    var sampleRate: Double = 44_100
    var voices: [Voice] = []
    var musicOn = false
    var laserTarget: Float = 0, laserAmp: Float = 0, laserPhase: Double = 0
    var steamTarget: Float = 0, steamAmp: Float = 0, steamLP: Float = 0
    var rng: UInt32 = 0x1234_5678
    // Sequencer
    var sampleInTick: Double = 0
    var tick = 0
    var musicGain: Float = 0

    mutating func add(_ v: Voice) {
        if voices.count > 64 { voices.removeFirst() }
        voices.append(v)
    }

    mutating func noise() -> Float {
        rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5
        return Float(rng) / Float(UInt32.max) * 2 - 1
    }

    // MARK: Space Jazz: ii–V–I–VI turnaround with walking bass, Rhodes comping, ride and a wandering horn.
    static let bpm: Double = 112
    // Chord tones as MIDI notes: root, 3rd, 5th, 7th, 9th
    static let chords: [[Int]] = [
        [50, 53, 57, 60, 64],   // Dm9
        [43, 47, 50, 53, 57],   // G13-ish
        [48, 52, 55, 59, 62],   // Cmaj9
        [45, 49, 52, 55, 58],   // A7b9
        [41, 45, 48, 52, 55],   // Fmaj9
        [46, 50, 53, 56, 60],   // Bb9
        [52, 55, 59, 62, 66],   // Em9
        [45, 49, 52, 55, 58]    // A7b9
    ]

    static func hz(_ midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    mutating func sequencerStep() {
        // 12 triplet ticks per bar (3 per beat) → swing feel.
        let bar = (tick / 12) % SynthState.chords.count
        let inBar = tick % 12
        let beat = inBar / 3
        let sub = inBar % 3
        let chord = SynthState.chords[bar]
        let next = SynthState.chords[(bar + 1) % SynthState.chords.count]

        if sub == 0 {
            // Walking bass: root, chord tone, chord tone, chromatic approach.
            let note: Int
            switch beat {
            case 0: note = chord[0]
            case 1: note = chord[1 + Int(noise() > 0 ? 1 : 0)]
            case 2: note = chord[2]
            default: note = next[0] + (noise() > 0 ? 1 : -1)
            }
            let n = note > 50 ? note - 12 : note
            add(Voice(wave: .bass, freq: SynthState.hz(n), freqEnd: SynthState.hz(n), dur: 0.55, amp: 0.32, attack: 0.004))
            // Ride on every beat.
            add(Voice(wave: .ride, freq: 0, freqEnd: 0, dur: 0.35, amp: 0.05, attack: 0.001, lowpass: 0.9))
        }
        if sub == 2 && (beat == 1 || beat == 3) {
            // Swung "skip" note on the ride.
            add(Voice(wave: .ride, freq: 0, freqEnd: 0, dur: 0.2, amp: 0.035, attack: 0.001, lowpass: 0.9))
        }
        // Rhodes comping: Charleston rhythm (beat 1 and the "and" of 2).
        if (beat == 0 && sub == 0 && noise() > -0.3) || (beat == 1 && sub == 2) {
            for n in chord[1...4] {
                add(Voice(wave: .rhodes, freq: SynthState.hz(n + 12), freqEnd: SynthState.hz(n + 12), dur: 1.4, amp: 0.045, attack: 0.006))
            }
        }
        // Wandering horn line on swung eighths.
        if (sub == 0 || sub == 2) && noise() > 0.35 {
            let idx = Int((noise() * 0.5 + 0.5) * 4.99)
            let n = chord[idx] + 24
            add(Voice(wave: .horn, freq: SynthState.hz(n), freqEnd: SynthState.hz(n), dur: sub == 0 ? 0.42 : 0.24, amp: 0.05, attack: 0.03))
        }
        tick += 1
    }

    mutating func render(into out: UnsafeMutablePointer<Float>, frames: Int) {
        let sr = sampleRate
        let dt = 1 / sr
        let ticksPerSecond = SynthState.bpm / 60 * 3
        let samplesPerTick = sr / ticksPerSecond
        for i in 0..<frames {
            // Sequencer.
            let targetGain: Float = musicOn ? 1 : 0
            musicGain += (targetGain - musicGain) * 0.0005
            if musicOn {
                sampleInTick += 1
                if sampleInTick >= samplesPerTick { sampleInTick -= samplesPerTick; sequencerStep() }
            }
            var s: Float = 0
            var k = 0
            while k < voices.count {
                var v = voices[k]
                if v.delay > 0 { v.delay -= dt; voices[k] = v; k += 1; continue }
                let p = v.t / v.dur
                if p >= 1 { voices.remove(at: k); continue }
                let env = Float(min(1, v.t / max(v.attack, 1e-4))) * Float(pow(1 - p, 2.2))
                let f = v.freq + (v.freqEnd - v.freq) * p
                v.phase += 2 * .pi * f * dt
                if v.phase > 2 * .pi * 1000 { v.phase -= 2 * .pi * 1000 }
                var x: Float
                switch v.wave {
                case .sine:
                    x = Float(sin(v.phase))
                case .noise:
                    let n = noise()
                    v.lp += (n - v.lp) * v.lowpass
                    x = v.lp
                case .bass:
                    x = Float(sin(v.phase) * 0.8 + sin(2 * v.phase) * 0.25 * (1 - p))
                case .rhodes:
                    let idx = 1.8 * (1 - p)
                    x = Float(sin(v.phase + idx * sin(v.phase)))
                case .horn:
                    let vib = 0.006 * sin(v.t * 2 * .pi * 5.5)
                    let ph = v.phase * (1 + vib)
                    x = Float(sin(ph) * 0.6 + sin(2 * ph) * 0.3 + sin(3 * ph) * 0.15 + sin(4 * ph) * 0.07)
                case .ride:
                    let n = noise()
                    let hp = n - v.lp
                    v.lp += (n - v.lp) * 0.3
                    x = hp * 0.7 + Float(sin(v.t * 2 * .pi * 5_200) * 0.3 + sin(v.t * 2 * .pi * 7_350) * 0.2)
                }
                let isMusic = v.wave == .bass || v.wave == .rhodes || v.wave == .horn || v.wave == .ride
                s += x * env * v.amp * (isMusic ? musicGain : 1)
                v.t += dt
                voices[k] = v
                k += 1
            }
            // Continuous laser hum.
            laserAmp += (laserTarget - laserAmp) * 0.002
            if laserAmp > 0.0005 {
                laserPhase += 2 * .pi * 220 * dt
                let saw = Float(fmod(laserPhase / (2 * .pi), 1) * 2 - 1)
                s += (saw * 0.5 + Float(sin(laserPhase * 3.01)) * 0.4) * laserAmp
            }
            // Steam hiss.
            steamAmp += (steamTarget - steamAmp) * 0.001
            if steamAmp > 0.0005 {
                let n = noise()
                let hp = n - steamLP
                steamLP += (n - steamLP) * 0.15
                s += hp * steamAmp
            }
            out[i] = max(-1, min(1, s))
        }
    }
}
