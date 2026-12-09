import Foundation

struct VocabularyItem: Codable, Identifiable {
    nonisolated var id: String { "\(hiragana)-\(romaji)-\(english)" }

    let kanji: String?
    let hiragana: String
    let romaji: String
    let english: String
    let type: String
    let tier: String
    /// Optional verb group override: "godan", "ichidan", "suru" or "kuru".
    var group: String? = nil
}

struct VocabularyData: Codable {
    let level: String
    let description: String
    let count: Int
    let vocabulary: [VocabularyItem]
}

enum VocabularyLoader {
    /// Loads the bundled vocabulary file for a level (e.g. "N5" -> "n5_vocabulary.json").
    /// Returns an empty array when no data file exists for that level yet.
    static func load(level: String) -> [VocabularyItem] {
        let resource = "\(level.lowercased())_vocabulary"
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(VocabularyData.self, from: data)
        else {
            return []
        }
        return decoded.vocabulary
    }

    /// Loads and combines vocabulary across every level.
    static func loadAll() -> [VocabularyItem] {
        ["N5", "N4", "N3", "N2", "N1"].flatMap { load(level: $0) }
    }
}
