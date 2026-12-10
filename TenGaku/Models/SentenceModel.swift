import Foundation

/// One word, particle or punctuation mark in a practice sentence.
/// - `t`: text as written
/// - `r`: reading in hiragana, when the text has kanji
/// - `a`: other particles that are also correct here (へ / に)
/// - `w`: why this particle is used, shown after answering
struct SentenceToken: Codable, Hashable {
    let text: String
    let reading: String?
    let alternates: [String]?
    let why: String?

    enum CodingKeys: String, CodingKey {
        case text = "t", reading = "r", alternates = "a", why = "w"
    }

    var spoken: String { reading ?? text }
}

struct PracticeSentence: Codable, Identifiable {
    let id: String
    let tokens: [SentenceToken]
    let english: String
    /// Other word orders that are also correct, written out in full.
    let also: [String]?

    var text: String { tokens.map(\.text).joined() }
    var reading: String { tokens.map(\.spoken).joined() }

    /// A draggable piece: a word with its particles and punctuation attached (私は, 行きます。).
    struct Chunk: Identifiable, Hashable {
        let id: Int
        let text: String
        let reading: String
    }

    var chunks: [Chunk] {
        var groups: [[SentenceToken]] = []
        for token in tokens {
            if SentenceRules.attaches(token.text), !groups.isEmpty {
                groups[groups.count - 1].append(token)
            } else {
                groups.append([token])
            }
        }
        return groups.enumerated().map { index, group in
            Chunk(id: index, text: group.map(\.text).joined(), reading: group.map(\.spoken).joined())
        }
    }

    func isCorrect(_ built: String) -> Bool {
        built == text || (also ?? []).contains(built)
    }
}

struct SentenceData: Codable {
    let level: String
    let type: String
    let description: String
    let count: Int
    let sentences: [PracticeSentence]
}

enum SentenceLoader {
    /// Loads `n5_sentences.json` … `n1_sentences.json`. Empty when the file doesn't exist yet.
    static func load(level: String) -> [PracticeSentence] {
        let resource = "\(level.lowercased())_sentences"
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(SentenceData.self, from: data)
        else {
            return []
        }
        return decoded.sentences
    }
}

enum SentenceRules {
    /// Particles the drill can ask about.
    static let drillParticles = ["は", "が", "を", "に", "で", "へ", "と", "も"]

    /// Tokens that stick to the word before them when building chunks.
    private static let attaching: Set<String> = [
        "は", "が", "を", "に", "で", "へ", "と", "も", "の", "から", "まで", "や", "か", "ね", "よ",
        "です", "でした", "。", "、", "！", "？",
        // N4–N1 pieces that belong to the word before them (来て + から, 大切 + な)
        "な", "ので", "なので", "のに", "までに", "より", "よりも", "には", "では", "でも", "にも",
        "への", "での", "だけ", "だけは", "しか", "ほど", "こそ", "さえ", "でさえ", "とは", "ばかり",
        "でしょう", "のです", "だから",
    ]

    static func attaches(_ text: String) -> Bool { attaching.contains(text) }

    struct Rule {
        let use: String
        let example: String
    }

    static let rules: [String: Rule] = [
        "は": Rule(use: "Topic: what the sentence is about", example: "私は学生です"),
        "が": Rule(use: "Subject, new information; also with 好き, ある and いる", example: "猫がいます"),
        "を": Rule(use: "Object of the action; also the place you leave", example: "本を読みます"),
        "に": Rule(use: "Time, destination, where something is, or who you give to", example: "七時に起きます"),
        "で": Rule(use: "Where an action happens, or the means", example: "バスで行きます"),
        "へ": Rule(use: "Direction toward a place", example: "京都へ行きます"),
        "と": Rule(use: "With someone, or \"and\" between nouns", example: "友達と行きます"),
        "も": Rule(use: "Also / too; replaces は or が", example: "山田さんも学生です"),
    ]
}

enum SentenceDrill {
    /// Sentences with enough pieces to be worth ordering.
    static func wordOrderSet(level: String, count: Int = 8) -> [PracticeSentence] {
        Array(SentenceLoader.load(level: level).filter { $0.chunks.count >= 3 }.shuffled().prefix(count))
    }

    static func particleCount(level: String, particles: Set<String>) -> Int {
        SentenceLoader.load(level: level).filter { s in s.tokens.contains { particles.contains($0.text) } }.count
    }

    /// One blank per sentence: "図書館（　）本を読みます" with four particle options.
    static func particleQuiz(level: String, particles: Set<String>, count: Int = 10) -> [QuizQuestion] {
        var questions: [QuizQuestion] = []
        for sentence in SentenceLoader.load(level: level).shuffled() {
            let slots = sentence.tokens.indices.filter { particles.contains(sentence.tokens[$0].text) }
            guard let slot = slots.randomElement() else { continue }
            let token = sentence.tokens[slot]

            // Never offer a particle that would also be right.
            let accepted = Set([token.text] + (token.alternates ?? []))
            let wrong = SentenceRules.drillParticles.filter { !accepted.contains($0) }.shuffled().prefix(3)
            let prompt = sentence.tokens.enumerated()
                .map { $0.offset == slot ? "（　）" : $0.element.text }
                .joined()

            var question = QuizQuestion(
                learnedID: "particle-\(sentence.id)-\(slot)",
                prompt: prompt,
                reading: sentence.english,
                answer: token.text,
                options: ([token.text] + wrong).shuffled(),
                speakText: nil,
                promptIsJapanese: false
            )
            question.tracksProgress = false
            question.promptTag = "Particle"
            let rule = token.why ?? SentenceRules.rules[token.text].map { "\(token.text): \($0.use)" } ?? ""
            let alsoOK = token.alternates.map { " (\($0.joined(separator: "・")) also works here)" } ?? ""
            question.explanation = "\(sentence.text)\n\(rule)\(alsoOK)"
            question.answerSpeech = sentence.reading
            questions.append(question)
            if questions.count == count { break }
        }
        return questions
    }
}
