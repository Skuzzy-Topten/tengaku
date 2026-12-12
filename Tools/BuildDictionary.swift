// BuildDictionary.swift
//
// Builds TenGaku's offline dictionary (TenGaku/Data/Dictionary/dictionary.sqlite)
// from the free EDRDG files JMdict (words) and KANJIDIC2 (kanji).
// This runs on your Mac, not in the app. It is outside the TenGaku folder on purpose,
// so Xcode doesn't compile it into the app.
//
// 1. Download and unzip (double-click in Finder) into Tools/source/:
//      http://ftp.edrdg.org/pub/Nihongo/JMdict_e.gz        → Tools/source/JMdict_e
//      http://www.edrdg.org/kanjidic/kanjidic2.xml.gz      → Tools/source/kanjidic2.xml
//
// 2. In Terminal, from the tengaku folder:
//      swiftc -O -swift-version 5 Tools/BuildDictionary.swift -o /tmp/build-dictionary
//      /tmp/build-dictionary Tools/source/JMdict_e Tools/source/kanjidic2.xml TenGaku/Data/Dictionary/dictionary.sqlite
//
// Takes about 1–2 minutes. The EDRDG licence asks apps to stay up to date,
// so re-download and re-run this before each App Store release.

import Foundation
import SQLite3

let arguments = CommandLine.arguments
guard arguments.count == 4 else {
    print("Usage: build-dictionary <JMdict_e> <kanjidic2.xml> <output.sqlite>")
    exit(1)
}
let jmdictPath = arguments[1]
let kanjidicPath = arguments[2]
let outputPath = arguments[3]

// MARK: - Text helpers (the app uses the same rules)

/// Katakana → hiragana, so コーヒー and こーひー are stored and searched the same way.
func normalize(_ s: String) -> String {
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

func isKanji(_ u: Unicode.Scalar) -> Bool {
    (0x4E00...0x9FFF).contains(u.value) || (0x3400...0x4DBF).contains(u.value)
        || (0xF900...0xFAFF).contains(u.value) || (0x20000...0x2FFFF).contains(u.value)
}

let stopWords: Set<String> = [
    "a", "an", "the", "to", "of", "be", "in", "on", "for", "or", "and", "as", "at", "by", "with",
    "etc", "e", "g", "i", "s", "one", "one's", "someone", "something", "someone's", "esp", "from", "is",
]

/// Lowercased English words of a gloss, ignoring text in brackets: "to eat (food)" → ["eat"].
func englishWords(_ gloss: String) -> [String] {
    var text = gloss.lowercased()
    while let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") {
        text.removeSubrange(open...close)
    }
    let words = text.split { !($0.isLetter || $0.isNumber || $0 == "'") }.map(String.init)
    return words.filter { !stopWords.contains($0) && $0.count > 1 }
}

func json<T: Encodable>(_ value: T) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.withoutEscapingSlashes]
    return String(data: try! encoder.encode(value), encoding: .utf8)!
}

/// JMdict marks part of speech etc. with XML entities such as &n; and &v5k;.
/// Replace them with their short codes ("n", "v5k") and drop the DTD,
/// so the parser doesn't need to know them.
func loadXML(_ path: String) -> Data {
    guard let data = FileManager.default.contents(atPath: path),
          var text = String(data: data, encoding: .utf8) else {
        print("Can't read \(path). Is it unzipped?")
        exit(1)
    }
    let regex = try! NSRegularExpression(pattern: "&(?!amp;|lt;|gt;|quot;|apos;|#)([-A-Za-z0-9_.]+);")
    text = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "$1")
    if let start = text.range(of: "<!DOCTYPE"),
       let end = text.range(of: "]>", range: start.upperBound..<text.endIndex) {
        text.removeSubrange(start.lowerBound..<end.upperBound)
    }
    return Data(text.utf8)
}

// MARK: - SQLite

try? FileManager.default.removeItem(atPath: outputPath)
try? FileManager.default.createDirectory(
    atPath: (outputPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)

var db: OpaquePointer?
guard sqlite3_open(outputPath, &db) == SQLITE_OK else {
    print("Can't create \(outputPath)")
    exit(1)
}
let TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

func exec(_ sql: String) {
    var error: UnsafeMutablePointer<CChar>?
    if sqlite3_exec(db, sql, nil, nil, &error) != SQLITE_OK {
        print("SQLite error: \(String(cString: error!))")
        exit(1)
    }
}

final class Statement {
    let handle: OpaquePointer

    init(_ sql: String) {
        var s: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &s, nil) == SQLITE_OK, let s else {
            print("SQLite error: \(String(cString: sqlite3_errmsg(db)))")
            exit(1)
        }
        handle = s
    }

    func run(_ values: [Any?]) {
        sqlite3_reset(handle)
        sqlite3_clear_bindings(handle)
        for (i, value) in values.enumerated() {
            let index = Int32(i + 1)
            if let n = value as? Int {
                sqlite3_bind_int64(handle, index, Int64(n))
            } else if let s = value as? String {
                sqlite3_bind_text(handle, index, s, -1, TRANSIENT)
            } else {
                sqlite3_bind_null(handle, index)
            }
        }
        guard sqlite3_step(handle) == SQLITE_DONE else {
            print("SQLite error: \(String(cString: sqlite3_errmsg(db)))")
            exit(1)
        }
    }
}

