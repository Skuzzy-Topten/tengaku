import Foundation
import Combine

/// Tracks items marked as learned/memorized, with the date they were completed,
/// so the calendar can show how many items were learned each day.
final class LearnedStore: ObservableObject {
    @Published private(set) var learnedDates: [String: Date] = [:]

    private let key = "learnedItems"

    init() {
        load()
    }

    func isLearned(_ id: String) -> Bool {
        learnedDates[id] != nil
    }

    func toggle(_ id: String) {
        if learnedDates[id] != nil {
            learnedDates[id] = nil
        } else {
            learnedDates[id] = Date()
        }
        save()
    }

    /// Marks an item learned without un-marking it if it already is (used by the quiz).
    func markLearned(_ id: String) {
        guard learnedDates[id] == nil else { return }
        learnedDates[id] = Date()
        save()
    }

    func resetToday() {
        let calendar = Calendar.current
        learnedDates = learnedDates.filter { !calendar.isDateInToday($0.value) }
        save()
    }

    func resetAll() {
        learnedDates = [:]
        save()
    }

    /// Re-reads from persistent storage (used after a backup restore).
    func reload() {
        load()
    }

    /// Number of items marked learned on a given calendar day.
    func count(on day: Date) -> Int {
        let calendar = Calendar.current
        return learnedDates.values.filter { calendar.isDate($0, inSameDayAs: day) }.count
    }

    /// Number of items with the given id prefix ("vocab-" / "grammar-") learned on a day.
    func count(on day: Date, prefix: String) -> Int {
        let calendar = Calendar.current
        return learnedDates.filter {
            $0.key.hasPrefix(prefix) && calendar.isDate($0.value, inSameDayAs: day)
        }.count
    }

    /// Number of learned items within a date interval, optionally filtered by id prefix.
    func count(in interval: DateInterval, prefix: String? = nil) -> Int {
        learnedDates.filter { entry in
            interval.contains(entry.value) && (prefix.map { entry.key.hasPrefix($0) } ?? true)
        }.count
    }

    /// All-time total of learned items.
    var totalLearned: Int {
        learnedDates.count
    }

    /// Distinct calendar days that had at least one learned item.
    private var activeDays: Set<Date> {
        let calendar = Calendar.current
        return Set(learnedDates.values.map { calendar.startOfDay(for: $0) })
    }

    /// Consecutive active days ending today. Stays alive through today even if
    /// nothing has been learned yet today (counts back from yesterday).
    var currentStreak: Int {
        let calendar = Calendar.current
        let days = activeDays
        guard !days.isEmpty else { return 0 }

        var day = calendar.startOfDay(for: Date())
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
            if !days.contains(day) { return 0 }
        }

        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// Longest run of consecutive active days on record.
    var longestStreak: Int {
        let calendar = Calendar.current
        let sorted = activeDays.sorted()
        guard !sorted.isEmpty else { return 0 }

        var longest = 0
        var run = 0
        var previous: Date?

        for day in sorted {
            if let previous,
               let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            longest = max(longest, run)
            previous = day
        }
        return longest
    }

    private func save() {
        if let data = try? JSONEncoder().encode(learnedDates) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let decoded = try? JSONDecoder().decode([String: Date].self, from: data)
        else {
            return
        }
        learnedDates = decoded
    }
}
