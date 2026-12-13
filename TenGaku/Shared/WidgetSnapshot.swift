import Foundation

/// What the app shares with the Today widget.
///
/// IMPORTANT: this file belongs to BOTH targets (TenGaku and TenGakuWidget).
/// In Xcode, select it and tick TenGakuWidget under Target Membership.
///
/// The app saves raw dates (study days, learned items, review due dates) rather
/// than finished numbers, so the widget can work out the right streak, goal and
/// due count for any time, e.g. after midnight or when more reviews come due,
/// without the app having to run.
nonisolated struct WidgetSnapshot: Codable, Sendable {
    /// Must match the App Group added in Signing & Capabilities on both targets.
    static let appGroup = "group.com.skuzzy.Tengaku"
    static let key = "widgetSnapshot"
    /// The widget's `kind`, used to reload it.
    static let todayKind = "TenGakuToday"

    /// Start of every day with at least one item learned.
    var activeDays: [Date]
    /// When each vocab / grammar / kanji item was learned (last ~5 weeks only).
    var vocabularyDates: [Date]
    var grammarDates: [Date]
    var kanjiDates: [Date]
    /// "Daily", "Weekly" or "Monthly", same as the app's goal setting.
    var goalPeriod: String
    var goalVocabulary: Int
    var goalGrammar: Int
    var goalKanji: Int
    /// Every review card's due date, sorted.
    var reviewDue: [Date]
    /// The learner's current level, e.g. "N5".
    var level: String
    var updated: Date

    // MARK: - Saving and loading

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            Self.defaults.set(data, forKey: Self.key)
        }
    }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    // MARK: - What the widget shows at a given time

    nonisolated struct Status: Sendable {
        var streak: Int
        var doneToday: Bool
        var dueCount: Int
        var nextReview: Date?
        var words: Int
        var grammar: Int
        var kanji: Int
        var goalWords: Int
        var goalGrammar: Int
        var goalKanji: Int
        var period: String
        var level: String
        /// False until the app has saved something (fresh install).
        var hasData: Bool

        /// All three goals together, 0...1.
        var goalFraction: Double {
            let done = min(words, goalWords) + min(grammar, goalGrammar) + min(kanji, goalKanji)
            let total = max(goalWords + goalGrammar + goalKanji, 1)
            return Double(done) / Double(total)
        }

        var goalMet: Bool { goalFraction >= 1 }

        static let preview = Status(
            streak: 12, doneToday: false, dueCount: 8, nextReview: nil,
            words: 6, grammar: 1, kanji: 3, goalWords: 10, goalGrammar: 3, goalKanji: 5,
            period: "Daily", level: "N5", hasData: true
        )

        static let empty = Status(
            streak: 0, doneToday: false, dueCount: 0, nextReview: nil,
            words: 0, grammar: 0, kanji: 0, goalWords: 10, goalGrammar: 3, goalKanji: 5,
            period: "Daily", level: "N5", hasData: false
        )
    }

    func status(at date: Date, calendar: Calendar = .current) -> Status {
        let component: Calendar.Component
        switch goalPeriod {
        case "Weekly": component = .weekOfYear
        case "Monthly": component = .month
        default: component = .day
        }
        let interval = calendar.dateInterval(of: component, for: date) ?? DateInterval(start: date, duration: 0)
        func inPeriod(_ dates: [Date]) -> Int { dates.filter { interval.contains($0) && $0 <= date }.count }

        let dueCount = reviewDue.filter { $0 <= date }.count
        return Status(
            streak: streak(at: date, calendar: calendar),
            doneToday: activeDays.contains { calendar.isDate($0, inSameDayAs: date) },
            dueCount: dueCount,
            nextReview: reviewDue.first { $0 > date },
            words: inPeriod(vocabularyDates),
            grammar: inPeriod(grammarDates),
            kanji: inPeriod(kanjiDates),
            goalWords: goalVocabulary,
            goalGrammar: goalGrammar,
            goalKanji: goalKanji,
            period: goalPeriod,
            level: level,
            hasData: true
        )
    }

    /// Same rule as the app: consecutive study days ending today, and the streak
    /// stays alive through today even before you've studied (counts from yesterday).
    private func streak(at date: Date, calendar: Calendar) -> Int {
        let days = Set(activeDays.map { calendar.startOfDay(for: $0) })
        guard !days.isEmpty else { return 0 }
        var day = calendar.startOfDay(for: date)
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  days.contains(yesterday) else { return 0 }
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}
