import Foundation
import SQLite3

// The offline dictionary: JMdict words and KANJIDIC2 kanji in dictionary.sqlite,
// built by Tools/BuildDictionary.swift. Read-only; every lookup is an indexed query.

struct DictionarySense: Codable, Hashable {
    let p: [String]?
    let g: [String]
    let m: [String]?
    let i: String?

    var glosses: [String] { g }
    var partsOfSpeech: [String] { DictionaryLabels.partsOfSpeech(p ?? []) }
    var notes: [String] { (m ?? []).compactMap(DictionaryLabels.misc) + (i.map { [$0] } ?? []) }
}

struct DictionaryEntry: Identifiable, Hashable {
    let id: Int
    let kanji: [String]
    let readings: [String]
    let senses: [DictionarySense]
    let rank: Int

    /// Written mostly in kana ("uk"), so show the kana as the headword.
    var usuallyKana: Bool { senses.first?.m?.contains("uk") == true }
    var word: String { (usuallyKana ? nil : kanji.first) ?? readings.first ?? "" }
    var reading: String { readings.first ?? "" }
    var showsReading: Bool { word != reading }
    var isCommon: Bool { rank < 50 }
    var shortMeaning: String { senses.prefix(2).map { $0.g.prefix(3).joined(separator: ", ") }.joined(separator: "; ") }

    /// Other spellings and readings, for the detail page.
    var otherForms: [String] { kanji.filter { $0 != word } }
    var otherReadings: [String] { Array(readings.dropFirst()) }

    var kanjiCharacters: [String] {
        var seen = Set<String>()
        return (kanji.first ?? "").unicodeScalars
            .filter(JapaneseDictionary.isKanji)
            .map { String($0) }
            .filter { seen.insert($0).inserted }
    }
}

struct DictionaryKanji: Identifiable, Hashable {
    let literal: String
    let meanings: [String]
    let onyomi: [String]
    let kunyomi: [String]
    let nanori: [String]
    let strokes: Int
    let grade: Int?
    let jlpt: Int?
    let frequency: Int?

    var id: String { literal }

    var gradeText: String? {
        switch grade {
        case .some(1...6): return "Taught in grade \(grade!)"
        case 8: return "Jōyō kanji (secondary school)"
        case 9, 10: return "Used in names"
        default: return nil
        }
    }
}

/// A piece of scanned text: a dictionary word, or a character with no match.
struct TextSegment: Identifiable, Hashable {
    let id: Int
    let text: String
    /// The dictionary form found for this piece (食べました → 食べる), or nil.
    let term: String?
}

final class JapaneseDictionary {
    static let shared = JapaneseDictionary()

    private var db: OpaquePointer?
    private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /// False until dictionary.sqlite has been built and added to Data/Dictionary.
    var isAvailable: Bool { db != nil }

