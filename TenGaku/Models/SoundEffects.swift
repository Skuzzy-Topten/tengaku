import AVFoundation
import Foundation
import SwiftUI

/// Short UI sounds, synthesized in the app as soft music-box, marimba and bubble tones.
/// To replace one, add a file named `sfx-<name>` (.caf, .wav, .aif or .m4a) anywhere in
/// the project and it's used instead.
///
/// Sounds use the `.ambient` audio session: they mix with the user's music, and they're
/// silent when the ring switch is off.
enum SoundEffect: String, CaseIterable {
    /// Marking something learned: a rising two-note "pi-ping".
    case learned
    /// Unmarking, and small taps: a soft bubble "plip".
    case tap
    /// Saving a bookmark: a bouncy "bloop" with a sparkle.
    case bookmark
    /// Removing a bookmark: a falling "bloop".
    case unbookmark
    /// Switching tabs and picking options: a tiny wooden tick.
    case select
    /// Turning a switch or pill on.
    case toggleOn
    /// Turning a switch or pill off.
    case toggleOff
    /// Main buttons like Study, Next and Play: a light "pop".
    case press
    /// A new quiz question sliding in: a soft airy swish.
    case swish
    /// Right answer: a bright three-note bell arpeggio.
    case correct
    /// Wrong answer: a gentle, cartoony "bwoop".
    case wrong
    /// Tapping something locked: a cute "nuh-uh".
    case locked
    /// A conversation unlocking: a music-box run up with a shimmer.
    case unlock
    /// A goal reached or a perfect quiz: a sparkly fanfare.
    case celebrate
    /// The day's streak extended: a rising whoosh into a bell.
    case streak
}

enum SoundEffects {
    static let enabledKey = "soundEffectsEnabled"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    static func play(_ effect: SoundEffect) {
        guard isEnabled else { return }
        Engine.shared.play(effect)
    }
}

// MARK: - Playback

private final class Engine {
    static let shared = Engine()

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: Synth.sampleRate, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var buffers: [SoundEffect: AVAudioPCMBuffer] = [:]
    private var lastPlayed: [SoundEffect: Date] = [:]

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)

        // A few voices so overlapping sounds (a tap and a celebration) both play.
        for _ in 0..<6 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.mainMixerNode.outputVolume = 0.7
        engine.prepare()

        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            self?.restart()
        }
    }

    func play(_ effect: SoundEffect) {
        // Ignore rapid repeats of the same sound, e.g. from fast scrolling or double taps.
        let now = Date()
        if let last = lastPlayed[effect], now.timeIntervalSince(last) < 0.05 { return }
        lastPlayed[effect] = now

        guard startIfNeeded(), let buffer = buffer(for: effect) else { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    private func startIfNeeded() -> Bool {
        if engine.isRunning { return true }
        try? AVAudioSession.sharedInstance().setActive(true)
        return (try? engine.start()) != nil
    }

    private func restart() {
        players.forEach { $0.stop() }
        _ = startIfNeeded()
    }

    private func buffer(for effect: SoundEffect) -> AVAudioPCMBuffer? {
        if let cached = buffers[effect] { return cached }
        let made = customBuffer(for: effect) ?? makeBuffer(Synth.render(effect))
        buffers[effect] = made
        return made
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: samples.count) }
        return buffer
    }

    /// A bundled `sfx-<name>` file, converted to the engine's format.
    private func customBuffer(for effect: SoundEffect) -> AVAudioPCMBuffer? {
        let name = "sfx-\(effect.rawValue)"
        guard let url = ["caf", "wav", "aif", "m4a"].lazy
                .compactMap({ Bundle.main.url(forResource: name, withExtension: $0) }).first,
              let file = try? AVAudioFile(forReading: url),
              let source = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: source)) != nil,
              let converter = AVAudioConverter(from: file.processingFormat, to: format)
        else { return nil }

        let ratio = format.sampleRate / file.processingFormat.sampleRate
        let capacity = AVAudioFrameCount(Double(source.frameLength) * ratio) + 1024
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var fed = false
        var error: NSError?
        _ = converter.convert(to: output, error: &error) { _, status in
            if fed { status.pointee = .endOfStream; return nil }
            fed = true
            status.pointee = .haveData
            return source
        }
        return error == nil ? output : nil
    }
}

// MARK: - Synthesis

/// Tiny additive synth. Every sound is built from short notes with a quick attack
/// and an exponential decay, which is what makes them feel soft and "toy-like".
private enum Synth {
    static let sampleRate: Double = 44_100

    enum Timbre {
        /// Pure sine: round and bubbly.
        case bubble
        /// Sine with a quiet 4th harmonic: wooden, marimba-like.
        case marimba
        /// Sine with bell partials: sparkly, music-box-like.
        case bell
        /// Soft triangle: warm and cartoony.
        case soft
    }

