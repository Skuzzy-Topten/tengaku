import Foundation

/// Conjugation rules for verbs and adjectives, plus the drill builder.
///
/// Verb groups are worked out from the word itself. Verbs ending in -iru / -eru are
/// usually る-verbs; the exceptions are listed in `godanExceptions`. A vocabulary entry
/// can override the guess with `"group": "godan" | "ichidan" | "suru" | "kuru"`.
enum ConjugationForm: String, CaseIterable, Identifiable {
    // Verbs
    case masu, nai, te, ta, nakatta, potential, passive, causative, volitional, ba, imperative
    // Adjectives
    case adjNegative, adjPast, adjPastNegative, adjTe, adjAdverb

    var id: String { rawValue }

    var isVerbForm: Bool {
        switch self {
        case .adjNegative, .adjPast, .adjPastNegative, .adjTe, .adjAdverb: return false
        default: return true
        }
    }

    static var verbForms: [ConjugationForm] { allCases.filter(\.isVerbForm) }
    static var adjectiveForms: [ConjugationForm] { allCases.filter { !$0.isVerbForm } }

    var title: String {
        switch self {
        case .masu: return "ます-form"
        case .nai: return "ない-form"
        case .te: return "て-form"
        case .ta: return "Past (た)"
        case .nakatta: return "Past negative"
        case .potential: return "Potential"
        case .passive: return "Passive"
        case .causative: return "Causative"
        case .volitional: return "Volitional"
        case .ba: return "ば-conditional"
        case .imperative: return "Command"
        case .adjNegative: return "Negative"
        case .adjPast: return "Past"
        case .adjPastNegative: return "Past negative"
        case .adjTe: return "て-form"
        case .adjAdverb: return "Adverb"
        }
    }

    /// What the form means, shown under the prompt.
    var meaning: String {
        switch self {
        case .masu: return "polite"
        case .nai: return "don't / not"
        case .te: return "connecting, ～ください"
        case .ta: return "did"
        case .nakatta: return "didn't"
        case .potential: return "can"
        case .passive: return "is done (by someone)"
        case .causative: return "make / let someone"
        case .volitional: return "let's"
        case .ba: return "if"
        case .imperative: return "do it! (blunt)"
        case .adjNegative: return "is not"
        case .adjPast: return "was"
        case .adjPastNegative: return "was not"
        case .adjTe: return "and… (linking)"
        case .adjAdverb: return "…ly"
        }
    }
}

enum VerbGroup: String {
    case godan, ichidan, suru, kuru

    var title: String {
        switch self {
        case .godan: return "う-verb"
        case .ichidan: return "る-verb"
        case .suru: return "する verb"
        case .kuru: return "来る"
        }
    }
}

enum AdjectiveKind { case i, na }

/// One conjugated result in both spellings.
struct Conjugated: Equatable {
    var written: String
    var kana: String
    /// Other correct answers, e.g. ではない next to じゃない.
    var alternates: [(written: String, kana: String)] = []

    static func == (lhs: Conjugated, rhs: Conjugated) -> Bool {
        lhs.written == rhs.written && lhs.kana == rhs.kana
    }

    var allSpellings: [String] {
        [written, kana] + alternates.flatMap { [$0.written, $0.kana] }
    }
}

enum Conjugator {
    // MARK: Verb groups

    /// -iru / -eru verbs that are actually う-verbs. Matched as a suffix of the written
    /// form, so compounds like 裏切る, 打ち切る and 気に入る are covered too.
    static let godanExceptions: [String] = [
        "帰る", "返る", "入る", "走る", "知る", "切る", "要る", "限る", "握る", "滑る", "減る",
        "参る", "散る", "茂る", "焦る", "練る", "耽る", "詰る", "遮る", "罵る", "蘇る", "甦る",
        "陥る", "翻る", "覆る", "喋る", "蹴る", "照る", "湿る", "嘲る", "捻る", "煎る", "混じる",
        "交じる", "抉る", "弄る", "齧る", "漲る", "毟る", "契る", "捩じる", "軋る", "侍る",
    ]

