import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// A portable snapshot of all locally-stored progress and preferences.
/// Store blobs are kept as their raw persisted JSON; settings are grouped
/// by value type so new keys can be added to the lists below without schema
/// changes.
struct BackupSnapshot: Codable {
    var version = 1
    var exportedAt = Date()
    var data: [String: Data] = [:]
    var strings: [String: String] = [:]
    var ints: [String: Int] = [:]
    var bools: [String: Bool] = [:]
}

/// Reads and writes the full app state to/from a `BackupSnapshot`.
enum BackupManager {
    private static let defaults = UserDefaults.standard

    /// Store blobs persisted by the ObservableObject stores.
    private static let dataKeys = [
        "learnedItems", "reviewItems",
        "bookmarkedWords", "bookmarkedGrammar", "bookmarkedKanji"
    ]
    /// @AppStorage settings, grouped by value type.
    private static let stringKeys = [
        "selectedAppearance", "selectedLevel", "selectedDifficulty",
        "selectedKanjiLevel", "selectedGrammarLevel", "selectedKanaScript", "goalPeriod",
<<<<<<< HEAD
        "selectedConversationLevel", ConversationUnlocks.testedLevelsKey
=======
        "selectedConversationLevel", ConversationUnlocks.testedLevelsKey, "reviewMode",
        "conjugationLevel", "conjugationWords", "conjugationVerbForms", "conjugationAdjectiveForms",
        "selectedReadingLevel", "sentenceLevel", "particleDrillSet"
>>>>>>> bbd6fdd (v1.3)
    ]
    private static let intKeys = [
        "goalVocabulary", "goalGrammar", "goalKanji", "reminderHour", "reminderMinute",
        ReviewStore.retentionKey
    ]
    private static let boolKeys = [
        "reminderEnabled", "hasOnboarded", "showFurigana", SoundEffects.enabledKey,
        "conversationShowReading", "conversationShowTranslation", "conjugationTyped", "readingShowTranslation",
    ]
<<<<<<< HEAD
    private static let boolKeys = [
        "reminderEnabled", "hasOnboarded", "showFurigana", SoundEffects.enabledKey,
        "conversationShowReading", "conversationShowTranslation",
    ]
=======
>>>>>>> bbd6fdd (v1.3)

    static func makeSnapshot() -> BackupSnapshot {
        var snapshot = BackupSnapshot()
        for key in dataKeys {
            if let value = defaults.data(forKey: key) { snapshot.data[key] = value }
        }
        for key in stringKeys {
            if let value = defaults.string(forKey: key) { snapshot.strings[key] = value }
        }
        for key in intKeys {
            if defaults.object(forKey: key) != nil { snapshot.ints[key] = defaults.integer(forKey: key) }
        }
        for key in boolKeys {
            if defaults.object(forKey: key) != nil { snapshot.bools[key] = defaults.bool(forKey: key) }
        }
        return snapshot
    }

    static func export() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        return try? encoder.encode(makeSnapshot())
    }

    /// Writes a decoded snapshot back into UserDefaults. Returns false if the
    /// file can't be parsed as a valid backup.
    @discardableResult
    static func restore(from data: Data) -> Bool {
        guard let snapshot = try? JSONDecoder().decode(BackupSnapshot.self, from: data) else {
            return false
        }
        for (key, value) in snapshot.data { defaults.set(value, forKey: key) }
        for (key, value) in snapshot.strings { defaults.set(value, forKey: key) }
        for (key, value) in snapshot.ints { defaults.set(value, forKey: key) }
        for (key, value) in snapshot.bools { defaults.set(value, forKey: key) }
        return true
    }
}

/// A minimal JSON file wrapper so the backup can be exported via the system
/// file exporter and re-imported via the file importer. Nonisolated because
/// SwiftUI reads and writes documents off the main thread.
nonisolated struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
