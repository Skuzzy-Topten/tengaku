import Foundation

/// A short adaptive test that suggests where to start.
///
/// It starts at N5 and asks a few questions per level (words, grammar, kanji).
/// Passing a level moves up to the next one; the first level that isn't passed
/// is the suggested starting level. Nothing is marked learned or added to reviews.
enum Placement {
    static let levels = ["N5", "N4", "N3", "N2", "N1"]

    /// Questions per level and how many must be right to move up.
    static let questionsPerLevel = 4
    static let passMark = 3

    /// Last result, shown in Settings.
    static let resultKey = "placementLevel"
    static let dateKey = "placementDate"

    /// Every screen's level setting. The placement result is written to all of them.
    static let levelKeys = [
        "selectedLevel",              // Vocabulary
        "selectedGrammarLevel",
        "selectedKanjiLevel",
        "selectedConversationLevel",
        "selectedReadingLevel",
        "sentenceLevel",
        "conjugationLevel",
    ]

    /// Sets every tab and practice screen to `level`.
    static func apply(level: String) {
        let defaults = UserDefaults.standard
        for key in levelKeys {
            defaults.set(level, forKey: key)
        }
    }

    /// Records the result and sets every screen to it.
    static func save(result level: String) {
        apply(level: level)
        UserDefaults.standard.set(level, forKey: resultKey)
        UserDefaults.standard.set(Date(), forKey: dateKey)
    }

    /// When today's session has nothing new left at the current level, moves up a level.
    /// Only screens still on the finished level move, so a tab the learner set on
    /// purpose to another level stays where it is. Returns (from, to) when it moved.
    @discardableResult
    static func advanceIfFinished(learned: [String: Date]) -> (from: String, to: String)? {
        let defaults = UserDefaults.standard
        let current = defaults.string(forKey: "selectedLevel") ?? "N5"
        guard let index = levels.firstIndex(of: current), index + 1 < levels.count else { return nil }

        let learnedIDs = Set(learned.keys)
        let remaining = QuizBuilder.remainingNew(
            learnedIDs: learnedIDs,
            vocabulary: VocabularyLoader.load(level: current),
            kanji: KanjiLoader.load(level: current),
            grammar: GrammarLoader.load(level: current)
        )
        guard remaining == 0 else { return nil }

        let next = levels[index + 1]
        for key in levelKeys where (defaults.string(forKey: key) ?? "N5") == current {
            defaults.set(next, forKey: key)
        }
        return (current, next)
    }

    /// 2 word questions, 1 grammar and 1 kanji, multiple choice only.
    /// No listening, writing or typing, so it stays quick and works without sound.
    static func questions(for level: String) -> [QuizQuestion] {
        func usable(_ q: QuizQuestion) -> Bool {
            !q.isListening && q.writeKanji == nil && !q.typesAnswer && q.options.count >= 4
        }

        let vocab = QuizBuilder.makeVocabularyQuiz(from: VocabularyLoader.load(level: level), count: 8)
            .filter(usable).prefix(2)
        let grammar = QuizBuilder.makeGrammarQuiz(from: GrammarLoader.load(level: level), count: 4)
            .filter(usable).prefix(1)
        let kanji = QuizBuilder.makeKanjiQuiz(from: KanjiLoader.load(level: level), count: 6)
            .filter(usable).prefix(1)

        var set = Array(vocab) + Array(grammar) + Array(kanji)

        // A level with little grammar or kanji data: top up with more words.
        if set.count < questionsPerLevel {
            let extra = QuizBuilder.makeVocabularyQuiz(from: VocabularyLoader.load(level: level), count: 12)
                .filter(usable)
                .filter { q in !set.contains { $0.learnedID == q.learnedID } }
            set += extra.prefix(questionsPerLevel - set.count)
        }

        return set.shuffled().map { question in
            var q = question
            q.tracksProgress = false
            q.marksLearned = false
            // Kanji questions test reading the kanji, so don't give the reading away.
            if q.learnedID.hasPrefix("kanji-") && q.promptIsJapanese {
                q = QuizQuestion(
                    learnedID: q.learnedID, prompt: q.prompt, reading: nil, answer: q.answer,
                    options: q.options, speakText: nil, promptIsJapanese: true
                )
                q.tracksProgress = false
                q.marksLearned = false
            }
            q.promptTag = level
            return q
        }
    }

    /// Where to start, given how many were right at each level taken.
    /// The first level not passed; N1 if every level was passed.
    static func suggestedLevel(scores: [String: Int]) -> String {
        for level in levels {
            guard let score = scores[level] else { return level }
            if score < passMark { return level }
        }
        return "N1"
    }
}