    /// Kana-only spellings of the same exceptions.
    static let godanKanaExceptions: Set<String> = [
        "しゃべる", "いじる", "ねじる", "かじる", "ちぎる", "ひねる", "むしる",
        "はいる", "はしる", "しる", "あせる", "すべる", "にぎる",
    ]

    /// Honorific verbs with an い masu-stem and command form.
    static let honorific: Set<String> = ["くださる", "いらっしゃる", "おっしゃる", "なさる", "ござる"]

    static func group(written: String, kana: String, override: String? = nil) -> VerbGroup {
        if let override, let group = VerbGroup(rawValue: override) { return group }
        if kana.hasSuffix("する") { return .suru }
        if written.hasSuffix("来る") || kana == "くる" { return .kuru }
        guard kana.hasSuffix("る"), kana.count >= 2 else { return .godan }

        let before = kana[kana.index(kana.endIndex, offsetBy: -2)]
        guard "いきしちにひみりぎじびぴえけせてねへめれげぜべぺ".contains(before) else { return .godan }
        if godanExceptions.contains(where: { written.hasSuffix($0) }) { return .godan }
        if written == kana && godanKanaExceptions.contains(kana) { return .godan }
        return .ichidan
    }

    /// Forms that make sense for a verb (ある has no potential, honorifics no causative…).
    static func supports(_ form: ConjugationForm, kana: String, group: VerbGroup) -> Bool {
        if kana == "ある" {
            return [.masu, .nai, .te, .ta, .nakatta, .ba].contains(form)
        }
        if honorific.contains(kana) {
            return [.masu, .nai, .te, .ta, .nakatta, .ba, .imperative].contains(form)
        }
        // One-kanji する verbs like 察する have irregular potential and passive.
        if group == .suru, kana.hasSuffix("っする") || kana.hasSuffix("んずる") {
            return [.masu, .nai, .te, .ta, .nakatta, .volitional, .ba].contains(form)
        }
        return form.isVerbForm
    }

    // MARK: Verbs

    private static let rows: [Character: (a: String, i: String, e: String, o: String)] = [
        "う": ("わ", "い", "え", "お"), "く": ("か", "き", "け", "こ"), "ぐ": ("が", "ぎ", "げ", "ご"),
        "す": ("さ", "し", "せ", "そ"), "つ": ("た", "ち", "て", "と"), "ぬ": ("な", "に", "ね", "の"),
        "ぶ": ("ば", "び", "べ", "ぼ"), "む": ("ま", "み", "め", "も"), "る": ("ら", "り", "れ", "ろ"),
    ]

    static func verb(written: String, kana: String, group: VerbGroup, form: ConjugationForm) -> Conjugated? {
        guard form.isVerbForm else { return nil }

        switch group {
        case .kuru:
            let endings: [ConjugationForm: (String, String)] = [
                .masu: ("き", "ます"), .nai: ("こ", "ない"), .te: ("き", "て"), .ta: ("き", "た"),
                .nakatta: ("こ", "なかった"), .potential: ("こ", "られる"), .passive: ("こ", "られる"),
                .causative: ("こ", "させる"), .volitional: ("こ", "よう"), .ba: ("く", "れば"), .imperative: ("こ", "い"),
            ]
            guard let pair = endings[form] else { return nil }
            let (stem, ending) = pair
            let kanaPrefix = String(kana.dropLast(2))
            let writtenPrefix = written.hasSuffix("来る") ? String(written.dropLast(2)) + "来" : kanaPrefix + stem
            return Conjugated(written: writtenPrefix + ending, kana: kanaPrefix + stem + ending)

        case .suru:
            let endings: [ConjugationForm: String] = [
                .masu: "します", .nai: "しない", .te: "して", .ta: "した", .nakatta: "しなかった",
                .potential: "できる", .passive: "される", .causative: "させる", .volitional: "しよう",
                .ba: "すれば", .imperative: "しろ",
            ]
            guard let ending = endings[form] else { return nil }
            return Conjugated(
                written: String(written.dropLast(2)) + ending,
                kana: String(kana.dropLast(2)) + ending
            )

        case .ichidan:
            let endings: [ConjugationForm: String] = [
                .masu: "ます", .nai: "ない", .te: "て", .ta: "た", .nakatta: "なかった",
                .potential: "られる", .passive: "られる", .causative: "させる", .volitional: "よう",
                .ba: "れば", .imperative: "ろ",
            ]
            guard let ending = endings[form] else { return nil }
            var result = Conjugated(written: String(written.dropLast()) + ending, kana: String(kana.dropLast()) + ending)
            if kana == "くれる" && form == .imperative {
                result = Conjugated(written: "くれ", kana: "くれ")
            }
            return result

        case .godan:
            return godan(written: written, kana: kana, form: form)
        }
    }