exec("""
PRAGMA journal_mode = OFF;
PRAGMA synchronous = OFF;
CREATE TABLE entries(id INTEGER PRIMARY KEY, kanji TEXT NOT NULL, readings TEXT NOT NULL, senses TEXT NOT NULL, rank INTEGER NOT NULL);
CREATE TABLE terms(term TEXT NOT NULL, entry INTEGER NOT NULL, rank INTEGER NOT NULL, PRIMARY KEY(term, entry)) WITHOUT ROWID;
CREATE TABLE english(word TEXT NOT NULL, entry INTEGER NOT NULL, rank INTEGER NOT NULL, PRIMARY KEY(word, entry)) WITHOUT ROWID;
CREATE TABLE kanji_words(literal TEXT NOT NULL, entry INTEGER NOT NULL, rank INTEGER NOT NULL, PRIMARY KEY(literal, entry)) WITHOUT ROWID;
CREATE TABLE kanji(literal TEXT PRIMARY KEY, meanings TEXT NOT NULL, onyomi TEXT NOT NULL, kunyomi TEXT NOT NULL, nanori TEXT NOT NULL, strokes INTEGER, grade INTEGER, jlpt INTEGER, freq INTEGER) WITHOUT ROWID;
CREATE TABLE info(key TEXT PRIMARY KEY, value TEXT);
BEGIN;
""")

let insertEntry = Statement("INSERT INTO entries VALUES (?, ?, ?, ?, ?)")
let insertTerm = Statement("INSERT INTO terms VALUES (?, ?, ?) ON CONFLICT(term, entry) DO UPDATE SET rank = MIN(rank, excluded.rank)")
let insertEnglish = Statement("INSERT INTO english VALUES (?, ?, ?) ON CONFLICT(word, entry) DO UPDATE SET rank = MIN(rank, excluded.rank)")
let insertKanjiWord = Statement("INSERT INTO kanji_words VALUES (?, ?, ?) ON CONFLICT(literal, entry) DO NOTHING")
let insertKanji = Statement("INSERT OR REPLACE INTO kanji VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)")
let insertInfo = Statement("INSERT OR REPLACE INTO info VALUES (?, ?)")

// MARK: - JMdict

/// One meaning. Short keys keep the file small; the app reads the same keys.
struct Sense: Encodable {
    var p: [String]?   // part of speech codes: n, v5k, adj-i…
    var g: [String]    // English glosses
    var m: [String]?   // misc codes: uk (usually kana), hon, col…
    var i: String?     // extra info
}

final class JMdictParser: NSObject, XMLParserDelegate {
    var text = ""
    var id = 0
    var kanji: [String] = []
    var readings: [String] = []
    var priorities: Set<String> = []
    var senses: [Sense] = []
    var pos: [String] = []
    var misc: [String] = []
    var glosses: [String] = []
    var info: [String] = []
    var lastPos: [String] = []
    var count = 0

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        text = ""
        switch name {
        case "entry":
            kanji = []; readings = []; priorities = []; senses = []; lastPos = []
        case "sense":
            pos = []; misc = []; glosses = []; info = []
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "ent_seq": id = Int(t) ?? 0
        case "keb": kanji.append(t)
        case "reb": readings.append(t)
        case "ke_pri", "re_pri": priorities.insert(t)
        case "pos": pos.append(t)
        case "misc": misc.append(t)
        case "gloss": if !t.isEmpty { glosses.append(t) }
        case "s_inf": info.append(t)
        case "sense":
            // A sense without part of speech uses the one before it.
            if pos.isEmpty { pos = lastPos } else { lastPos = pos }
            if !glosses.isEmpty {
                senses.append(Sense(
                    p: pos.isEmpty ? nil : pos,
                    g: glosses,
                    m: misc.isEmpty ? nil : misc,
                    i: info.isEmpty ? nil : info.joined(separator: "; ")
                ))
            }
        case "entry":
            write()
        default:
            break
        }
        text = ""
    }

    /// Lower is more common. news1/ichi1/spec/gai1 words are "common";
    /// nfXX (01–48) orders them by newspaper frequency.
    func rank() -> Int {
        let common: Set<String> = ["news1", "ichi1", "spec1", "spec2", "gai1"]
        let nf = priorities.compactMap { $0.hasPrefix("nf") ? Int($0.dropFirst(2)) : nil }.min()
        if !priorities.isDisjoint(with: common) { return nf ?? 49 }
        return priorities.isEmpty ? 99 : 70
    }

    func write() {
        guard id > 0, !readings.isEmpty, !senses.isEmpty else { return }
        let r = rank()
        insertEntry.run([id, json(kanji), json(readings), json(senses), r])

        for (i, k) in kanji.enumerated() {
            insertTerm.run([normalize(k), id, r * 4 + min(i, 3)])
        }
        for (i, reading) in readings.enumerated() {
            insertTerm.run([normalize(reading), id, r * 4 + min(i, 3)])
        }

        // English words from the first five meanings. An exact gloss ("eat" for "to eat")
        // and earlier meanings rank higher.
        for (s, sense) in senses.prefix(5).enumerated() {
            for gloss in sense.g {
                var plain = gloss.lowercased()
                if plain.hasPrefix("to ") { plain.removeFirst(3) }
                for word in englishWords(gloss) {
                    let exact = plain == word ? 0 : 4
                    insertEnglish.run([word, id, r * 16 + exact + min(s, 3)])
                }
            }
        }

        // Common words, listed on each kanji's page.
        if r < 99 {
            var seen = Set<String>()
            for k in kanji {
                for u in k.unicodeScalars where isKanji(u) {
                    let literal = String(u)
                    if seen.insert(literal).inserted {
                        insertKanjiWord.run([literal, id, r])
                    }
                }
            }
        }

        count += 1
        if count % 20000 == 0 { print("  \(count) words…") }
    }
}

