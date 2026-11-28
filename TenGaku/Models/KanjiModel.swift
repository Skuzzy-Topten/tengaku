import Foundation

struct KanjiExample: Codable, Hashable {
    let word: String
    let hiragana: String
    let romaji: String
    let english: String
}

struct KanjiItem: Codable, Identifiable {
    nonisolated var id: String { kanji }

    let kanji: String
    let meaning: [String]
    let onyomi: [String]
    let kunyomi: [String]
    let strokes: Int
    let examples: [KanjiExample]
}

struct KanjiData: Codable {
    let level: String
    let type: String
    let description: String
    let count: Int
    let kanji: [KanjiItem]
}

enum KanjiLoader {
    /// Loads the bundled kanji file for a level (e.g. "N5" -> "n5_kanji.json").
    /// Returns an empty array when no data file exists for that level yet.
    static func load(level: String) -> [KanjiItem] {
        let resource = "\(level.lowercased())_kanji"
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(KanjiData.self, from: data)
        else {
            return []
        }
        return decoded.kanji
    }

    /// Loads and combines kanji across every level.
    static func loadAll() -> [KanjiItem] {
        ["N5", "N4", "N3", "N2", "N1"].flatMap { load(level: $0) }
    }
}