    struct Note {
        var at: Double
        var freq: Double
        /// Frequency at the end of the note, for pitch slides.
        var toFreq: Double? = nil
        var length: Double
        var timbre: Timbre = .bell
        var gain: Float = 0.5
        /// Higher is a shorter, plucky decay.
        var decay: Double = 9
        /// Vibrato depth as a fraction of the pitch.
        var wobble: Double = 0
    }

    static func render(_ effect: SoundEffect) -> [Float] {
        switch effect {
        case .learned:
            return mix([
                Note(at: 0, freq: note(.c, 6), length: 0.18, timbre: .marimba, gain: 0.45, decay: 14),
                Note(at: 0.07, freq: note(.g, 6), length: 0.35, timbre: .bell, gain: 0.45, decay: 8),
                Note(at: 0.07, freq: note(.g, 7), length: 0.25, timbre: .bubble, gain: 0.06, decay: 12),
            ])
        case .tap:
            return mix([
                Note(at: 0, freq: 700, toFreq: 1_150, length: 0.07, timbre: .bubble, gain: 0.35, decay: 30),
            ])
        case .bookmark:
            return mix([
                Note(at: 0, freq: 380, toFreq: 950, length: 0.12, timbre: .bubble, gain: 0.5, decay: 16),
                Note(at: 0.08, freq: note(.e, 7), length: 0.22, timbre: .bell, gain: 0.16, decay: 14),
                Note(at: 0.12, freq: note(.b, 7), length: 0.2, timbre: .bell, gain: 0.1, decay: 16),
            ])
        case .unbookmark:
            return mix([
                Note(at: 0, freq: 820, toFreq: 360, length: 0.13, timbre: .bubble, gain: 0.4, decay: 18),
            ])
        case .select:
            return mix([
                Note(at: 0, freq: note(.e, 6), length: 0.06, timbre: .marimba, gain: 0.22, decay: 45),
            ])
        case .toggleOn:
            return mix([
                Note(at: 0, freq: note(.a, 5), length: 0.07, timbre: .marimba, gain: 0.3, decay: 30),
                Note(at: 0.05, freq: note(.e, 6), length: 0.12, timbre: .marimba, gain: 0.3, decay: 22),
            ])
        case .toggleOff:
            return mix([
                Note(at: 0, freq: note(.e, 6), length: 0.07, timbre: .marimba, gain: 0.25, decay: 30),
                Note(at: 0.05, freq: note(.a, 5), length: 0.12, timbre: .marimba, gain: 0.25, decay: 22),
            ])
        case .press:
            return mix([
                Note(at: 0, freq: 520, toFreq: 880, length: 0.09, timbre: .bubble, gain: 0.4, decay: 24),
                Note(at: 0, freq: note(.a, 6), length: 0.08, timbre: .marimba, gain: 0.08, decay: 35),
            ])
        case .swish:
            return mix([
                Note(at: 0, freq: 1_600, toFreq: 2_600, length: 0.14, timbre: .bubble, gain: 0.05, decay: 10, wobble: 0.08),
                Note(at: 0.02, freq: 1_100, toFreq: 1_900, length: 0.12, timbre: .bubble, gain: 0.04, decay: 12, wobble: 0.1),
            ])
        case .correct:
            return mix([
                Note(at: 0, freq: note(.e, 6), length: 0.25, timbre: .bell, gain: 0.35, decay: 10),
                Note(at: 0.07, freq: note(.gSharp, 6), length: 0.25, timbre: .bell, gain: 0.35, decay: 10),
                Note(at: 0.14, freq: note(.b, 6), length: 0.5, timbre: .bell, gain: 0.4, decay: 6),
                Note(at: 0.14, freq: note(.e, 7), length: 0.4, timbre: .bubble, gain: 0.08, decay: 8),
            ])
        case .wrong:
            return mix([
                Note(at: 0, freq: 330, toFreq: 290, length: 0.14, timbre: .soft, gain: 0.35, decay: 12, wobble: 0.02),
                Note(at: 0.13, freq: 260, toFreq: 190, length: 0.24, timbre: .soft, gain: 0.35, decay: 8, wobble: 0.03),
            ])
        case .locked:
            return mix([
                Note(at: 0, freq: note(.d, 5), length: 0.09, timbre: .soft, gain: 0.3, decay: 22),
                Note(at: 0.1, freq: note(.a, 4), length: 0.14, timbre: .soft, gain: 0.3, decay: 16),
            ])
        case .unlock:
            let run: [(Pitch, Int)] = [(.c, 6), (.e, 6), (.g, 6), (.b, 6), (.d, 7), (.g, 7)]
            return mix(
                run.enumerated().map { index, pitch in
                    Note(at: 0.055 * Double(index), freq: note(pitch.0, pitch.1), length: 0.4, timbre: .bell, gain: 0.26, decay: 9)
                } + [
                    Note(at: 0.33, freq: note(.c, 8), length: 0.6, timbre: .bubble, gain: 0.05, decay: 5, wobble: 0.01),
                ]
            )
        case .celebrate:
            let arpeggio: [(Pitch, Int)] = [(.c, 6), (.e, 6), (.g, 6), (.c, 7)]
            var notes = arpeggio.enumerated().map { index, pitch in
                Note(at: 0.08 * Double(index), freq: note(pitch.0, pitch.1), length: 0.35, timbre: .bell, gain: 0.32, decay: 8)
            }
            // Final chord, then a shimmer of tiny high bells.
            notes += [
                Note(at: 0.34, freq: note(.e, 6), length: 0.9, timbre: .bell, gain: 0.22, decay: 3.5),
                Note(at: 0.34, freq: note(.g, 6), length: 0.9, timbre: .bell, gain: 0.22, decay: 3.5),
                Note(at: 0.34, freq: note(.c, 7), length: 0.9, timbre: .bell, gain: 0.26, decay: 3.5),
                Note(at: 0.34, freq: note(.c, 5), length: 0.6, timbre: .marimba, gain: 0.2, decay: 6),
            ]
            let sparkles: [(Pitch, Int)] = [(.g, 7), (.e, 7), (.c, 8), (.g, 7), (.e, 8)]
            notes += sparkles.enumerated().map { index, pitch in
                Note(at: 0.42 + 0.06 * Double(index), freq: note(pitch.0, pitch.1), length: 0.2, timbre: .bell, gain: 0.07, decay: 16)
            }
            return mix(notes)
        case .streak:
            return mix([
                Note(at: 0, freq: 300, toFreq: 1_300, length: 0.22, timbre: .bubble, gain: 0.12, decay: 4, wobble: 0.05),
                Note(at: 0.2, freq: note(.g, 6), length: 0.6, timbre: .bell, gain: 0.38, decay: 5),
                Note(at: 0.2, freq: note(.d, 7), length: 0.5, timbre: .bell, gain: 0.14, decay: 6),
            ])
        }
    }

