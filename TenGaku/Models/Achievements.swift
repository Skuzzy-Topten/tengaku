import Foundation
import SwiftUI

/// XP, levels and badges.
///
/// Everything is worked out from what the app already saves (learned items,
/// reviews and streak days), so existing progress counts straight away and
/// backups/restores carry it for free. Only the date each badge was first
/// earned is stored, so badges stay earned and the Achievements page can show when.
enum Achievements {

    // MARK: - XP

    /// XP for each kind of learned item, by id prefix.
    static let xpPerItem: [(prefix: String, xp: Int)] = [
        ("vocab-", 10),
        ("grammar-", 20),
        ("kanji-", 15),
        ("kana-", 5),
        ("conversation-", 25),
        ("reading-", 40),
        ("sentence-", 10),
    ]
    static let xpPerReview = 2
    static let xpPerStudyDay = 20

    struct Stats: Equatable {
        var vocabulary = 0
        var grammar = 0
        var kanji = 0
        var kana = 0
        var conversations = 0
        var readings = 0
        var sentences = 0
        var reviews = 0
        var studyDays = 0
        var bestStreak = 0
        var xp = 0
        /// Share of each level's vocabulary + grammar + kanji learned (0...1).
        var levelProgress: [String: Double] = [:]
    }

    static func stats(learned: LearnedStore, reviews: ReviewStore) -> Stats {
        stats(learnedDates: learned.learnedDates, reviewItems: reviews.items, bestStreak: learned.longestStreak)
    }

    static func stats(learnedDates: [String: Date], reviewItems: [String: ReviewItem], bestStreak: Int) -> Stats {
        var s = Stats()
        func count(_ prefix: String) -> Int { learnedDates.keys.filter { $0.hasPrefix(prefix) }.count }
        s.vocabulary = count("vocab-")
        s.grammar = count("grammar-")
        s.kanji = count("kanji-")
        s.kana = count("kana-")
        s.conversations = count("conversation-")
        s.readings = count("reading-")
        s.sentences = count("sentence-")
        s.reviews = reviewItems.values.reduce(0) { $0 + $1.reps }
        let calendar = Calendar.current
        s.studyDays = Set(learnedDates.values.map { calendar.startOfDay(for: $0) }).count
        s.bestStreak = bestStreak

        let itemXP = xpPerItem.reduce(0) { total, rule in total + count(rule.prefix) * rule.xp }
        s.xp = itemXP + s.reviews * xpPerReview + s.studyDays * xpPerStudyDay

        for level in Placement.levels {
            s.levelProgress[level] = ConversationUnlocks.progress(level: level, learned: learnedDates)
        }
        return s
    }

    // MARK: - Levels

    /// XP needed to reach `level` (level 1 starts at 0).
    /// Each level asks for 50 more XP than the last: 0, 100, 250, 450, 700…
    static func xpRequired(for level: Int) -> Int {
        guard level > 1 else { return 0 }
        let n = level - 1
        return 100 * n + 25 * n * (n - 1)
    }

    static func level(for xp: Int) -> Int {
        var level = 1
        while xpRequired(for: level + 1) <= xp { level += 1 }
        return level
    }

    /// Progress from the current level to the next (0...1).
    static func progressToNext(xp: Int) -> Double {
        let lvl = level(for: xp)
        let start = xpRequired(for: lvl)
        let end = xpRequired(for: lvl + 1)
        return Double(xp - start) / Double(max(end - start, 1))
    }

    /// A title for every five levels.
    static func title(for level: Int) -> String {
        switch level {
        case ..<5: return "Beginner · 初心者"
        case ..<10: return "Learner · 学習者"
        case ..<15: return "Student · 学生"
        case ..<20: return "Scholar · 学者"
        case ..<30: return "Expert · 達人"
        default: return "Master · 名人"
        }
    }

    // MARK: - Badges

    enum Category: String, CaseIterable {
        case words = "Words"
        case grammar = "Grammar"
        case kanji = "Kanji"
        case streaks = "Streaks"
        case practice = "Practice"
        case levels = "JLPT levels"
    }

    struct Badge: Identifiable {
        let id: String
        let group: Category
        let title: String
        let detail: String
        let symbol: String
        let tint: Color
        /// Current value and the target, for the progress bar on locked badges.
        let value: (Stats) -> Double
        let target: Double

        func isEarned(_ stats: Stats) -> Bool { value(stats) >= target }
        func progress(_ stats: Stats) -> Double { min(value(stats) / target, 1) }
    }

    private static func counted(_ id: String, _ group: Category, _ title: String, _ detail: String,
                                _ symbol: String, _ tint: Color, _ target: Int,
                                _ value: @escaping (Stats) -> Int) -> Badge {
        Badge(id: id, group: group, title: title, detail: detail, symbol: symbol, tint: tint,
              value: { Double(value($0)) }, target: Double(target))
    }

