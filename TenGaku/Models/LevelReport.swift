import Foundation
import SwiftUI

/// A saved summary of a finished JLPT level, frozen when the level was completed
/// so it reads like a certificate even if more is practised later.
struct LevelReport: Codable, Identifiable, Hashable {
    var id: String { level }

    let level: String
    let completed: Date
    let vocabulary: Int
    let grammar: Int
    let kanji: Int
    let readingsDone: Int
    let readingsTotal: Int
    let sentencesDone: Int
    let sentencesTotal: Int
    let conversationsDone: Int
    let conversationsTotal: Int

    var totalItems: Int { vocabulary + grammar + kanji }

    var nextLevel: String? {
        guard let index = LevelReports.levels.firstIndex(of: level), index + 1 < LevelReports.levels.count else { return nil }
        return LevelReports.levels[index + 1]
    }

    /// Each level gets its own soft colour on the certificate.
    var tint: Color {
        switch level {
        case "N5": return .orange
        case "N4": return .pink
        case "N3": return .purple
        case "N2": return .indigo
        default: return .teal
        }
    }

    static let preview = LevelReport(
        level: "N5", completed: .now, vocabulary: 684, grammar: 89, kanji: 103,
        readingsDone: 7, readingsTotal: 10, sentencesDone: 14, sentencesTotal: 20,
        conversationsDone: 10, conversationsTotal: 10
    )
}

enum LevelReports {
    static let key = "levelReports"
    static let levels = ["N5", "N4", "N3", "N2", "N1"]

    // MARK: Storage

    static func all() -> [LevelReport] {
        let saved = load()
        return levels.compactMap { saved[$0] }
    }

    static func report(for level: String) -> LevelReport? { load()[level] }

    private static func load() -> [String: LevelReport] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: LevelReport].self, from: data) else { return [:] }
        return decoded
    }

    private static func save(_ reports: [String: LevelReport]) {
        if let data = try? JSONEncoder().encode(reports) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    // MARK: Completion

    /// Every vocabulary word, grammar point and kanji in the level is learned.
    static func isComplete(_ level: String, learned: [String: Date]) -> Bool {
        let ids = ConversationUnlocks.itemIDs(level: level)
        return !ids.isEmpty && ids.allSatisfy { learned[$0] != nil }
    }

    /// Saves a report for `level` if it has just been completed and has none yet.
    /// Returns the new report, so the caller can show it.
    @discardableResult
    static func recordIfComplete(_ level: String, learned: [String: Date]) -> LevelReport? {
        var saved = load()
        guard saved[level] == nil, isComplete(level, learned: learned) else { return nil }
        let report = make(level, learned: learned)
        saved[level] = report
        save(saved)
        return report
    }

    /// Quietly saves reports for levels finished before this feature existed
    /// (or restored from a backup). Called at launch and on the Progress page.
    static func backfill(learned: [String: Date]) {
        for level in levels { recordIfComplete(level, learned: learned) }
    }

    private static func make(_ level: String, learned: [String: Date]) -> LevelReport {
        let ids = ConversationUnlocks.itemIDs(level: level)
        // The day the last item was learned is the day the level was finished.
        let completed = ids.compactMap { learned[$0] }.max() ?? Date()

        func done(_ itemIDs: [String]) -> Int { itemIDs.filter { learned[$0] != nil }.count }
        let readings = ReadingLoader.load(level: level).map { "reading-\($0.id)" }
        let sentences = SentenceLoader.load(level: level).map { "sentence-\($0.id)" }
        let conversations = ConversationLoader.load(level: level).map { "conversation-\($0.id)" }

        return LevelReport(
            level: level,
            completed: completed,
            vocabulary: ids.filter { $0.hasPrefix("vocab-") }.count,
            grammar: ids.filter { $0.hasPrefix("grammar-") }.count,
            kanji: ids.filter { $0.hasPrefix("kanji-") }.count,
            readingsDone: done(readings),
            readingsTotal: readings.count,
            sentencesDone: done(sentences),
            sentencesTotal: sentences.count,
            conversationsDone: done(conversations),
            conversationsTotal: conversations.count
        )
    }
}
