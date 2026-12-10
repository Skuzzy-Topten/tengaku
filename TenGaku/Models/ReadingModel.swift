import AVFoundation
import Combine
import Foundation

/// One word or piece of punctuation in a passage.
/// - `t`: the text as written (行きました)
/// - `r`: reading in hiragana, when the text has kanji (いきました)
/// - `l`: dictionary form to look up, when it differs from the text (行く)
/// - `m`: meaning, for words that aren't in the vocabulary files (names, particles…)
struct ReadingToken: Codable, Hashable {
    let text: String
    let reading: String?
    let lookup: String?
    let meaning: String?

    enum CodingKeys: String, CodingKey {
        case text = "t", reading = "r", lookup = "l", meaning = "m"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        // "r": "" (punctuation) or a reading equal to the text (particles, kana) means no furigana.
        let r = try c.decodeIfPresent(String.self, forKey: .reading)
        reading = (r?.isEmpty ?? true) || r == text ? nil : r
        let l = try c.decodeIfPresent(String.self, forKey: .lookup)
        lookup = (l?.isEmpty ?? true) || l == text ? nil : l
        let m = try c.decodeIfPresent(String.self, forKey: .meaning)
        meaning = (m?.isEmpty ?? true) ? nil : m
    }

    var spoken: String { reading ?? text }
}

struct ReadingSentence: Codable, Hashable {
    let tokens: [ReadingToken]
    let english: String

    var text: String { tokens.map(\.text).joined() }
    var spoken: String { tokens.map(\.spoken).joined() }
}

struct ReadingQuestion: Codable, Hashable {
    let question: String
    let questionReading: String?
    let questionEnglish: String?
    let options: [String]
    /// Index of the correct option.
    let answer: Int
    /// Sentence (0-based) where the answer can be found.
    let sentence: Int?
    let explanation: String?

    enum CodingKeys: String, CodingKey {
        case question, options, answer, sentence, explanation
        case questionReading = "question_reading"
        case questionEnglish = "question_english"
    }
}

struct ReadingPassage: Codable, Identifiable {
    let id: String
    let title: String
    let titleJapanese: String?
    let topic: String
    let sentences: [ReadingSentence]
    let questions: [ReadingQuestion]

    enum CodingKeys: String, CodingKey {
        case id, title, topic, sentences, questions
        case titleJapanese = "title_japanese"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        titleJapanese = try c.decodeIfPresent(String.self, forKey: .titleJapanese)
        // A missing topic shouldn't hide the whole level.
        topic = try c.decodeIfPresent(String.self, forKey: .topic) ?? "General"
        sentences = try c.decode([ReadingSentence].self, forKey: .sentences)
        questions = try c.decodeIfPresent([ReadingQuestion].self, forKey: .questions) ?? []
    }

    var characterCount: Int { sentences.reduce(0) { $0 + $1.text.count } }
}

struct ReadingData: Codable {
    let level: String
    let type: String?
    let description: String?
    let count: Int?
    let passages: [ReadingPassage]
}

enum ReadingLoader {
    /// Loads `n5_reading.json` … `n1_reading.json`. Empty when the file doesn't exist yet.
    static func load(level: String) -> [ReadingPassage] {
        let resource = "\(level.lowercased())_reading"
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else {
            return []
        }
        do {
            return try JSONDecoder().decode(ReadingData.self, from: data).passages
        } catch {
            // Shows exactly which passage / field is wrong in the Xcode console.
            print("⚠️ \(resource).json couldn't be read: \(error)")
            return []
        }
    }
}

// MARK: - Word lookup

/// What the tap-to-lookup card shows for a word.
struct WordEntry {
    let written: String
    let reading: String
    let meaning: String
    let type: String?
    let level: String?
    /// The vocabulary word, when the dictionary form is in the app's data.
    let item: VocabularyItem?
}

enum WordLookup {
    private struct Hit {
        let item: VocabularyItem
        let level: String
    }

    /// Every vocabulary word keyed by its kanji and its hiragana. Easier levels win ties.
    private static let table: [String: Hit] = {
        var table: [String: Hit] = [:]
        for level in ["N5", "N4", "N3", "N2", "N1"] {
            for item in VocabularyLoader.load(level: level) {
                for key in [item.kanji, item.hiragana].compactMap({ $0 }) where !key.isEmpty && table[key] == nil {
                    table[key] = Hit(item: item, level: level)
                }
            }
        }
        return table
    }()

    /// The entry for a token, or nil when it isn't a word you can look up (punctuation, bare particles).
    static func entry(for token: ReadingToken) -> WordEntry? {
        let key = token.lookup ?? token.text
        if let hit = table[key] {
            return WordEntry(
                written: hit.item.kanji ?? hit.item.hiragana,
                reading: hit.item.hiragana,
                meaning: hit.item.english,
                type: hit.item.type,
                level: hit.level,
                item: hit.item
            )
        }
        guard let meaning = token.meaning else { return nil }
        return WordEntry(
            written: key,
            reading: token.lookup == nil ? token.spoken : key,
            meaning: meaning,
            type: nil, level: nil, item: nil
        )
    }
}

// MARK: - Audio

/// Reads sentences aloud one after another, publishing which one is speaking.
@MainActor
final class SentencePlayer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var currentLine: Int?
    @Published private(set) var isPlaying = false

    private let synthesizer = AVSpeechSynthesizer()
    private var lines: [String] = []
    private var queue: [Int] = []

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func load(_ lines: [String]) {
        stop()
        self.lines = lines
    }

    func playAll() {
        synthesizer.stopSpeaking(at: .immediate)
        queue = Array(lines.indices)
        isPlaying = true
        speakNext()
    }

    func stop() {
        queue = []
        isPlaying = false
        currentLine = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func speakNext() {
        guard !queue.isEmpty else {
            isPlaying = false
            currentLine = nil
            return
        }
        let index = queue.removeFirst()
        let utterance = AVSpeechUtterance(string: lines[index])
        utterance.voice = AVSpeechSynthesisVoice(language: "ja-JP")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        utterance.postUtteranceDelay = 0.3
        currentLine = index
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard self.isPlaying else { return }
            self.speakNext()
        }
    }
}
