import Foundation
import Combine

/// Per-item spaced-repetition state using Leitner boxes.
struct ReviewItem: Codable {
    var box: Int
    var due: Date
}

/// Schedules items for review. A correct answer promotes an item to a longer
/// interval; a wrong answer resets it. Items are keyed by their learned id
/// (e.g. "vocab-…" / "kanji-…"), the same ids used by LearnedStore.
final class ReviewStore: ObservableObject {
    @Published private(set) var items: [String: ReviewItem] = [:]

    private let key = "reviewItems"

    /// Days until the next review for each box level.
    private let intervals = [0, 1, 3, 7, 16, 30]

    init() {
        load()
    }

    /// Records a review result, updating the item's box and next due date.
    func review(_ id: String, correct: Bool) {
        var item = items[id] ?? ReviewItem(box: 0, due: Date())
        item.box = correct ? min(item.box + 1, intervals.count - 1) : 0

        let days = intervals[item.box]
        let startOfToday = Calendar.current.startOfDay(for: Date())
        item.due = Calendar.current.date(byAdding: .day, value: days, to: startOfToday) ?? Date()

        items[id] = item
        save()
    }

    var dueIDs: [String] {
        let now = Date()
        return items.filter { $0.value.due <= now }.map(\.key)
    }

    var dueCount: Int {
        dueIDs.count
    }

    /// Re-reads from persistent storage (used after a backup restore).
    func reload() {
        load()
    }

    func resetAll() {
        items = [:]
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let decoded = try? JSONDecoder().decode([String: ReviewItem].self, from: data)
        else {
            return
        }
        items = decoded
    }
}