    static let badges: [Badge] = {
        var list: [Badge] = [
            counted("words-1", .words, "First word", "Learn your first word", "character.book.closed.fill", .blue, 1) { $0.vocabulary },
            counted("words-100", .words, "100 words", "Learn 100 words", "text.book.closed.fill", .blue, 100) { $0.vocabulary },
            counted("words-500", .words, "500 words", "Learn 500 words", "books.vertical.fill", .blue, 500) { $0.vocabulary },
            counted("words-1000", .words, "1,000 words", "Learn 1,000 words", "building.columns.fill", .blue, 1000) { $0.vocabulary },

            counted("grammar-10", .grammar, "Pattern finder", "Learn 10 grammar points", "puzzlepiece.fill", .purple, 10) { $0.grammar },
            counted("grammar-50", .grammar, "Sentence smith", "Learn 50 grammar points", "puzzlepiece.extension.fill", .purple, 50) { $0.grammar },
            counted("grammar-150", .grammar, "Grammar guru", "Learn 150 grammar points", "graduationcap.fill", .purple, 150) { $0.grammar },

            counted("kanji-10", .kanji, "First strokes", "Learn 10 kanji", "pencil.tip", .red, 10) { $0.kanji },
            counted("kanji-100", .kanji, "100 kanji", "Learn 100 kanji", "paintbrush.pointed.fill", .red, 100) { $0.kanji },
            counted("kanji-300", .kanji, "Brush master", "Learn 300 kanji", "seal.fill", .red, 300) { $0.kanji },
            counted("kana-46", .kanji, "Kana ready", "Learn 46 kana", "textformat.alt", .red, 46) { $0.kana },

            counted("streak-3", .streaks, "Warming up", "Study 3 days in a row", "flame", .orange, 3) { $0.bestStreak },
            counted("streak-7", .streaks, "7-day streak", "Study 7 days in a row", "flame.fill", .orange, 7) { $0.bestStreak },
            counted("streak-30", .streaks, "30-day streak", "Study 30 days in a row", "flame.circle.fill", .orange, 30) { $0.bestStreak },
            counted("streak-100", .streaks, "100-day streak", "Study 100 days in a row", "sun.max.fill", .orange, 100) { $0.bestStreak },

            counted("reviews-100", .practice, "Memory keeper", "Do 100 reviews", "rectangle.stack.fill", .teal, 100) { $0.reviews },
            counted("reviews-1000", .practice, "Iron memory", "Do 1,000 reviews", "brain.head.profile", .teal, 1000) { $0.reviews },
            counted("reading-1", .practice, "First read", "Finish a reading passage", "book.fill", .teal, 1) { $0.readings },
            counted("reading-10", .practice, "Bookworm", "Finish 10 reading passages", "books.vertical.circle.fill", .teal, 10) { $0.readings },
            counted("sentences-20", .practice, "Word builder", "Build 20 sentences", "square.stack.3d.up.fill", .teal, 20) { $0.sentences },
            counted("conversations-5", .practice, "Chatterbox", "Learn 5 conversations", "bubble.left.and.bubble.right.fill", .teal, 5) { $0.conversations },
        ]

        // Half and all of each level's vocabulary, grammar and kanji.
        for level in Placement.levels {
            list.append(Badge(id: "level-\(level)-half", group: .levels, title: "\(level) halfway",
                              detail: "Learn half of \(level)", symbol: "circle.lefthalf.filled", tint: .green,
                              value: { $0.levelProgress[level] ?? 0 }, target: 0.5))
            list.append(Badge(id: "level-\(level)-done", group: .levels, title: "\(level) complete",
                              detail: "Learn all of \(level)", symbol: "checkmark.seal.fill", tint: .green,
                              value: { $0.levelProgress[level] ?? 0 }, target: 1))
        }
        return list
    }()

    // MARK: - Earned dates

    static let earnedKey = "earnedBadges"

    static func earnedDates() -> [String: Date] {
        guard let data = UserDefaults.standard.data(forKey: earnedKey),
              let decoded = try? JSONDecoder().decode([String: Date].self, from: data) else { return [:] }
        return decoded
    }

    private static func saveEarned(_ dates: [String: Date]) {
        if let data = try? JSONEncoder().encode(dates) {
            UserDefaults.standard.set(data, forKey: earnedKey)
        }
    }

    /// Records any newly earned badges and returns them, oldest rule first.
    /// The very first time this runs (for example after updating the app), badges
    /// already earned are recorded quietly, so long-time learners don't get a flood.
    @discardableResult
    static func recordNewBadges(_ stats: Stats) -> [Badge] {
        let firstRun = UserDefaults.standard.data(forKey: earnedKey) == nil
        var dates = earnedDates()
        let new = badges.filter { dates[$0.id] == nil && $0.isEarned(stats) }
        guard !new.isEmpty || firstRun else { return [] }
        for badge in new { dates[badge.id] = Date() }
        saveEarned(dates)
        return firstRun ? [] : new
    }
}
