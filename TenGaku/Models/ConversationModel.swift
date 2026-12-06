import AVFoundation
import Combine
import Foundation

struct ConversationLine: Codable, Hashable {
    let speaker: String
    let kanji: String
    let hiragana: String
    let romaji: String
    let english: String
}

struct ConversationItem: Codable, Identifiable {
    let id: String
    let title: String
    let titleJapanese: String?
    let situation: String
    let lines: [ConversationLine]
    let notes: String?

    enum CodingKeys: String, CodingKey {
        case id, title, situation, lines, notes
        case titleJapanese = "title_japanese"
    }

    /// Distinct speakers in order of first appearance; the first one sits on the left.
    var speakers: [String] {
        var seen = Set<String>()
        return lines.map(\.speaker).filter { seen.insert($0).inserted }
    }
}

struct ConversationData: Codable {
    let level: String
    let type: String
    let description: String
    let count: Int
    let conversations: [ConversationItem]
}

enum ConversationLoader {
    /// Loads the bundled conversation file for a level (e.g. "N5" -> "n5_conversation.json").
    /// Returns an empty array when no data file exists for that level yet.
    static func load(level: String) -> [ConversationItem] {
        let resource = "\(level.lowercased())_conversation"
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(ConversationData.self, from: data)
        else {
            return []
        }
        return decoded.conversations
    }
}

/// Reads a conversation aloud line by line, publishing which line is speaking
/// so the dialogue can highlight it. The second speaker gets a different voice
/// when the device has one, otherwise a slightly higher pitch.
@MainActor
final class ConversationPlayer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var currentLine: Int?
    @Published private(set) var isPlayingAll = false

    private let synthesizer = AVSpeechSynthesizer()
    private var lines: [ConversationLine] = []
    private var speakers: [String] = []
    private var queue: [Int] = []

    private lazy var voices: [AVSpeechSynthesisVoice] = {
        let japanese = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ja-JP" }
        return japanese.isEmpty ? [AVSpeechSynthesisVoice(language: "ja-JP")].compactMap { $0 } : japanese
    }()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func load(_ conversation: ConversationItem) {
        stop()
        lines = conversation.lines
        speakers = conversation.speakers
    }

    func playAll() {
        play(Array(lines.indices), all: true)
    }

    func playLine(_ index: Int) {
        play([index], all: false)
    }

    func stop() {
        queue = []
        isPlayingAll = false
        currentLine = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func play(_ indices: [Int], all: Bool) {
        queue = []
        synthesizer.stopSpeaking(at: .immediate)
        queue = indices
        isPlayingAll = all
        speakNext()
    }

    private func speakNext() {
        guard !queue.isEmpty else {
            isPlayingAll = false
            currentLine = nil
            return
        }
        let index = queue.removeFirst()
        guard lines.indices.contains(index) else { return speakNext() }
        let line = lines[index]
        let isSecond = (speakers.firstIndex(of: line.speaker) ?? 0) % 2 == 1

        let utterance = AVSpeechUtterance(string: line.hiragana)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        utterance.postUtteranceDelay = 0.35
        if isSecond && voices.count > 1 {
            utterance.voice = voices[1]
        } else {
            utterance.voice = voices.first
            if isSecond { utterance.pitchMultiplier = 1.2 }
        }
        currentLine = index
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.speakNext() }
    }
}