    private init() {
        guard let url = Bundle.main.url(forResource: "dictionary", withExtension: "sqlite") else { return }
        // immutable=1: the bundle is read-only, so SQLite can skip locking.
        let uri = url.absoluteString + "?immutable=1"
        if sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) != SQLITE_OK {
            sqlite3_close(db)
            db = nil
        }
    }

    // MARK: - Search

    /// Words matching what was typed: kanji, kana, romaji or English.
    func search(_ raw: String, limit: Int = 40) -> [DictionaryEntry] {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isAvailable, !query.isEmpty else { return [] }

        var ids: [Int] = []
        if Self.isLatin(query) {
            let kana = Self.romajiToHiragana(query)
            if let kana { ids += termIDs(exactly: kana, limit: 5) }
            ids += englishIDs(query, limit: limit)
            if let kana { ids += termIDs(startingWith: kana, limit: 10) }
        } else {
            let term = Self.normalize(query)
            if !exists(term) {
                // 食べました → 食べる
                for candidate in Deinflector.candidates(term) where exists(candidate) {
                    ids += termIDs(exactly: candidate, limit: 3)
                }
            }
            ids += termIDs(startingWith: term, limit: limit)
        }
        return entries(Array(Self.unique(ids).prefix(limit)))
    }

    /// Entries for an exact dictionary form (used by scanned text).
    func lookup(_ term: String, limit: Int = 10) -> [DictionaryEntry] {
        guard isAvailable else { return [] }
        return entries(termIDs(exactly: Self.normalize(term), limit: limit))
    }

    func kanji(_ literal: String) -> DictionaryKanji? {
        var result: DictionaryKanji?
        query("SELECT literal, meanings, onyomi, kunyomi, nanori, strokes, grade, jlpt, freq FROM kanji WHERE literal = ?", [literal]) { s in
            result = DictionaryKanji(
                literal: text(s, 0), meanings: strings(s, 1), onyomi: strings(s, 2), kunyomi: strings(s, 3),
                nanori: strings(s, 4), strokes: Int(sqlite3_column_int(s, 5)),
                grade: optionalInt(s, 6), jlpt: optionalInt(s, 7), frequency: optionalInt(s, 8)
            )
        }
        return result
    }

    /// Common words written with this kanji, most common first.
    func words(containing literal: String, limit: Int = 30) -> [DictionaryEntry] {
        var ids: [Int] = []
        query("SELECT entry FROM kanji_words WHERE literal = ? ORDER BY rank LIMIT ?", [literal, limit]) { s in
            ids.append(Int(sqlite3_column_int64(s, 0)))
        }
        return entries(ids)
    }

    /// Splits a line of Japanese into the longest dictionary words, left to right
    /// ("駅前で待っています" → 駅前 · で · 待っています(待つ)).
    func segments(_ line: String) -> [TextSegment] {
        let chars = Array(line)
        var result: [TextSegment] = []
        var i = 0
        while i < chars.count {
            if chars[i].isWhitespace {
                i += 1
                continue
            }
            if let match = longestMatch(chars, from: i) {
                result.append(TextSegment(id: i, text: String(chars[i..<i + match.length]), term: match.term))
                i += match.length
            } else {
                result.append(TextSegment(id: i, text: String(chars[i]), term: nil))
                i += 1
            }
        }
        return result
    }

    private func longestMatch(_ chars: [Character], from start: Int) -> (length: Int, term: String)? {
        guard Self.isJapanese(chars[start]) else { return nil }
        let maxLength = min(12, chars.count - start)
        for length in stride(from: maxLength, through: 1, by: -1) {
            let piece = Self.normalize(String(chars[start..<start + length]))
            if exists(piece) { return (length, piece) }
            if length >= 2, let base = Deinflector.candidates(piece).first(where: exists) {
                return (length, base)
            }
        }
        return nil
    }

    // MARK: - Queries

    private func exists(_ term: String) -> Bool {
        var found = false
        query("SELECT 1 FROM terms WHERE term = ? LIMIT 1", [term]) { _ in found = true }
        return found
    }

    private func termIDs(exactly term: String, limit: Int) -> [Int] {
        var ids: [Int] = []
        query("SELECT entry FROM terms WHERE term = ? ORDER BY rank LIMIT ?", [term, limit]) { s in
            ids.append(Int(sqlite3_column_int64(s, 0)))
        }
        return ids
    }

    /// Exact matches first, then longer words starting with `term`.
    private func termIDs(startingWith term: String, limit: Int) -> [Int] {
        var ids: [Int] = []
        let sql = """
        SELECT entry, MAX(term = ?1) AS exact, MIN(rank) AS r FROM terms
        WHERE term >= ?1 AND term < ?2 GROUP BY entry ORDER BY exact DESC, r LIMIT ?3
        """
        query(sql, [term, term + "\u{10FFFF}", limit]) { s in
            ids.append(Int(sqlite3_column_int64(s, 0)))
        }
        return ids
    }

    private func englishIDs(_ text: String, limit: Int) -> [Int] {
        var phrase = text.lowercased()
        if phrase.hasPrefix("to ") { phrase.removeFirst(3) }
        let all = phrase.split { !($0.isLetter || $0.isNumber || $0 == "'") }.map(String.init)
        let stop: Set<String> = ["a", "an", "the", "to", "of", "be", "in", "on", "for", "or", "and"]
        var words = all.filter { !stop.contains($0) && $0.count > 1 }
        if words.isEmpty { words = all.filter { $0.count > 1 } }
        guard !words.isEmpty else { return [] }

        var ids: [Int] = []
        let marks = Array(repeating: "?", count: words.count).joined(separator: ", ")
        let sql = """
        SELECT entry, MIN(rank) AS r FROM english WHERE word IN (\(marks))
        GROUP BY entry HAVING COUNT(*) = \(words.count) ORDER BY r LIMIT ?
        """
        query(sql, words.map { $0 as Any } + [limit]) { s in
            ids.append(Int(sqlite3_column_int64(s, 0)))
        }
        return ids
    }

    private func entries(_ ids: [Int]) -> [DictionaryEntry] {
        guard !ids.isEmpty else { return [] }
        var byID: [Int: DictionaryEntry] = [:]
        let marks = Array(repeating: "?", count: ids.count).joined(separator: ", ")
        query("SELECT id, kanji, readings, senses, rank FROM entries WHERE id IN (\(marks))", ids) { s in
            let id = Int(sqlite3_column_int64(s, 0))
            let senses = (try? JSONDecoder().decode([DictionarySense].self, from: Data(text(s, 3).utf8))) ?? []
            byID[id] = DictionaryEntry(
                id: id, kanji: strings(s, 1), readings: strings(s, 2), senses: senses,
                rank: Int(sqlite3_column_int(s, 4))
            )
        }
        return ids.compactMap { byID[$0] }
    }

    private func query(_ sql: String, _ arguments: [Any] = [], row: (OpaquePointer) -> Void) {
        guard let db else { return }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return }
        defer { sqlite3_finalize(statement) }
        for (i, value) in arguments.enumerated() {
            let index = Int32(i + 1)
            if let n = value as? Int {
                sqlite3_bind_int64(statement, index, Int64(n))
            } else if let s = value as? String {
                sqlite3_bind_text(statement, index, s, -1, transient)
            }
        }
        while sqlite3_step(statement) == SQLITE_ROW {
            row(statement)
        }
    }

    private func text(_ s: OpaquePointer, _ column: Int32) -> String {
        sqlite3_column_text(s, column).map { String(cString: $0) } ?? ""
    }

    private func strings(_ s: OpaquePointer, _ column: Int32) -> [String] {
        (try? JSONDecoder().decode([String].self, from: Data(text(s, column).utf8))) ?? []
    }

    private func optionalInt(_ s: OpaquePointer, _ column: Int32) -> Int? {
        sqlite3_column_type(s, column) == SQLITE_NULL ? nil : Int(sqlite3_column_int(s, column))
    }

    // MARK: - Text helpers

    /// Katakana → hiragana (same rule as the dictionary builder).
    nonisolated static func normalize(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.unicodeScalars {
            if (0x30A1...0x30F6).contains(u.value), let h = Unicode.Scalar(u.value - 0x60) {
                out.append(h)
            } else {
                out.append(u)
            }
        }
        return String(out)
    }

    nonisolated static func isKanji(_ u: Unicode.Scalar) -> Bool {
        (0x4E00...0x9FFF).contains(u.value) || (0x3400...0x4DBF).contains(u.value)
            || (0xF900...0xFAFF).contains(u.value) || (0x20000...0x2FFFF).contains(u.value)
    }

    nonisolated static func isJapanese(_ c: Character) -> Bool {
        c.unicodeScalars.contains { u in
            isKanji(u) || (0x3040...0x30FF).contains(u.value) || u.value == 0x3005 || u.value == 0x30FC
        }
    }

    nonisolated static func kanjiCharacters(in text: String) -> [String] {
        var seen = Set<String>()
        return text.unicodeScalars.filter(isKanji).map { String($0) }.filter { seen.insert($0).inserted }
    }

    nonisolated static func isLatin(_ s: String) -> Bool {
        s.unicodeScalars.allSatisfy { $0.isASCII }
    }

    /// "taberu" → "たべる"; nil when it isn't valid romaji ("cat").
    nonisolated static func romajiToHiragana(_ s: String) -> String? {
        let letters = s.lowercased().filter { !$0.isWhitespace && $0 != "-" && $0 != "'" }
        guard !letters.isEmpty,
              let kana = letters.applyingTransform(.latinToHiragana, reverse: false),
              !kana.unicodeScalars.contains(where: { $0.isASCII }) else { return nil }
        return kana
    }

    nonisolated private static func unique(_ ids: [Int]) -> [Int] {
        var seen = Set<Int>()
        return ids.filter { seen.insert($0).inserted }
    }
}