    private static func godan(written: String, kana: String, form: ConjugationForm) -> Conjugated? {
        guard let last = kana.last, let row = rows[last] else { return nil }
        let w = String(written.dropLast())
        let k = String(kana.dropLast())
        func both(_ ending: String) -> Conjugated { Conjugated(written: w + ending, kana: k + ending) }

        // ある → ない; honorific verbs use い as the masu stem.
        if kana == "ある" {
            if form == .nai { return Conjugated(written: "ない", kana: "ない") }
            if form == .nakatta { return Conjugated(written: "なかった", kana: "なかった") }
        }
        if honorific.contains(kana) {
            if form == .masu { return both("います") }
            if form == .imperative { return both("い") }
        }

        let isIku = kana.hasSuffix("いく") && (written.hasSuffix("行く") || written == kana)
        switch form {
        case .masu: return both(row.i + "ます")
        case .nai: return both(row.a + "ない")
        case .nakatta: return both(row.a + "なかった")
        case .potential: return both(row.e + "る")
        case .passive: return both(row.a + "れる")
        case .causative: return both(row.a + "せる")
        case .volitional: return both(row.o + "う")
        case .ba: return both(row.e + "ば")
        case .imperative: return both(row.e)
        case .te, .ta:
            let te = form == .te
            if isIku { return both(te ? "って" : "った") }
            switch last {
            case "う", "つ", "る": return both(te ? "って" : "った")
            case "む", "ぶ", "ぬ": return both(te ? "んで" : "んだ")
            case "く": return both(te ? "いて" : "いた")
            case "ぐ": return both(te ? "いで" : "いだ")
            case "す": return both(te ? "して" : "した")
            default: return nil
            }
        default: return nil
        }
    }

    // MARK: Adjectives

    /// いい and words ending in it (かっこいい) conjugate from よい. 可愛い does not.
    static func isIrregularII(written: String, kana: String) -> Bool {
        kana == "いい" || written.hasSuffix("良い") || written.hasSuffix("好い")
            || (written == kana && ["かっこいい", "ちょうどいい", "かっこういい"].contains(kana))
    }

    static func adjective(written: String, kana: String, kind: AdjectiveKind, form: ConjugationForm) -> Conjugated? {
        guard !form.isVerbForm else { return nil }

        switch kind {
        case .i:
            let irregular = isIrregularII(written: written, kana: kana)
            func stem(_ s: String) -> String {
                if irregular && s.hasSuffix("いい") { return String(s.dropLast(2)) + "よ" }
                return String(s.dropLast())
            }
            let endings: [ConjugationForm: String] = [
                .adjNegative: "くない", .adjPast: "かった", .adjPastNegative: "くなかった",
                .adjTe: "くて", .adjAdverb: "く",
            ]
            guard let ending = endings[form] else { return nil }
            return Conjugated(written: stem(written) + ending, kana: stem(kana) + ending)

        case .na:
            let w = written.hasSuffix("な") ? String(written.dropLast()) : written
            let k = kana.hasSuffix("な") ? String(kana.dropLast()) : kana
            func both(_ ending: String, _ alternate: String? = nil) -> Conjugated {
                var result = Conjugated(written: w + ending, kana: k + ending)
                if let alternate { result.alternates = [(w + alternate, k + alternate)] }
                return result
            }
            switch form {
            case .adjNegative: return both("じゃない", "ではない")
            case .adjPast: return both("だった")
            case .adjPastNegative: return both("じゃなかった", "ではなかった")
            case .adjTe: return both("で")
            case .adjAdverb: return both("に")
            default: return nil
            }
        }
    }

