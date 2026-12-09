import Foundation
import Combine

/// How well an item was recalled.
enum ReviewRating: Int, CaseIterable, Identifiable {
    case again = 1, hard, good, easy

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .again: return "Again"
        case .hard: return "Hard"
        case .good: return "Good"
        case .easy: return "Easy"
        }
    }
}

/// Per-item memory state for the FSRS scheduler.
struct ReviewItem: Codable {
    /// Days until recall probability drops to 90%.
    var stability: Double
    /// 1 (easy) ... 10 (hard).
    var difficulty: Double
    var due: Date
    var lastReview: Date?
    var reps: Int
    var lapses: Int

    /// Days from the last review to the due date.
    var scheduledDays: Double {
        guard let lastReview else { return 0 }
        return max(due.timeIntervalSince(lastReview) / 86_400, 0)
    }

    /// Bucket used by the Progress page: 0 learning, then ≤2d, ≤6d, ≤15d, ≤45d, longer.
    var stage: Int {
        let days = scheduledDays
        switch days {
        case ..<1: return 0
        case ..<2.5: return 1
        case ..<6.5: return 2
        case ..<15.5: return 3
        case ..<45.5: return 4
        default: return 5
        }
    }

    init(stability: Double, difficulty: Double, due: Date, lastReview: Date?, reps: Int, lapses: Int) {
        self.stability = stability
        self.difficulty = difficulty
        self.due = due
        self.lastReview = lastReview
        self.reps = reps
        self.lapses = lapses
    }

    private enum CodingKeys: String, CodingKey {
        case stability, difficulty, due, lastReview, reps, lapses
        case box // old Leitner format
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        due = try c.decode(Date.self, forKey: .due)
        if let stability = try c.decodeIfPresent(Double.self, forKey: .stability) {
            self.stability = stability
            difficulty = try c.decodeIfPresent(Double.self, forKey: .difficulty) ?? 5
            lastReview = try c.decodeIfPresent(Date.self, forKey: .lastReview)
            reps = try c.decodeIfPresent(Int.self, forKey: .reps) ?? 1
            lapses = try c.decodeIfPresent(Int.self, forKey: .lapses) ?? 0
        } else {
            // Convert an old box (0, 1, 3, 7, 16, 30 days) so nobody's queue resets.
            let box = try c.decodeIfPresent(Int.self, forKey: .box) ?? 0
            let oldIntervals: [Double] = [0, 1, 3, 7, 16, 30]
            let interval = oldIntervals[min(max(box, 0), oldIntervals.count - 1)]
            stability = max(interval, FSRS.initialStability(.good))
            difficulty = 5
            lastReview = Calendar.current.date(byAdding: .day, value: -Int(interval), to: due)
            reps = box + 1
            lapses = 0
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(stability, forKey: .stability)
        try c.encode(difficulty, forKey: .difficulty)
        try c.encode(due, forKey: .due)
        try c.encodeIfPresent(lastReview, forKey: .lastReview)
        try c.encode(reps, forKey: .reps)
        try c.encode(lapses, forKey: .lapses)
    }
}

/// FSRS-4.5 with its published default parameters. Everything runs on device.
enum FSRS {
    static let w: [Double] = [
        0.4872, 1.4003, 3.7145, 13.8206, 5.1618, 1.2298, 0.8975, 0.031,
        1.6474, 0.1367, 1.0461, 2.1072, 0.0793, 0.3246, 1.587, 0.2272, 2.8755,
    ]
    static let decay = -0.5
    static let factor = 19.0 / 81.0
    static let maxIntervalDays = 3650.0

    static func initialStability(_ rating: ReviewRating) -> Double {
        w[rating.rawValue - 1]
    }

    static func initialDifficulty(_ rating: ReviewRating) -> Double {
        clampD(w[4] - Double(rating.rawValue - 3) * w[5])
    }

    /// Probability of recalling an item `elapsed` days after review.
    static func retrievability(elapsed: Double, stability: Double) -> Double {
        pow(1 + factor * elapsed / stability, decay)
    }

    /// Days until recall probability falls to `retention`.
    static func interval(stability: Double, retention: Double) -> Double {
        let days = stability / factor * (pow(retention, 1 / decay) - 1)
        return min(max(days, 1), maxIntervalDays)
    }

    static func nextDifficulty(_ d: Double, _ rating: ReviewRating) -> Double {
        let updated = d - w[6] * Double(rating.rawValue - 3)
        // Mean reversion toward the "easy" starting difficulty keeps D from drifting.
        return clampD(w[7] * initialDifficulty(.easy) + (1 - w[7]) * updated)
    }

