import Foundation

/// Rules for unlocking conversations. Within a level, conversations open in order:
/// the first few are always open, the rest unlock in four groups as the learner's
/// progress in that level (vocabulary + grammar + kanji combined) passes each threshold.
/// Passing the level's unlock test opens every conversation in that level.
enum ConversationUnlocks {
    static let alwaysOpen = 3
    static let thresholds: [Double] = [0.10, 0.25, 0.50, 0.75]
    /// Share of unlock-test questions needed to pass.
    static let passMark = 0.8
    static let testedLevelsKey = "conversationTestedLevels"

    private static var idCache: [String: Set<String>] = [:]
    private static var countCache: [String: Int] = [:]

    static func conversationCount(level: String) -> Int {
        if let cached = countCache[level] { return cached }
        let count = ConversationLoader.load(level: level).count
        countCache[level] = count
        return count
    }

    /// Conversations open in a level for a given set of learned items.
    static func unlockedCount(level: String, learned: [String: Date], tested: Bool) -> Int {
        unlockedCount(
            total: conversationCount(level: level),
            progress: progress(level: level, learned: learned),
            tested: tested
        )
    }

    /// Learned-store ids for every vocabulary, grammar and kanji item in a level.
    static func itemIDs(level: String) -> Set<String> {
        if let cached = idCache[level] { return cached }
        let ids = Set(
            VocabularyLoader.load(level: level).map { "vocab-\($0.id)" }
                + GrammarLoader.load(level: level).map { "grammar-\($0.id)" }
                + KanjiLoader.load(level: level).map { "kanji-\($0.id)" }
        )
        idCache[level] = ids
        return ids
    }

    static func learnedCount(level: String, learned: [String: Date]) -> Int {
        let ids = itemIDs(level: level)
        return learned.keys.reduce(0) { $0 + (ids.contains($1) ? 1 : 0) }
    }

    /// Share of the level learned, 0...1. A level without study data counts as complete.
    static func progress(level: String, learned: [String: Date]) -> Double {
        let total = itemIDs(level: level).count
        guard total > 0 else { return 1 }
        return Double(learnedCount(level: level, learned: learned)) / Double(total)
    }

    /// Progress needed to open the conversation at `index`, or nil if it's always open.
    static func requiredProgress(index: Int, total: Int) -> Double? {
        guard index >= alwaysOpen else { return nil }
        let remaining = max(total - alwaysOpen, 1)
        let group = min((index - alwaysOpen) * thresholds.count / remaining, thresholds.count - 1)
        return thresholds[group]
    }

    static func isUnlocked(index: Int, total: Int, progress: Double, tested: Bool) -> Bool {
        guard !tested, let required = requiredProgress(index: index, total: total) else { return true }
        return progress >= required
    }

    static func unlockedCount(total: Int, progress: Double, tested: Bool) -> Int {
        (0..<total).filter { isUnlocked(index: $0, total: total, progress: progress, tested: tested) }.count
    }

    /// Items still to learn in the level to reach `required` progress.
    static func itemsNeeded(level: String, for required: Double, learned: [String: Date]) -> Int {
        let total = itemIDs(level: level).count
        let target = Int((required * Double(total)).rounded(.up))
        return max(target - learnedCount(level: level, learned: learned), 1)
    }

    // MARK: - Unlock test

    static func testedLevels(_ raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map(String.init))
    }

    static func addingTested(_ level: String, to raw: String) -> String {
        (testedLevels(raw).union([level])).sorted().joined(separator: ",")
    }

    /// A 10-question mix from the level: 4 vocabulary, 3 grammar, 3 kanji.
    static func makeTest(level: String) -> [QuizQuestion] {
        let vocabulary = QuizBuilder.makeVocabularyQuiz(from: VocabularyLoader.load(level: level), count: 4)
        let grammar = QuizBuilder.makeGrammarQuiz(from: GrammarLoader.load(level: level), count: 3)
        let kanji = QuizBuilder.makeKanjiQuiz(from: KanjiLoader.load(level: level), count: 3)
        return (vocabulary + grammar + kanji).shuffled()
    }

    /// Which level a learned-store id belongs to, if any.
    static func level(containing id: String) -> String? {
        ["N5", "N4", "N3", "N2", "N1"].first { itemIDs(level: $0).contains(id) }
    }
}