    // MARK: Rule text

    static func rule(verb group: VerbGroup, kana: String, form: ConjugationForm) -> String {
        let last = kana.last.map(String.init) ?? ""
        switch group {
        case .suru: return "する verb: する → \(verb(written: "する", kana: "する", group: .suru, form: form)?.kana ?? "")"
        case .kuru: return "Irregular: 来る (くる) → \(verb(written: "来る", kana: "くる", group: .kuru, form: form)?.kana ?? "")"
        case .ichidan:
            let ending = verb(written: "る", kana: "る", group: .ichidan, form: form)?.kana ?? ""
            return "る-verb: drop る, add \(ending)"
        case .godan:
            if kana.hasSuffix("いく"), form == .te || form == .ta {
                return "Exception: 行く → \(form == .te ? "行って" : "行った")"
            }
            if kana == "ある", form == .nai || form == .nakatta {
                return "Exception: ある → \(form == .nai ? "ない" : "なかった")"
            }
            let sample = godan(written: last, kana: last, form: form)?.kana ?? ""
            return "う-verb ending in \(last): \(last) → \(sample)"
        }
    }

    static func rule(adjective kind: AdjectiveKind, irregular: Bool, form: ConjugationForm) -> String {
        switch kind {
        case .i:
            let ending = adjective(written: "い", kana: "い", kind: .i, form: form)?.kana ?? ""
            return irregular
                ? "Irregular: いい conjugates from よい → よ\(ending)"
                : "い-adjective: drop い, add \(ending)"
        case .na:
            let ending = adjective(written: "", kana: "", kind: .na, form: form)?.kana ?? ""
            return "な-adjective: add \(ending)"
        }
    }

    // MARK: Common mistakes, used as wrong options

    static func verbMistakes(written: String, kana: String, group: VerbGroup, form: ConjugationForm) -> [String] {
        var out: [String] = []
        let w = String(written.dropLast())

        // Using the wrong verb group: 帰て for 帰って, 食べらない for 食べない.
        if group == .godan || group == .ichidan {
            let other: VerbGroup = group == .godan ? .ichidan : .godan
            if let wrong = verb(written: written, kana: kana, group: other, form: form) { out.append(wrong.written) }
        }
        // The wrong て/た sound change.
        if form == .te || form == .ta, group == .godan {
            let endings = form == .te ? ["って", "んで", "いて", "いで", "して"] : ["った", "んだ", "いた", "いだ", "した"]
            out += endings.map { w + $0 }
        }
        if form == .te || form == .ta, group == .ichidan {
            out.append(w + (form == .te ? "って" : "った"))
        }
        // Mixing up look-alike forms of the same verb.
        let neighbours: [ConjugationForm: [ConjugationForm]] = [
            .te: [.ta], .ta: [.te, .nakatta], .nai: [.nakatta, .masu], .nakatta: [.nai, .ta],
            .potential: [.passive, .causative], .passive: [.causative, .potential], .causative: [.passive, .potential],
            .volitional: [.imperative, .masu], .ba: [.potential, .imperative], .imperative: [.volitional, .ba],
            .masu: [.nai, .te],
        ]
        for other in neighbours[form] ?? [] {
            if let alt = verb(written: written, kana: kana, group: group, form: other) { out.append(alt.written) }
        }
        if group == .suru {
            out.append(String(written.dropLast(2)) + (form == .potential ? "しられる" : "すって"))
        }
        if group == .kuru {
            out.append(String(written.dropLast()) + (form == .nai ? "らない" : "って"))
        }
        return out
    }