// MARK: - Deinflection

/// Turns common conjugated forms back into dictionary forms, so 食べました, 行った,
/// 高くない and 勉強しています can be found. Candidates may not all be real words;
/// the dictionary checks each one.
enum Deinflector {
    /// (ending, replacement), longest endings first.
    nonisolated private static let rules: [(String, String)] = {
        var rules: [(String, String)] = []

        // Godan verbs: dictionary ending → i-stem, a-stem, e-stem, て, た
        let godan: [(u: String, i: String, a: String, e: String, te: String, ta: String)] = [
            ("く", "き", "か", "け", "いて", "いた"),
            ("ぐ", "ぎ", "が", "げ", "いで", "いだ"),
            ("す", "し", "さ", "せ", "して", "した"),
            ("つ", "ち", "た", "て", "って", "った"),
            ("ぬ", "に", "な", "ね", "んで", "んだ"),
            ("ぶ", "び", "ば", "べ", "んで", "んだ"),
            ("む", "み", "ま", "め", "んで", "んだ"),
            ("る", "り", "ら", "れ", "って", "った"),
            ("う", "い", "わ", "え", "って", "った"),
        ]
        let iStem = ["ます", "ました", "ません", "ませんでした", "ましょう", "たい", "たくない", "たかった", "ながら", "なさい"]
        let aStem = ["ない", "なかった", "なくて", "なければ", "れる", "れた", "れます", "せる", "せた", "せます"]
        let eStem = ["る", "ます", "ない", "ば", ""]
        let teAfter = ["", "いる", "います", "いました", "いた", "いない", "いません", "ください", "しまった", "しまう", "も", "は"]
        let taAfter = ["", "ら", "り"]

        for v in godan {
            for s in iStem { rules.append((v.i + s, v.u)) }
            for s in aStem { rules.append((v.a + s, v.u)) }
            for s in eStem { rules.append((v.e + s, v.u)) }
            for s in teAfter { rules.append((v.te + s, v.u)) }
            for s in taAfter { rules.append((v.ta + s, v.u)) }
        }
        // 行く is irregular: 行って, 行った
        for s in teAfter { rules.append(("いって" + s, "いく")) }
        for s in taAfter { rules.append(("いった" + s, "いく")) }

        // Ichidan verbs (食べる): stem + ending
        let ichidan = iStem + ["ない", "なかった", "なくて", "なければ", "られる", "られた", "られます", "させる", "させた",
                               "よう", "れば", "ろ", "て", "た", "たら"] + teAfter.map { "て" + $0 }
        for s in ichidan where !s.isEmpty { rules.append((s, "る")) }

        // する and 来る (also 勉強します → 勉強する and 勉強)
        let suru = ["します", "しました", "しません", "しませんでした", "しましょう", "したい", "しない", "しなかった",
                    "して", "した", "したら", "しよう", "される", "させる", "できる", "できます", "すれば"]
            + teAfter.map { "して" + $0 }
        for s in suru {
            rules.append((s, "する"))
            rules.append((s, ""))
        }
        let kuru = ["きます", "きました", "きません", "きたい", "こない", "こなかった", "きて", "きた", "きたら", "こよう", "これる", "られる"]
            + teAfter.map { "きて" + $0 }
        for s in kuru { rules.append((s, "くる")) }

        // い-adjectives (高い)
        for s in ["くない", "くなかった", "かった", "くて", "く", "ければ", "さ", "そう", "くありません", "くないです", "かったです"] {
            rules.append((s, "い"))
        }
        rules.append(("よくない", "いい"))
        rules.append(("よかった", "いい"))

        // Nouns and な-adjectives with です / だ / な
        for s in ["です", "でした", "では", "じゃない", "ではない", "じゃありません", "だった", "だ", "な"] {
            rules.append((s, ""))
        }

        return rules.sorted { $0.0.count > $1.0.count }
    }()

