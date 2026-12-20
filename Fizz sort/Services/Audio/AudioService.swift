//
//  AudioService.swift
//  Fizz sort
//
//  Created by Moein on 27/08/2026.
//

import AudioToolbox
import AVFoundation
import SpriteKit
import UIKit

/// High-level audio and sound management service.
/// Coordinates sound effects and respects player audio preferences.
@MainActor
final class AudioService {
    static let shared = AudioService()

    private let progressStore: ProgressManaging

    /// When each effect last played, so a burst of the same one — a run of
    /// taps, a pour landing in stages — is one sound rather than a rattle.
    private var lastPlayed: [SoundEffect: TimeInterval] = [:]

    private var sessionConfigured = false

    // MARK: - Persistent sound effects synthesis engine
    private var synthEngine: AVAudioEngine?
    private var synthPlayer: AVAudioPlayerNode?

    // MARK: - Pour synthesis engine
    private var pourEngine: AVAudioEngine?
    private var pourPlayer: AVAudioPlayer?
    private var pourFadeTimer: Timer?
    private var pourCurrentVolume: Float = 0
    private let pourTargetVolume: Float = 1.0
    /// Invalidates a file-player job that is still being prepared off-main.
    private var pourPlaybackToken = 0

    /// AVAudioSession activation can block while iOS negotiates with another
    /// audio client. Keep that negotiation off SpriteKit's render/UI thread.
    private static let audioSessionQueue = DispatchQueue(
        label: "com.fizzsort.audio-session",
        qos: .userInitiated
    )

    init(progressStore: ProgressManaging = ProgressStore.shared) {
        self.progressStore = progressStore
    }

    /// Puts the app in the ambient category: the game's effects mix with
    /// whatever the player already has playing, and the silent switch silences
    /// them. A puzzle game has no business interrupting someone's podcast or
    /// talking over a locked ring switch.
    private func configureSessionIfNeeded() {
        guard !sessionConfigured else { return }
        sessionConfigured = true
        Self.audioSessionQueue.async {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try? session.setActive(true)
        }
    }

    enum SoundEffect: Hashable {
        case tap
        case pour
        case corkPop
        case splash
        case complete
        case celebrate
        case warning
        case overflow
    }

    /// Plays a sound effect using synthesis tuned to the fizzy-soda theme.
    func play(_ effect: SoundEffect) {
        guard progressStore.sfxEnabled else { return }

        let now = CACurrentMediaTime()
        if let last = lastPlayed[effect], now - last < effect.minimumGap { return }
        lastPlayed[effect] = now

        configureSessionIfNeeded()

        switch effect {
        case .tap:
            // Soft bubble pop — light and fizzy
            synthesizeBubblePop(frequency: 520, duration: 0.055, volume: 0.55)
        case .pour:
            // Short liquid blip (backup; main pour uses playPourLoop)
            synthesizeBubblePop(frequency: 380, duration: 0.07, volume: 0.75)
        case .corkPop:
            // Sharp soda bottle uncork — quick high pop + short air hiss
            synthesizeCorkPop()
        case .splash:
            // Liquid impact thud
            synthesizeBubblePop(frequency: 260, duration: 0.09, volume: 0.5)
        case .complete:
            // Gentle ascending two-tone chime — like a bottle filling up cleanly
            synthesizeCompleteTone()
        case .celebrate:
            // Bubbly ascending arpeggio
            synthesizeCelebrate()
        case .warning:
            // Low fizzy buzz — carbonation warning
            synthesizeBubblePop(frequency: 180, duration: 0.12, volume: 0.45)
        case .overflow:
            // Rapid fizz burst — soda foaming over
            synthesizeOverflow()
        }
    }

    // MARK: - Sound Synthesis Helpers

    /// Synthesises a short pitched bubble pop with exponential decay.
    private func synthesizeBubblePop(frequency: Float, duration: Float, volume: Float) {
        let sampleRate: Double = 44100
        let frameCount = Int(sampleRate * Double(duration))
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return }
        buffer.frameLength = AVAudioFrameCount(frameCount)