    static func adjectiveMistakes(written: String, kana: String, kind: AdjectiveKind, form: ConjugationForm) -> [String] {
        var out: [String] = []
        switch kind {
        case .i:
            // Treating it like a な-adjective, or keeping the い.
            if let asNa = adjective(written: written, kana: kana, kind: .na, form: form) { out.append(asNa.written) }
            let suffix: [ConjugationForm: String] = [
                .adjNegative: "くない", .adjPast: "かった", .adjPastNegative: "くなかった", .adjTe: "くて", .adjAdverb: "く",
            ]
            if let ending = suffix[form] { out.append(written + ending) }
            if isIrregularII(written: written, kana: kana), let ending = suffix[form] {
                out.append(String(written.dropLast()) + ending) // いくない
            }
        case .na:
            // Treating it like an い-adjective: the classic きれいくない.
            let base = written.hasSuffix("な") ? String(written.dropLast()) : written
            let suffix: [ConjugationForm: String] = [
                .adjNegative: "くない", .adjPast: "かった", .adjPastNegative: "くなかった", .adjTe: "くて", .adjAdverb: "く",
            ]
            if let ending = suffix[form] { out.append(base + ending) }
            if form == .adjPast { out.append(base + "でした") }
            if form == .adjTe { out.append(base + "て") }
            if form == .adjAdverb { out.append(base + "な") }
        }
        let neighbours: [ConjugationForm: [ConjugationForm]] = [
            .adjNegative: [.adjPastNegative, .adjPast], .adjPast: [.adjPastNegative, .adjNegative],
            .adjPastNegative: [.adjNegative, .adjPast], .adjTe: [.adjAdverb, .adjNegative],
            .adjAdverb: [.adjTe, .adjNegative],
        ]
        for other in neighbours[form] ?? [] {
            if let alt = adjective(written: written, kana: kana, kind: kind, form: other) { out.append(alt.written) }
        }
        return out
    }
}

// MARK: - Drill builder

enum ConjugationDrill {
    static let idPrefix = "conj-"

    enum WordSet: String, CaseIterable, Identifiable {
        case verbs, adjectives, both
        var id: String { rawValue }
        var title: String {
            switch self {
            case .verbs: return "Verbs"
            case .adjectives: return "Adjectives"
            case .both: return "Both"
            }
        }
    }

    /// One word + form the drill can ask about.
    struct Prompt {
        let item: VocabularyItem
        let form: ConjugationForm

        var written: String { (item.kanji?.isEmpty == false) ? item.kanji! : item.hiragana }
        var learnedID: String { ConjugationDrill.idPrefix + form.rawValue + "|" + item.id }
    }

    static func prompts(level: String?, words: WordSet, forms: Set<ConjugationForm>) -> [Prompt] {
        let items = level.map { VocabularyLoader.load(level: $0) } ?? VocabularyLoader.loadAll()
        var result: [Prompt] = []
        for item in items {
            let isVerb = item.type == "verb"
            let isAdjective = item.type == "i-adjective" || item.type == "na-adjective"
            guard (isVerb && words != .adjectives) || (isAdjective && words != .verbs) else { continue }
            for form in forms where form.isVerbForm == isVerb {
                let prompt = Prompt(item: item, form: form)
                if isVerb {
                    let group = Conjugator.group(written: prompt.written, kana: item.hiragana, override: item.group)
                    guard Conjugator.supports(form, kana: item.hiragana, group: group) else { continue }
                }
                result.append(prompt)
            }
        }
        return result
    }