    nonisolated static func candidates(_ word: String) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for (ending, replacement) in rules where word.hasSuffix(ending) && word.count > ending.count {
            let candidate = String(word.dropLast(ending.count)) + replacement
            if candidate != word, !candidate.isEmpty, seen.insert(candidate).inserted {
                out.append(candidate)
            }
        }
        return out
    }
}

// MARK: - Labels

enum DictionaryLabels {
    nonisolated static func partsOfSpeech(_ codes: [String]) -> [String] {
        var seen = Set<String>()
        return codes.compactMap(pos).filter { seen.insert($0).inserted }
    }

    nonisolated static func pos(_ code: String) -> String? {
        switch code {
        case "n", "n-pr": return "Noun"
        case "n-adv": return "Adverbial noun"
        case "n-t": return "Time noun"
        case "n-suf": return "Noun suffix"
        case "n-pref": return "Noun prefix"
        case "pn": return "Pronoun"
        case "v1", "v1-s": return "Ichidan verb"
        case "vs", "vs-i", "vs-s", "vs-c": return "する verb"
        case "vk": return "来る verb"
        case "vz": return "ずる verb"
        case "vt": return "Transitive"
        case "vi": return "Intransitive"
        case "adj-i": return "い-adjective"
        case "adj-ix": return "い-adjective (いい)"
        case "adj-na": return "な-adjective"
        case "adj-no": return "の-adjective"
        case "adj-pn", "adj-f": return "Pre-noun adjective"
        case "adj-t": return "たる adjective"
        case "adv": return "Adverb"
        case "adv-to": return "Adverb (と)"
        case "aux", "aux-v": return "Auxiliary verb"
        case "aux-adj": return "Auxiliary adjective"
        case "conj": return "Conjunction"
        case "cop": return "Copula"
        case "ctr": return "Counter"
        case "exp": return "Expression"
        case "int": return "Interjection"
        case "num": return "Number"
        case "pref": return "Prefix"
        case "suf": return "Suffix"
        case "prt": return "Particle"
        case "unc": return nil
        default:
            if code.hasPrefix("v5") { return "Godan verb" }
            if code.hasPrefix("v2") || code.hasPrefix("v4") { return "Classical verb" }
            if code.hasPrefix("vn") || code.hasPrefix("vr") { return "Irregular verb" }
            return nil
        }
    }

