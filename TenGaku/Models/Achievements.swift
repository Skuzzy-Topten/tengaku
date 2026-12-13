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
        /// The same, for each kind on its own: levelKind["N5-vocab"] etc.
        var levelKind: [String: Double] = [:]
        var totalLearned = 0
        /// Most items learned on a single day.
        var bestDay = 0
        /// Days with something learned before 7:00, after 23:00, and on Sat/Sun.
        var earlyDays = 0
        var lateDays = 0
        var weekendDays = 0
        /// Review cards that come back three weeks or more apart (well remembered).
        var strongCards = 0
        var xpLevel = 1
    }

    /// Item IDs of each kind for each level, loaded once.
    private static var kindIDs: [String: Set<String>] = [:]

    private static func ids(level: String, kind: String) -> Set<String> {
        let key = "\(level)-\(kind)"
        if let cached = kindIDs[key] { return cached }
        let set: Set<String>
        switch kind {
        case "vocab": set = Set(VocabularyLoader.load(level: level).map { "vocab-\($0.id)" })
        case "grammar": set = Set(GrammarLoader.load(level: level).map { "grammar-\($0.id)" })
        default: set = Set(KanjiLoader.load(level: level).map { "kanji-\($0.id)" })
        }
        kindIDs[key] = set
        return set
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
            for kind in ["vocab", "grammar", "kanji"] {
                let all = ids(level: level, kind: kind)
                let done = learnedDates.keys.reduce(0) { $0 + (all.contains($1) ? 1 : 0) }
                s.levelKind["\(level)-\(kind)"] = all.isEmpty ? 0 : Double(done) / Double(all.count)
            }
        }

        s.totalLearned = learnedDates.count
        var perDay: [Date: Int] = [:]
        var early = Set<Date>(), late = Set<Date>(), weekend = Set<Date>()
        for date in learnedDates.values {
            let day = calendar.startOfDay(for: date)
            perDay[day, default: 0] += 1
            let hour = calendar.component(.hour, from: date)
            if hour < 7 { early.insert(day) }
            if hour >= 23 { late.insert(day) }
            if calendar.isDateInWeekend(date) { weekend.insert(day) }
        }
        s.bestDay = perDay.values.max() ?? 0
        s.earlyDays = early.count
        s.lateDays = late.count
        s.weekendDays = weekend.count
        s.strongCards = reviewItems.values.filter { $0.scheduledDays >= 21 }.count
        s.xpLevel = level(for: s.xp)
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
        case kanji = "Kanji & kana"
        case streaks = "Streaks"
        case reviews = "Reviews"
        case practice = "Reading, sentences & conversations"
        case levels = "JLPT levels"
        case milestones = "Milestones"
        case habits = "Habits"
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

    private static func share(_ id: String, _ title: String, _ detail: String, _ symbol: String,
                              _ target: Double, _ value: @escaping (Stats) -> Double) -> Badge {
        Badge(id: id, group: .levels, title: title, detail: detail, symbol: symbol, tint: .green,
              value: value, target: target)
    }

    /// Badge IDs must never change once released: earned dates are stored by ID.
    static let badges: [Badge] = {
        var list: [Badge] = [
            // Words
            counted("words-1", .words, "First word", "Learn your first word", "character.book.closed.fill", .blue, 1) { $0.vocabulary },
            counted("words-10", .words, "Ten words", "Learn 10 words", "text.bubble.fill", .blue, 10) { $0.vocabulary },
            counted("words-50", .words, "Word collector", "Learn 50 words", "tray.full.fill", .blue, 50) { $0.vocabulary },
            counted("words-100", .words, "100 words", "Learn 100 words", "text.book.closed.fill", .blue, 100) { $0.vocabulary },
            counted("words-250", .words, "Growing vocabulary", "Learn 250 words", "leaf.fill", .blue, 250) { $0.vocabulary },
            counted("words-500", .words, "500 words", "Learn 500 words", "books.vertical.fill", .blue, 500) { $0.vocabulary },
            counted("words-1000", .words, "1,000 words", "Learn 1,000 words", "building.columns.fill", .blue, 1000) { $0.vocabulary },
            counted("words-1500", .words, "Word hoard", "Learn 1,500 words", "shippingbox.fill", .blue, 1500) { $0.vocabulary },
            counted("words-2000", .words, "Walking dictionary", "Learn 2,000 words", "book.closed.fill", .blue, 2000) { $0.vocabulary },
            counted("words-2500", .words, "Lexicon legend", "Learn 2,500 words", "crown.fill", .blue, 2500) { $0.vocabulary },

            // Grammar
            counted("grammar-1", .grammar, "First pattern", "Learn your first grammar point", "puzzlepiece", .purple, 1) { $0.grammar },
            counted("grammar-10", .grammar, "Pattern finder", "Learn 10 grammar points", "puzzlepiece.fill", .purple, 10) { $0.grammar },
            counted("grammar-25", .grammar, "Rule reader", "Learn 25 grammar points", "list.bullet.rectangle.fill", .purple, 25) { $0.grammar },
            counted("grammar-50", .grammar, "Sentence smith", "Learn 50 grammar points", "puzzlepiece.extension.fill", .purple, 50) { $0.grammar },
            counted("grammar-100", .grammar, "Structure pro", "Learn 100 grammar points", "square.grid.3x3.fill", .purple, 100) { $0.grammar },
            counted("grammar-150", .grammar, "Grammar guru", "Learn 150 grammar points", "graduationcap.fill", .purple, 150) { $0.grammar },
            counted("grammar-200", .grammar, "Syntax sage", "Learn 200 grammar points", "scroll.fill", .purple, 200) { $0.grammar },
            counted("grammar-250", .grammar, "Grammar master", "Learn 250 grammar points", "crown.fill", .purple, 250) { $0.grammar },

            // Kanji & kana
            counted("kanji-1", .kanji, "First kanji", "Learn your first kanji", "pencil", .red, 1) { $0.kanji },
            counted("kanji-10", .kanji, "First strokes", "Learn 10 kanji", "pencil.tip", .red, 10) { $0.kanji },
            counted("kanji-25", .kanji, "Ink on paper", "Learn 25 kanji", "scribble.variable", .red, 25) { $0.kanji },
            counted("kanji-50", .kanji, "Steady hand", "Learn 50 kanji", "hand.draw.fill", .red, 50) { $0.kanji },
            counted("kanji-100", .kanji, "100 kanji", "Learn 100 kanji", "paintbrush.pointed.fill", .red, 100) { $0.kanji },
            counted("kanji-200", .kanji, "Calligrapher", "Learn 200 kanji", "paintbrush.fill", .red, 200) { $0.kanji },
            counted("kanji-300", .kanji, "Brush master", "Learn 300 kanji", "seal.fill", .red, 300) { $0.kanji },
            counted("kanji-400", .kanji, "Kanji scholar", "Learn 400 kanji", "building.columns.fill", .red, 400) { $0.kanji },
            counted("kana-10", .kanji, "Kana starter", "Learn 10 kana", "textformat.abc", .red, 10) { $0.kana },
            counted("kana-46", .kanji, "Kana ready", "Learn 46 kana", "textformat.alt", .red, 46) { $0.kana },
            counted("kana-92", .kanji, "Both scripts", "Learn 92 kana (hiragana and katakana)", "character.ja", .red, 92) { $0.kana },

            // Streaks
            counted("streak-3", .streaks, "Warming up", "Study 3 days in a row", "flame", .orange, 3) { $0.bestStreak },
            counted("streak-7", .streaks, "7-day streak", "Study 7 days in a row", "flame.fill", .orange, 7) { $0.bestStreak },
            counted("streak-14", .streaks, "Two weeks strong", "Study 14 days in a row", "calendar.badge.checkmark", .orange, 14) { $0.bestStreak },
            counted("streak-30", .streaks, "30-day streak", "Study 30 days in a row", "flame.circle.fill", .orange, 30) { $0.bestStreak },
            counted("streak-50", .streaks, "50-day streak", "Study 50 days in a row", "bolt.fill", .orange, 50) { $0.bestStreak },
            counted("streak-100", .streaks, "100-day streak", "Study 100 days in a row", "sun.max.fill", .orange, 100) { $0.bestStreak },
            counted("streak-200", .streaks, "200-day streak", "Study 200 days in a row", "sparkles", .orange, 200) { $0.bestStreak },
            counted("streak-365", .streaks, "A whole year", "Study 365 days in a row", "trophy.fill", .orange, 365) { $0.bestStreak },
            counted("days-10", .streaks, "Ten study days", "Study on 10 different days", "calendar", .orange, 10) { $0.studyDays },
            counted("days-30", .streaks, "A month of study", "Study on 30 different days", "calendar.circle.fill", .orange, 30) { $0.studyDays },
            counted("days-100", .streaks, "100 study days", "Study on 100 different days", "calendar.badge.clock", .orange, 100) { $0.studyDays },
            counted("days-365", .streaks, "365 study days", "Study on 365 different days", "star.circle.fill", .orange, 365) { $0.studyDays },

            // Reviews
            counted("reviews-10", .reviews, "First reviews", "Do 10 reviews", "rectangle.on.rectangle", .teal, 10) { $0.reviews },
            counted("reviews-100", .reviews, "Memory keeper", "Do 100 reviews", "rectangle.stack.fill", .teal, 100) { $0.reviews },
            counted("reviews-500", .reviews, "Card shark", "Do 500 reviews", "suit.spade.fill", .teal, 500) { $0.reviews },
            counted("reviews-1000", .reviews, "Iron memory", "Do 1,000 reviews", "brain.head.profile", .teal, 1000) { $0.reviews },
            counted("reviews-5000", .reviews, "Steel trap", "Do 5,000 reviews", "lock.shield.fill", .teal, 5000) { $0.reviews },
            counted("reviews-10000", .reviews, "Elephant memory", "Do 10,000 reviews", "infinity", .teal, 10000) { $0.reviews },
            counted("strong-10", .reviews, "Sticking", "Get 10 cards to 3+ weeks between reviews", "pin.fill", .teal, 10) { $0.strongCards },
            counted("strong-100", .reviews, "Long-term memory", "Get 100 cards to 3+ weeks between reviews", "archivebox.fill", .teal, 100) { $0.strongCards },
            counted("strong-500", .reviews, "Locked in", "Get 500 cards to 3+ weeks between reviews", "lock.fill", .teal, 500) { $0.strongCards },

            // Reading, sentences & conversations
            counted("reading-1", .practice, "First read", "Finish a reading passage", "book.fill", .indigo, 1) { $0.readings },
            counted("reading-5", .practice, "Page turner", "Finish 5 reading passages", "book.pages.fill", .indigo, 5) { $0.readings },
            counted("reading-10", .practice, "Bookworm", "Finish 10 reading passages", "books.vertical.circle.fill", .indigo, 10) { $0.readings },
            counted("reading-25", .practice, "Avid reader", "Finish 25 reading passages", "newspaper.fill", .indigo, 25) { $0.readings },
            counted("reading-50", .practice, "Library card", "Finish 50 reading passages", "building.2.fill", .indigo, 50) { $0.readings },
            counted("sentences-1", .practice, "First sentence", "Build your first sentence", "square.stack", .indigo, 1) { $0.sentences },
            counted("sentences-20", .practice, "Word builder", "Build 20 sentences", "square.stack.3d.up.fill", .indigo, 20) { $0.sentences },
            counted("sentences-50", .practice, "Sentence architect", "Build 50 sentences", "hammer.fill", .indigo, 50) { $0.sentences },
            counted("sentences-100", .practice, "Master builder", "Build 100 sentences", "building.fill", .indigo, 100) { $0.sentences },
            counted("conversations-1", .practice, "First chat", "Learn your first conversation", "bubble.left.fill", .indigo, 1) { $0.conversations },
            counted("conversations-5", .practice, "Chatterbox", "Learn 5 conversations", "bubble.left.and.bubble.right.fill", .indigo, 5) { $0.conversations },
            counted("conversations-10", .practice, "Small talk", "Learn 10 conversations", "quote.bubble.fill", .indigo, 10) { $0.conversations },
            counted("conversations-25", .practice, "Smooth talker", "Learn 25 conversations", "person.2.wave.2.fill", .indigo, 25) { $0.conversations },
            counted("conversations-50", .practice, "Conversationalist", "Learn 50 conversations", "megaphone.fill", .indigo, 50) { $0.conversations },

            // Milestones
            counted("total-100", .milestones, "100 items", "Learn 100 items of any kind", "star", .yellow, 100) { $0.totalLearned },
            counted("total-500", .milestones, "500 items", "Learn 500 items of any kind", "star.leadinghalf.filled", .yellow, 500) { $0.totalLearned },
            counted("total-1000", .milestones, "1,000 items", "Learn 1,000 items of any kind", "star.fill", .yellow, 1000) { $0.totalLearned },
            counted("total-3000", .milestones, "3,000 items", "Learn 3,000 items of any kind", "star.square.fill", .yellow, 3000) { $0.totalLearned },
            counted("xplevel-5", .milestones, "Level 5", "Reach level 5", "5.circle.fill", .yellow, 5) { $0.xpLevel },
            counted("xplevel-10", .milestones, "Level 10", "Reach level 10", "10.circle.fill", .yellow, 10) { $0.xpLevel },
            counted("xplevel-15", .milestones, "Level 15", "Reach level 15", "15.circle.fill", .yellow, 15) { $0.xpLevel },
            counted("xplevel-20", .milestones, "Level 20", "Reach level 20", "20.circle.fill", .yellow, 20) { $0.xpLevel },
            counted("xplevel-30", .milestones, "Level 30", "Reach level 30", "30.circle.fill", .yellow, 30) { $0.xpLevel },

            // Habits
            counted("day-25", .habits, "Big day", "Learn 25 items in one day", "chart.bar.fill", .pink, 25) { $0.bestDay },
            counted("day-50", .habits, "Marathon day", "Learn 50 items in one day", "figure.run", .pink, 50) { $0.bestDay },
            counted("day-100", .habits, "Unstoppable", "Learn 100 items in one day", "bolt.heart.fill", .pink, 100) { $0.bestDay },
            counted("early-1", .habits, "Early bird", "Study before 7 am", "sunrise.fill", .pink, 1) { $0.earlyDays },
            counted("early-10", .habits, "Morning routine", "Study before 7 am on 10 days", "alarm.fill", .pink, 10) { $0.earlyDays },
            counted("late-1", .habits, "Night owl", "Study after 11 pm", "moon.stars.fill", .pink, 1) { $0.lateDays },
            counted("late-10", .habits, "Midnight scholar", "Study after 11 pm on 10 days", "moon.zzz.fill", .pink, 10) { $0.lateDays },
            counted("weekend-10", .habits, "Weekend warrior", "Study on 10 weekend days", "beach.umbrella.fill", .pink, 10) { $0.weekendDays },
        ]

        // Each JLPT level: a quarter, half and all of it, plus vocabulary, grammar and kanji on their own.
        for level in Placement.levels {
            list.append(share("level-\(level)-quarter", "\(level) underway", "Learn a quarter of \(level)", "circle.dashed", 0.25) { $0.levelProgress[level] ?? 0 })
            list.append(share("level-\(level)-half", "\(level) halfway", "Learn half of \(level)", "circle.lefthalf.filled", 0.5) { $0.levelProgress[level] ?? 0 })
            list.append(share("level-\(level)-done", "\(level) complete", "Learn all of \(level)", "checkmark.seal.fill", 1) { $0.levelProgress[level] ?? 0 })
            list.append(share("level-\(level)-vocab", "\(level) words", "Learn every \(level) word", "character.book.closed", 1) { $0.levelKind["\(level)-vocab"] ?? 0 })
            list.append(share("level-\(level)-grammar", "\(level) grammar", "Learn every \(level) grammar point", "puzzlepiece.extension", 1) { $0.levelKind["\(level)-grammar"] ?? 0 })
            list.append(share("level-\(level)-kanji", "\(level) kanji", "Learn every \(level) kanji", "paintbrush.pointed", 1) { $0.levelKind["\(level)-kanji"] ?? 0 })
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
    /// Earned the very first time this runs, or already earned when a badge is first
    /// added in an app update, they're recorded quietly, so there's no flood of banners.
    @discardableResult
    static func recordNewBadges(_ stats: Stats) -> [Badge] {
        let defaults = UserDefaults.standard
        let firstRun = defaults.data(forKey: earnedKey) == nil
        let known = Set(defaults.stringArray(forKey: knownKey) ?? [])
        let allIDs = badges.map(\.id)
        let hasNewBadges = !Set(allIDs).isSubset(of: known)

        var dates = earnedDates()
        let new = badges.filter { dates[$0.id] == nil && $0.isEarned(stats) }
        if hasNewBadges { defaults.set(allIDs, forKey: knownKey) }
        guard !new.isEmpty || firstRun else { return [] }
        for badge in new { dates[badge.id] = Date() }
        saveEarned(dates)
        if firstRun { return [] }
        // Badges that didn't exist in the version the learner had before.
        return new.filter { known.isEmpty ? false : known.contains($0.id) }
    }

    /// Every badge ID the app has known about, to spot badges added in an update.
    static let knownKey = "knownBadgeIDs"
}