    static func recallStability(d: Double, s: Double, r: Double, rating: ReviewRating) -> Double {
        let hardPenalty = rating == .hard ? w[15] : 1
        let easyBonus = rating == .easy ? w[16] : 1
        return s * (exp(w[8]) * (11 - d) * pow(s, -w[9]) * (exp(w[10] * (1 - r)) - 1) * hardPenalty * easyBonus + 1)
    }

    static func forgetStability(d: Double, s: Double, r: Double) -> Double {
        let value = w[11] * pow(d, -w[12]) * (pow(s + 1, w[13]) - 1) * exp(w[14] * (1 - r))
        return min(value, s)
    }

    private static func clampD(_ d: Double) -> Double { min(max(d, 1), 10) }
}

/// Schedules items for review with FSRS. Items are keyed by their learned id
/// (e.g. "vocab-…" / "kanji-…"), the same ids used by LearnedStore.
final class ReviewStore: ObservableObject {
    @Published private(set) var items: [String: ReviewItem] = [:]

    private let key = "reviewItems"
    static let retentionKey = "reviewRetentionPercent"
    /// "Again" brings a card back this soon, so it reappears in the same session.
    static let relearnDelay: TimeInterval = 10 * 60

    init() {
        load()
    }

    /// Target recall probability, from Settings (80–95%).
    var retention: Double {
        let percent = UserDefaults.standard.object(forKey: Self.retentionKey) as? Int ?? 90
        return Double(min(max(percent, 70), 97)) / 100
    }

    /// Quiz answers count as Good when right and Again when wrong.
    func review(_ id: String, correct: Bool) {
        review(id, rating: correct ? .good : .again)
    }

    func review(_ id: String, rating: ReviewRating) {
        items[id] = scheduled(items[id], rating: rating, now: Date())
        save()
    }

    /// When each rating would bring the item back, for the flashcard buttons.
    func preview(_ id: String) -> [ReviewRating: Date] {
        let now = Date()
        var result: [ReviewRating: Date] = [:]
        for rating in ReviewRating.allCases {
            result[rating] = scheduled(items[id], rating: rating, now: now).due
        }
        return result
    }

    private func scheduled(_ current: ReviewItem?, rating: ReviewRating, now: Date) -> ReviewItem {
        var item = updatedMemory(current, rating: rating, now: now)
        if rating == .again {
            item.due = now.addingTimeInterval(Self.relearnDelay)
            return item
        }

        // Whole days, kept in order Hard < Good < Easy so the buttons always read sensibly.
        func days(_ r: ReviewRating) -> Int {
            let s = updatedMemory(current, rating: r, now: now).stability
            return max(Int(FSRS.interval(stability: s, retention: retention).rounded()), 1)
        }
        let hard = days(.hard)
        let good = max(days(.good), hard + 1)
        let easy = max(days(.easy), good + 1)
        let chosen = rating == .hard ? hard : rating == .good ? good : easy

        let startOfToday = Calendar.current.startOfDay(for: now)
        item.due = Calendar.current.date(byAdding: .day, value: chosen, to: startOfToday) ?? now
        return item
    }

    /// New stability and difficulty after a rating, without a due date.
    private func updatedMemory(_ current: ReviewItem?, rating: ReviewRating, now: Date) -> ReviewItem {
        var item: ReviewItem
        if let current {
            item = current
            let elapsed = max(now.timeIntervalSince(current.lastReview ?? now) / 86_400, 0)
            let r = FSRS.retrievability(elapsed: elapsed, stability: current.stability)
            item.difficulty = FSRS.nextDifficulty(current.difficulty, rating)
            if rating == .again {
                item.stability = FSRS.forgetStability(d: current.difficulty, s: current.stability, r: r)
                item.lapses += 1
            } else {
                item.stability = FSRS.recallStability(d: current.difficulty, s: current.stability, r: r, rating: rating)
            }
            item.reps += 1
        } else {
            item = ReviewItem(
                stability: FSRS.initialStability(rating),
                difficulty: FSRS.initialDifficulty(rating),
                due: now, lastReview: nil, reps: 1, lapses: rating == .again ? 1 : 0
            )
        }
        item.lastReview = now
        return item
    }

    var dueIDs: [String] {
        let now = Date()
        return items.filter { $0.value.due <= now }
            .sorted { $0.value.due < $1.value.due }
            .map(\.key)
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
        // Store converted items in the new format straight away.
        save()
    }
}