    nonisolated static func misc(_ code: String) -> String? {
        switch code {
        case "uk": return "Usually written in kana"
        case "uK": return "Usually written in kanji"
        case "abbr": return "Abbreviation"
        case "col": return "Colloquial"
        case "hon": return "Honorific (尊敬語)"
        case "hum": return "Humble (謙譲語)"
        case "pol": return "Polite (丁寧語)"
        case "sl": return "Slang"
        case "arch": return "Archaic"
        case "obs": return "Obsolete"
        case "dated": return "Dated"
        case "rare": return "Rare"
        case "on-mim": return "Onomatopoeia"
        case "id": return "Idiom"
        case "yoji": return "Four-character idiom"
        case "proverb": return "Proverb"
        case "fem": return "Feminine"
        case "male": return "Masculine"
        case "vulg": return "Vulgar"
        case "derog": return "Derogatory"
        case "X": return "Rude"
        case "joc": return "Humorous"
        case "poet": return "Poetic"
        case "sens": return "Sensitive"
        case "fam": return "Familiar"
        case "chn": return "Children's language"
        case "form": return "Formal"
        case "net-sl": return "Internet slang"
        default: return nil
        }
    }
}

// MARK: - Links to the app's own lists

/// Finds a dictionary word or kanji in TenGaku's own N5–N1 lists,
/// so its page can link to the full study page (examples, quiz, stroke order).
enum AppLists {
    private static let vocabulary: [String: (item: VocabularyItem, level: String)] = {
        var map: [String: (item: VocabularyItem, level: String)] = [:]
        for level in Placement.levels {
            for item in VocabularyLoader.load(level: level) {
                let key = JapaneseDictionary.normalize(item.kanji?.isEmpty == false ? item.kanji! : item.hiragana)
                if map[key] == nil { map[key] = (item, level) }
            }
        }
        return map
    }()

    private static let kanji: [String: (item: KanjiItem, level: String)] = {
        var map: [String: (item: KanjiItem, level: String)] = [:]
        for level in Placement.levels {
            for item in KanjiLoader.load(level: level) where map[item.kanji] == nil {
                map[item.kanji] = (item, level)
            }
        }
        return map
    }()

    static func vocabulary(for entry: DictionaryEntry) -> (item: VocabularyItem, level: String)? {
        for form in entry.kanji {
            if let hit = vocabulary[JapaneseDictionary.normalize(form)] { return hit }
        }
        for reading in entry.readings {
            if let hit = vocabulary[JapaneseDictionary.normalize(reading)],
               hit.item.kanji?.isEmpty != false || entry.kanji.isEmpty { return hit }
        }
        return nil
    }

    static func kanji(_ literal: String) -> (item: KanjiItem, level: String)? {
        kanji[literal]
    }
}