        let data = buffer.floatChannelData![0]
        let decayRate = 12.0 / Double(duration)   // faster decay = poppier
        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let env = exp(-decayRate * t)
            let wave = sin(2 * .pi * Double(frequency) * t)
            // Add a subtle pitch drop (bubble rising to surface)
            let pitchDrop = sin(2 * .pi * Double(frequency) * t * (1.0 - t * 0.6))
            data[i] = Float((wave * 0.4 + pitchDrop * 0.6) * env * Double(volume))
        }

        playSynthBuffer(buffer)
    }

    /// Pure wooden cork suction pop ("thwop" / "plop") when a bottle seals.
    /// Purely acoustic and punchy with zero bell/chime or metallic ringing.
    private func synthesizeCorkPop() {
        let sampleRate: Double = 44100
        let duration: Double = 0.09
        let frameCount = Int(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return }
        buffer.frameLength = AVAudioFrameCount(frameCount)

        let data = buffer.floatChannelData![0]
        for i in 0..<frameCount {
            let t = Double(i) / sampleRate

            // 1. Acoustic suction pop: quick downward pitch sweep 520 Hz → 140 Hz
            let sweepFreq = max(140.0, 520.0 - 5800.0 * t)
            let sweepPhase = 2 * .pi * sweepFreq * t
            let popEnv = exp(-48.0 * t)
            let pop = sin(sweepPhase) * popEnv * 0.85

            // 2. Warm wooden bottle-neck body thump (130 Hz punch)
            let thumpPhase = 2 * .pi * 130.0 * t
            let thumpEnv = exp(-55.0 * t)
            let thump = sin(thumpPhase) * thumpEnv * 0.40

            data[i] = Float(pop + thump)
        }

        playSynthBuffer(buffer)
    }

    /// Two ascending crystalline bell tones for special celebrations.
    private func synthesizeCompleteTone() {
        let sampleRate: Double = 44100
        let noteDuration: Double = 0.12
        let frameCount = Int(sampleRate * noteDuration * 2)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return }
        buffer.frameLength = AVAudioFrameCount(frameCount)

        let data = buffer.floatChannelData![0]
        let freqs: [Double] = [1046.5, 1318.5]  // C6 → E6 (pure celebratory third)
        let noteSamples = Int(sampleRate * noteDuration)

        for noteIdx in 0..<2 {
            let freq = freqs[noteIdx]
            let offset = noteIdx * noteSamples
            for i in 0..<noteSamples where (offset + i) < frameCount {
                let t = Double(i) / sampleRate
                let env = sin(.pi * t / noteDuration) * exp(-4.0 * t)
                let wave = sin(2 * .pi * freq * t) * 0.55 + sin(4 * .pi * freq * t) * 0.18
                data[offset + i] = Float(wave * env * 0.45)
            }
        }

        playSynthBuffer(buffer)
    }

    /// Bubbly ascending arpeggio for level complete.
    private func synthesizeCelebrate() {
        let sampleRate: Double = 44100
        let noteDur: Double = 0.09
        let notes: [Double] = [523.25, 659.25, 783.99, 1046.5]  // C5 E5 G5 C6
        let totalFrames = Int(sampleRate * (noteDur * Double(notes.count) + 0.05))
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(totalFrames)) else { return }
        buffer.frameLength = AVAudioFrameCount(totalFrames)

        let data = buffer.floatChannelData![0]
        for i in 0..<totalFrames { data[i] = 0 }

        let noteSamples = Int(sampleRate * noteDur)
        for (noteIdx, freq) in notes.enumerated() {
            let offset = noteIdx * noteSamples
            for i in 0..<noteSamples where (offset + i) < totalFrames {
                let t = Double(i) / sampleRate
                let env = sin(.pi * t / noteDur) * exp(-2.5 * t)
                // Mix in a harmonic for a "sparkle" quality
                let wave = sin(2 * .pi * freq * t) * 0.6 + sin(4 * .pi * freq * t) * 0.15
                data[offset + i] += Float(wave * env * 0.45)
            }
        }

        playSynthBuffer(buffer)
    }

    /// Rapid fizzy burst — soda foaming over the rim.
    private func synthesizeOverflow() {
        let sampleRate: Double = 44100
        let duration: Double = 0.18
        let frameCount = Int(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return }
        buffer.frameLength = AVAudioFrameCount(frameCount)

        let data = buffer.floatChannelData![0]
        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            // Rapid amplitude modulation → "fizzing" texture
            let fizz = Float.random(in: -1...1)
            let mod = sin(2 * .pi * 45 * t)  // 45 Hz modulation = fast fizz
            let env = exp(-5 * t)
            data[i] = Float(Double(fizz) * (0.5 + 0.5 * mod) * env * 0.5)
        }

        playSynthBuffer(buffer)
    }

    /// Plays a PCM buffer efficiently using the persistent synthesis engine.
    private func playSynthBuffer(_ buffer: AVAudioPCMBuffer) {
        if synthEngine == nil {
            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
            engine.mainMixerNode.outputVolume = 1.0
            try? engine.start()
            self.synthEngine = engine
            self.synthPlayer = player
        } else if let engine = synthEngine, !engine.isRunning {
            try? engine.start()
        }

        guard let player = synthPlayer, let engine = synthEngine, engine.isRunning else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    // MARK: - Pour Loop

    /// Plays the bundled liquid-pour audio file as a seamless loop.
    /// Falls back to synthesised noise if the file is not in the bundle.
    func playPourLoop() {
        guard progressStore.sfxEnabled else { return }
        // Already running — don't restart
        if let engine = pourEngine, engine.isRunning { return }
        if let player = pourPlayer, player.isPlaying { return }

        configureSessionIfNeeded()

        // --- Preferred path: use the real audio file ---
        if let url = Bundle.main.url(forResource: "liquid_pour_loop", withExtension: "mp3")
            ?? Bundle.main.url(forResource: "liquid_pour_loop", withExtension: "wav")
            ?? Bundle.main.url(forResource: "liquid_pour_loop", withExtension: "caf") {

            pourPlaybackToken += 1
            let token = pourPlaybackToken
            // AVAudioPlayer preparation can activate the audio session on some
            // devices. Prepare and start it away from the main/UI thread, then
            // return only the already-playing player to the scene for fading.
            Self.audioSessionQueue.async { [weak self] in
                guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
                player.numberOfLoops = -1
                player.volume = 0
                player.prepareToPlay()
                player.play()

                DispatchQueue.main.async {
                    guard let self, self.pourPlaybackToken == token else {
                        player.stop()
                        return
                    }
                    self.pourPlayer = player
                    self.fadeInPourPlayer(player)
                }
            }
            return
        }

        // --- Fallback path: synthesise noise if no file is bundled ---
        let engine = AVAudioEngine()
        let sampleRate: Double = 44100
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        var phase: Float = 0
        let noiseNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let phaseStep = Float(2 * Double.pi * 7.0 / sampleRate)
            for frame in 0..<Int(frameCount) {
                phase += phaseStep
                if phase > 2 * .pi { phase -= 2 * .pi }
                let white = Float.random(in: -1...1)
                let gurgle = (sin(phase) * 0.18) + 0.82
                for buffer in ablPointer {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[frame] = white * gurgle
                }
            }
            return noErr
        }

        let eq = AVAudioUnitEQ(numberOfBands: 4)
        eq.bands[0].filterType = .highPass;  eq.bands[0].frequency = 120;  eq.bands[0].bypass = false
        eq.bands[1].filterType = .lowPass;   eq.bands[1].frequency = 3500; eq.bands[1].bypass = false
        eq.bands[2].filterType = .parametric; eq.bands[2].frequency = 600; eq.bands[2].bandwidth = 1.8; eq.bands[2].gain = 10.0; eq.bands[2].bypass = false
        eq.bands[3].filterType = .parametric; eq.bands[3].frequency = 1800; eq.bands[3].bandwidth = 2.0; eq.bands[3].gain = 4.0; eq.bands[3].bypass = false

        engine.attach(noiseNode)
        engine.attach(eq)
        engine.connect(noiseNode, to: eq, format: format)
        engine.connect(eq, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0

        do { try engine.start() } catch { return }
        pourEngine = engine

        pourFadeTimer?.invalidate()
        let targetVol = pourTargetVolume
        let steps = 20
        let stepTime = 0.10 / Double(steps)
        var tick = 0
        pourFadeTimer = Timer.scheduledTimer(withTimeInterval: stepTime, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            tick += 1
            self.pourEngine?.mainMixerNode.outputVolume = targetVol * Float(tick) / Float(steps)
            if tick >= steps { timer.invalidate() }
        }
    }

    /// Fades out and stops the pour sound (both file player and synthesised engine).
    /// Idempotent — safe to call when nothing is playing.
    func stopPourLoop(fadeDuration: TimeInterval = 0.18) {
        // Stops a delayed background prepare from reviving a loop after the
        // bottle has already landed.
        pourPlaybackToken += 1
        pourFadeTimer?.invalidate()

        // --- File player path ---
        if let player = pourPlayer, player.isPlaying {
            let startVol = player.volume
            let steps: Float = 20
            let stepTime = fadeDuration / Double(steps)
            var tick: Float = 0
            pourFadeTimer = Timer.scheduledTimer(withTimeInterval: stepTime, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                tick += 1
                let vol = max(0, startVol * (1 - tick / steps))
                self.pourPlayer?.volume = vol
                if tick >= steps {
                    timer.invalidate()
                    self.pourPlayer?.stop()
                    self.pourPlayer = nil
                }
            }
            return
        }

        // --- Synthesised engine path ---
        guard let engine = pourEngine, engine.isRunning else { return }
        let startVol = engine.mainMixerNode.outputVolume
        let steps: Float = 20
        let stepTime = fadeDuration / Double(steps)
        var tick: Float = 0
        pourFadeTimer = Timer.scheduledTimer(withTimeInterval: stepTime, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            tick += 1
            let vol = max(0, startVol * (1 - tick / steps))
            self.pourEngine?.mainMixerNode.outputVolume = vol
            if tick >= steps {
                timer.invalidate()
                self.pourEngine?.stop()
                self.pourEngine = nil
            }
        }
    }

    private func fadeInPourPlayer(_ player: AVAudioPlayer) {
        pourFadeTimer?.invalidate()
        let target: Float = 1.0
        let steps = 24
        let stepTime = 0.12 / Double(steps)
        var tick = 0
        pourFadeTimer = Timer.scheduledTimer(withTimeInterval: stepTime, repeats: true) { [weak self, weak player] timer in
            guard let self, let player, self.pourPlayer === player else {
                timer.invalidate()
                return
            }
            tick += 1
            player.volume = target * Float(tick) / Float(steps)
            if tick >= steps { timer.invalidate() }
        }
    }
}

private extension AudioService.SoundEffect {
    /// How close together this effect may repeat. Taps are quick and want to
    /// keep up with the player; a fanfare that fired twice would sound broken.
    var minimumGap: TimeInterval {
        switch self {
        case .tap:       return 0.04
        case .pour,
             .splash:    return 0.10
        case .corkPop,
             .complete,
             .warning,
             .overflow:  return 0.14
        case .celebrate: return 1.0
        }
    }
}