    static func makeQuiz(level: String, words: WordSet, forms: Set<ConjugationForm>, typed: Bool, count: Int = 10) -> [QuizQuestion] {
        // Each word appears once per round so one verb doesn't fill the quiz.
        var seen = Set<String>()
        let picked = prompts(level: level, words: words, forms: forms).shuffled().filter { seen.insert($0.item.id).inserted }
        return picked.prefix(count).compactMap { question(for: $0, typed: typed) }
    }

    /// Questions for conjugation items that are due in reviews.
    static func reviewQuestions(dueIDs: [String], typed: Bool = false) -> [QuizQuestion] {
        let due = dueIDs.filter { $0.hasPrefix(idPrefix) }
        guard !due.isEmpty else { return [] }
        let byID = Dictionary(VocabularyLoader.loadAll().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return due.compactMap { id in
            guard let prompt = prompt(forID: id, in: byID) else { return nil }
            return question(for: prompt, typed: typed)
        }
    }

    static func prompt(forID id: String, in byID: [String: VocabularyItem]) -> Prompt? {
        let body = id.dropFirst(idPrefix.count)
        guard let bar = body.firstIndex(of: "|"),
              let form = ConjugationForm(rawValue: String(body[..<bar])),
              let item = byID[String(body[body.index(after: bar)...])]
        else { return nil }
        return Prompt(item: item, form: form)
    }

    /// Answer, rule and wrong options for a prompt.
    static func solve(_ prompt: Prompt) -> (answer: Conjugated, rule: String, mistakes: [String])? {
        let item = prompt.item
        let written = prompt.written
        if item.type == "verb" {
            let group = Conjugator.group(written: written, kana: item.hiragana, override: item.group)
            guard let answer = Conjugator.verb(written: written, kana: item.hiragana, group: group, form: prompt.form) else { return nil }
            return (
                answer,
                Conjugator.rule(verb: group, kana: item.hiragana, form: prompt.form),
                Conjugator.verbMistakes(written: written, kana: item.hiragana, group: group, form: prompt.form)
            )
        } else {
            let kind: AdjectiveKind = item.type == "na-adjective" ? .na : .i
            guard let answer = Conjugator.adjective(written: written, kana: item.hiragana, kind: kind, form: prompt.form) else { return nil }
            return (
                answer,
                Conjugator.rule(adjective: kind, irregular: Conjugator.isIrregularII(written: written, kana: item.hiragana), form: prompt.form),
                Conjugator.adjectiveMistakes(written: written, kana: item.hiragana, kind: kind, form: prompt.form)
            )
        }
    }

    static func question(for prompt: Prompt, typed: Bool) -> QuizQuestion? {
        guard let solved = solve(prompt) else { return nil }
        let correct = solved.answer.written
        let accepted = Set(solved.answer.allSpellings)

        var wrong: [String] = []
        for candidate in solved.mistakes.shuffled() where !accepted.contains(candidate) && !wrong.contains(candidate) {
            wrong.append(candidate)
            if wrong.count == 3 { break }
        }
        guard typed || wrong.count >= 2 else { return nil }

        let item = prompt.item
        let reading = prompt.written == item.hiragana ? item.english : "\(item.hiragana) · \(item.english)"
        var question = QuizQuestion(
            learnedID: prompt.learnedID,
            prompt: prompt.written,
            reading: reading,
            answer: correct,
            options: ([correct] + wrong).shuffled(),
            speakText: item.hiragana,
            promptIsJapanese: true
        )
        question.marksLearned = false
        question.typesAnswer = typed
        question.acceptedAnswers = Array(accepted)
        question.promptTag = "\(prompt.form.title) · \(prompt.form.meaning)"
        let kanaNote = solved.answer.kana == correct ? "" : "（\(solved.answer.kana)）"
        question.explanation = "\(correct)\(kanaNote)\n\(solved.rule)"
        question.answerSpeech = solved.answer.kana
        return question
    }
}
