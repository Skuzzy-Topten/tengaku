import Foundation

struct GrammarExample: Codable, Hashable {
    let kanji: String
    let hiragana: String
    let romaji: String
    let english: String
}

struct GrammarItem: Codable, Identifiable {
    nonisolated var id: String { "\(pattern)-\(romaji)" }

    let pattern: String
    let romaji: String
    let meaning: String
    let structure: String
    let category: String
    let explanation: String
    let examples: [GrammarExample]
}

struct GrammarData: Codable {
    let level: String
    let type: String
    let description: String
    let count: Int
    let grammar: [GrammarItem]
}

enum GrammarLoader {
    /// Loads the bundled grammar file for a level (e.g. "N5" -> "n5_grammar.json").
    /// Returns an empty array when no data file exists for that level yet.
    static func load(level: String) -> [GrammarItem] {
        let resource = "\(level.lowercased())_grammar"
        guard
            let url = Bundle.main.url(forResource: resource, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(GrammarData.self, from: data)
        else {
            return []
        }
        return decoded.grammar
    }

    /// Loads and combines grammar across every level.
    static func loadAll() -> [GrammarItem] {
        ["N5", "N4", "N3", "N2", "N1"].flatMap { load(level: $0) }
    }
}