    // MARK: Helpers

    enum Pitch: Int {
        case c = 0, cSharp, d, dSharp, e, f, fSharp, g, gSharp, a, aSharp, b
    }

    /// Equal-tempered frequency, with A4 = 440 Hz.
    static func note(_ pitch: Pitch, _ octave: Int) -> Double {
        let semitonesFromA4 = Double(pitch.rawValue - 9 + (octave - 4) * 12)
        return 440 * pow(2, semitonesFromA4 / 12)
    }

    static func mix(_ notes: [Note]) -> [Float] {
        let end = notes.map { $0.at + $0.length }.max() ?? 0
        var out = [Float](repeating: 0, count: Int(end * sampleRate) + 1)

        for note in notes {
            let start = Int(note.at * sampleRate)
            let count = Int(note.length * sampleRate)
            var phase = 0.0
            for i in 0..<count {
                let t = Double(i) / sampleRate
                let progress = t / note.length
                var freq = note.freq
                if let to = note.toFreq {
                    // Exponential slide sounds more natural than a linear one.
                    freq = note.freq * pow(to / note.freq, progress)
                }
                if note.wobble > 0 {
                    freq *= 1 + note.wobble * sin(2 * .pi * 7 * t)
                }
                phase += 2 * .pi * freq / sampleRate

                let attack = min(t / 0.004, 1)
                let release = min((note.length - t) / 0.015, 1)
                let envelope = attack * exp(-note.decay * t) * release
                let value = wave(note.timbre, phase: phase, t: t) * envelope
                out[start + i] += Float(value) * note.gain
            }
        }

        // Soft limiter so stacked notes never clip harshly.
        return out.map { tanh($0 * 1.2) / 1.2 }
    }

    static func wave(_ timbre: Timbre, phase: Double, t: Double) -> Double {
        switch timbre {
        case .bubble:
            return sin(phase)
        case .marimba:
            // The 4th harmonic fades fast, giving a wooden "tok" at the start.
            return sin(phase) + 0.25 * exp(-60 * t) * sin(4 * phase)
        case .bell:
            return sin(phase)
                + 0.35 * exp(-8 * t) * sin(2.76 * phase)
                + 0.15 * exp(-14 * t) * sin(5.4 * phase)
        case .soft:
            // Triangle wave, slightly rounded.
            let x = phase.truncatingRemainder(dividingBy: 2 * .pi) / (2 * .pi)
            let triangle = 4 * abs(x - 0.5) - 1
            return 0.8 * triangle + 0.2 * sin(phase)
        }
    }
}

// MARK: - SwiftUI helpers


extension View {
    /// Plays a sound when the view is tapped, without taking over its own tap handling.
    func tapSound(_ effect: SoundEffect = .press) -> some View {
        simultaneousGesture(TapGesture().onEnded { SoundEffects.play(effect) })
    }

    /// A rising tick when `isOn` turns on, a falling one when it turns off.
    func toggleSound(_ isOn: Bool) -> some View {
        onChange(of: isOn) { _, new in SoundEffects.play(new ? .toggleOn : .toggleOff) }
    }

    /// A soft tick whenever `value` changes, for pickers, steppers and selections.
    func selectSound<V: Equatable>(on value: V) -> some View {
        onChange(of: value) { SoundEffects.play(.select) }
    }
}
