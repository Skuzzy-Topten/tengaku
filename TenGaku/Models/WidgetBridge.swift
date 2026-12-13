import Foundation
import WidgetKit

/// Saves a fresh snapshot for the Today widget and asks it to redraw.
/// Called whenever something is learned or reviewed, and when the app goes to the background.
enum WidgetBridge {
    static func update(learned: [String: Date], reviews: [String: ReviewItem]) {
        let calendar = Calendar.current
        let defaults = UserDefaults.standard
        // Enough history for a monthly goal, without saving every date ever.
        let cutoff = calendar.date(byAdding: .day, value: -35, to: Date()) ?? .distantPast

        func recent(_ prefix: String) -> [Date] {
            learned.filter { $0.key.hasPrefix(prefix) && $0.value >= cutoff }.map(\.value).sorted()
        }

        let snapshot = WidgetSnapshot(
            activeDays: Set(learned.values.map { calendar.startOfDay(for: $0) }).sorted(),
            vocabularyDates: recent("vocab-"),
            grammarDates: recent("grammar-"),
            kanjiDates: recent("kanji-"),
            goalPeriod: defaults.string(forKey: "goalPeriod") ?? "Daily",
            goalVocabulary: defaults.object(forKey: "goalVocabulary") as? Int ?? 10,
            goalGrammar: defaults.object(forKey: "goalGrammar") as? Int ?? 3,
            goalKanji: defaults.object(forKey: "goalKanji") as? Int ?? 5,
            reviewDue: reviews.values.map(\.due).sorted(),
            level: defaults.string(forKey: "selectedLevel") ?? "N5",
            updated: Date()
        )
        snapshot.save()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.todayKind)
    }
}