print("Reading JMdict…")
let jmdict = JMdictParser()
let jmdictXML = XMLParser(data: loadXML(jmdictPath))
jmdictXML.delegate = jmdict
guard jmdictXML.parse() else {
    print("JMdict parse error: \(jmdictXML.parserError?.localizedDescription ?? "unknown")")
    exit(1)
}
print("  \(jmdict.count) words")

// MARK: - KANJIDIC2

final class KanjidicParser: NSObject, XMLParserDelegate {
    var text = ""
    var literal = ""
    var meanings: [String] = []
    var onyomi: [String] = []
    var kunyomi: [String] = []
    var nanori: [String] = []
    var strokes = 0, grade = 0, jlpt = 0, freq = 0
    var readingType: String?
    var meaningLanguage: String?
    var count = 0

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        text = ""
        switch name {
        case "character":
            literal = ""; meanings = []; onyomi = []; kunyomi = []; nanori = []
            strokes = 0; grade = 0; jlpt = 0; freq = 0
        case "reading":
            readingType = attributes["r_type"]
        case "meaning":
            meaningLanguage = attributes["m_lang"]
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "literal": literal = t
        case "stroke_count": if strokes == 0 { strokes = Int(t) ?? 0 }
        case "grade": grade = Int(t) ?? 0
        case "jlpt": jlpt = Int(t) ?? 0
        case "freq": freq = Int(t) ?? 0
        case "reading":
            if readingType == "ja_on" { onyomi.append(t) }
            if readingType == "ja_kun" { kunyomi.append(t) }
        case "meaning":
            if meaningLanguage == nil { meanings.append(t) }   // no m_lang = English
        case "nanori": nanori.append(t)
        case "character":
            guard !literal.isEmpty, !meanings.isEmpty || !onyomi.isEmpty || !kunyomi.isEmpty else { break }
            insertKanji.run([
                literal, json(meanings), json(onyomi), json(kunyomi), json(nanori),
                strokes, grade == 0 ? nil : grade, jlpt == 0 ? nil : jlpt, freq == 0 ? nil : freq,
            ])
            count += 1
        default:
            break
        }
        text = ""
    }
}

print("Reading KANJIDIC2…")
let kanjidic = KanjidicParser()
let kanjidicXML = XMLParser(data: loadXML(kanjidicPath))
kanjidicXML.delegate = kanjidic
guard kanjidicXML.parse() else {
    print("KANJIDIC2 parse error: \(kanjidicXML.parserError?.localizedDescription ?? "unknown")")
    exit(1)
}
print("  \(kanjidic.count) kanji")

// MARK: - Finish

let formatter = ISO8601DateFormatter()
formatter.formatOptions = [.withFullDate]
insertInfo.run(["built", formatter.string(from: Date())])
insertInfo.run(["words", String(jmdict.count)])
insertInfo.run(["kanji", String(kanjidic.count)])

exec("COMMIT;")
print("Compacting…")
exec("VACUUM;")
sqlite3_close(db)

let size = (try? FileManager.default.attributesOfItem(atPath: outputPath)[.size] as? Int) ?? 0
print("Done: \(outputPath) (\(size / 1_000_000) MB)")
