import Foundation

struct QuizQuestion: Identifiable {
    let id = UUID()
    let learnedID: String
    let prompt: String
    let reading: String?
    let answer: String
    let options: [String]
    let speakText: String?
    let promptIsJapanese: Bool
    /// Listening questions hide the prompt until answered and play audio instead.
    var isListening = false
    /// Writing questions ask the user to draw this kanji or kana instead of picking an option.
    var writeKanji: String? = nil
    /// False for practice that sits outside goals and reviews, like kana drills.
    var tracksProgress = true
    /// False for drills that feed reviews but don't count as learning a new item (conjugation).
    var marksLearned = true
    /// Type the answer instead of choosing it.
    var typesAnswer = false
    /// Other spellings accepted when typing (e.g. the kana form of a kanji answer).
    var acceptedAnswers: [String] = []
    /// Short rule shown after answering.
    var explanation: String? = nil
    /// Small label above the prompt, e.g. "て-form".
    var promptTag: String? = nil
    /// Read aloud after answering (the correct form).
    var answerSpeech: String? = nil
    /// True when this item hasn't been learned yet; shows a "New" badge instead of "Review".
    var isNew = false
}

enum QuizBuilder {
    /// What a question asks: the English meaning, the Japanese word, the meaning
    /// of a spoken word, or the grammar piece missing from an example sentence.
    enum Direction {
        case toEnglish
        case toJapanese
        case listening
        case fillBlank
        case writing

        nonisolated static var random: Direction { Bool.random() ? .toEnglish : .toJapanese }
        nonisolated static var randomVocab: Direction { [.toEnglish, .toJapanese, .listening].randomElement()! }
        nonisolated static var randomGrammar: Direction { [.toEnglish, .toJapanese, .fillBlank].randomElement()! }
        nonisolated static var randomKanji: Direction { [.toEnglish, .toJapanese, .writing].randomElement()! }
    }

    /// Builds a mixed-direction multiple-choice quiz from vocabulary items.
    /// `backfill` supplies new items once this list runs low (see `studyPicks`).
    nonisolated static func makeVocabularyQuiz(from items: [VocabularyItem], count: Int = 10, learnedIDs: Set<String> = [], backfill: [VocabularyItem] = []) -> [QuizQuestion] {
        let (picks, choices) = studyPicks(items, backfill: backfill, count: count, learnedIDs: learnedIDs, key: \.english) { "vocab-\($0.id)" }
        return markingNew(learnedIDs, picks.map { vocabQuestion($0, pool: choices, direction: .randomVocab) })
    }

    /// Builds a mixed-direction multiple-choice quiz from kanji items.
    nonisolated static func makeKanjiQuiz(from items: [KanjiItem], count: Int = 10, learnedIDs: Set<String> = [], backfill: [KanjiItem] = []) -> [QuizQuestion] {
        let (picks, choices) = studyPicks(items, backfill: backfill, count: count, learnedIDs: learnedIDs, key: { kanjiMeaning($0) }) { "kanji-\($0.id)" }
        return markingNew(learnedIDs, picks.map { kanjiQuestion($0, pool: choices, direction: .randomKanji) })
    }

    /// Builds a mixed-direction multiple-choice quiz from grammar points.
    nonisolated static func makeGrammarQuiz(from items: [GrammarItem], count: Int = 10, learnedIDs: Set<String> = [], backfill: [GrammarItem] = []) -> [QuizQuestion] {
        let (picks, choices) = studyPicks(items, backfill: backfill, count: count, learnedIDs: learnedIDs, key: \.meaning) { "grammar-\($0.id)" }
        return markingNew(learnedIDs, picks.map { grammarQuestion($0, pool: choices, direction: .randomGrammar) })
    }

    /// How many new (not yet learned) items a Study quiz would include, backfill included.
    nonisolated static func studyNewCount(vocabulary items: [VocabularyItem], learnedIDs: Set<String>, count: Int = 10, backfill: [VocabularyItem] = []) -> Int {
        newCount(items, backfill: backfill, count: count, learnedIDs: learnedIDs, key: \.english) { "vocab-\($0.id)" }
    }

    nonisolated static func studyNewCount(kanji items: [KanjiItem], learnedIDs: Set<String>, count: Int = 10, backfill: [KanjiItem] = []) -> Int {
        newCount(items, backfill: backfill, count: count, learnedIDs: learnedIDs, key: { kanjiMeaning($0) }) { "kanji-\($0.id)" }
    }

    nonisolated static func studyNewCount(grammar items: [GrammarItem], learnedIDs: Set<String>, count: Int = 10, backfill: [GrammarItem] = []) -> Int {
        newCount(items, backfill: backfill, count: count, learnedIDs: learnedIDs, key: \.meaning) { "grammar-\($0.id)" }
    }

    /// Picks a Study quiz: new items from the list first (in list order), then new items
    /// from `backfill` (the rest of the level, then the next level), and learned items
    /// only to fill what's left. `choices` is the pool wrong answers are drawn from.
    nonisolated private static func studyPicks<T>(
        _ items: [T], backfill: [T], count: Int, learnedIDs: Set<String>,
        key: (T) -> String, id: (T) -> String
    ) -> (picks: [T], choices: [T]) {
        let pool = deduped(items, by: key)
        guard pool.count >= 4 else { return ([], []) }

        let unlearned = pool.filter { !learnedIDs.contains(id($0)) }
        let extra = unlearned.count >= count ? [] : backfillItems(pool: pool, backfill: backfill, learnedIDs: learnedIDs, key: key, id: id)
        let learnedItems = pool.filter { learnedIDs.contains(id($0)) }.shuffled()
        let picks = Array((unlearned.prefix(count) + extra.prefix(count) + learnedItems).prefix(count)).shuffled()
        return (picks, pool + extra.prefix(count))
    }

    nonisolated private static func newCount<T>(
        _ items: [T], backfill: [T], count: Int, learnedIDs: Set<String>,
        key: (T) -> String, id: (T) -> String
    ) -> Int {
        let pool = deduped(items, by: key)
        guard pool.count >= 4 else { return 0 }
        let own = pool.filter { !learnedIDs.contains(id($0)) }.count
        guard own < count else { return count }
        return min(own + backfillItems(pool: pool, backfill: backfill, learnedIDs: learnedIDs, key: key, id: id).count, count)
    }

    /// Unlearned items from `backfill` that aren't in `pool` and don't share its answers.
    nonisolated private static func backfillItems<T>(
        pool: [T], backfill: [T], learnedIDs: Set<String>,
        key: (T) -> String, id: (T) -> String
    ) -> [T] {
        guard !backfill.isEmpty else { return [] }
        let used = Set(pool.map(key))
        return deduped(backfill, by: key).filter {
            !used.contains(key($0)) && !learnedIDs.contains(id($0))
        }
    }

    /// Flags each question that isn't learned yet so the quiz can show a "New" badge.
    nonisolated private static func markingNew(_ learnedIDs: Set<String>, _ questions: [QuizQuestion]) -> [QuizQuestion] {
        questions.map { question in
            var q = question
            q.isNew = !learnedIDs.contains(q.learnedID)
            return q
        }
    }

    /// How many due reviews today's session includes next to `newCount` new items.
    /// Reviews are capped at about half the new items (at least 3) so new items always
    /// outnumber reviews; the rest wait in the Review session. With nothing new, up to 15.
    nonisolated static func sessionReviewLimit(newCount: Int) -> Int {
        newCount == 0 ? 15 : max((newCount + 1) / 2, 3)
    }

    /// Builds a kana drill: read the kana and pick its romaji, pick the kana for
    /// a romaji, or write a single kana from its romaji.
    /// Kana that share a reading (じ/ぢ, ず/づ) are deduped so answers stay unique.
    nonisolated static func makeKanaQuiz(from items: [KanaCharacter], count: Int = 15) -> [QuizQuestion] {
        let pool = deduped(items, by: \.romaji)
        guard pool.count >= 4 else { return [] }

        return pool.shuffled().prefix(count).map { item in
            let others = pool.filter { $0.romaji != item.romaji }.shuffled().prefix(3)
            // Combinations like きゃ are two characters, so they stay multiple choice.
            let canWrite = item.kana.count == 1
            let kind = Int.random(in: 0..<(canWrite ? 3 : 2))

            if kind == 2 {
                let isKatakana = item.kana.unicodeScalars.first.map { (0x30A0...0x30FF).contains($0.value) } ?? false
                var question = QuizQuestion(
                    learnedID: "kana-\(item.kana)",
                    prompt: item.romaji,
                    // The romaji alone doesn't say which script to write.
                    reading: isKatakana ? "Write it in katakana" : "Write it in hiragana",
                    answer: item.kana,
                    options: ([item.kana] + others.map(\.kana)).shuffled(),
                    speakText: item.kana,
                    promptIsJapanese: false,
                    tracksProgress: false
                )
                question.writeKanji = item.kana
                return question
            } else if kind == 0 {
                return QuizQuestion(
                    learnedID: "kana-\(item.kana)",
                    prompt: item.kana,
                    reading: nil,
                    answer: item.romaji,
                    options: ([item.romaji] + others.map(\.romaji)).shuffled(),
                    speakText: item.kana,
                    promptIsJapanese: true,
                    tracksProgress: false
                )
            } else {
                return QuizQuestion(
                    learnedID: "kana-\(item.kana)",
                    prompt: item.romaji,
                    reading: nil,
                    answer: item.kana,
                    options: ([item.kana] + others.map(\.kana)).shuffled(),
                    speakText: nil,
                    promptIsJapanese: false,
                    tracksProgress: false
                )
            }
        }
    }

    /// Builds a mixed-direction review quiz from items that are due,
    /// drawing distractors from the full pools.
    nonisolated static func makeReviewQuiz(
        dueIDs: [String],
        vocabulary: [VocabularyItem],
        kanji: [KanjiItem],
        grammar: [GrammarItem],
        count: Int = 15
    ) -> [QuizQuestion] {
        let due = Set(dueIDs)
        var questions: [QuizQuestion] = []

        let vocabPool = deduped(vocabulary, by: \.english)
        for item in vocabPool where due.contains("vocab-\(item.id)") {
            questions.append(vocabQuestion(item, pool: vocabPool, direction: .randomVocab))
        }

        let kanjiPool = deduped(kanji) { kanjiMeaning($0) }
        for item in kanjiPool where due.contains("kanji-\(item.id)") {
            questions.append(kanjiQuestion(item, pool: kanjiPool, direction: .randomKanji))
        }

        let grammarPool = deduped(grammar, by: \.meaning)
        for item in grammarPool where due.contains("grammar-\(item.id)") {
            questions.append(grammarQuestion(item, pool: grammarPool, direction: .randomGrammar))
        }

        return Array(questions.shuffled().prefix(count))
    }

    /// Builds today's guided session: due reviews first, then new items from
    /// the chosen level. `learnedIDs` excludes items already learned, and the
    /// `new…` counts are how many of each to introduce. Distractors come from
    /// the whole level so a session still works near the end of a level.
    nonisolated static func makeDailySession(
        dueIDs: [String],
        learnedIDs: Set<String>,
        vocabulary: [VocabularyItem],
        kanji: [KanjiItem],
        grammar: [GrammarItem],
        allVocabulary: [VocabularyItem],
        allKanji: [KanjiItem],
        allGrammar: [GrammarItem],
        newVocabulary: Int,
        newKanji: Int,
        newGrammar: Int
    ) -> [QuizQuestion] {
        var fresh: [QuizQuestion] = []

        let vocabPool = deduped(vocabulary, by: \.english)
        if vocabPool.count >= 4 {
            fresh += vocabPool
                .filter { !learnedIDs.contains("vocab-\($0.id)") }
                .prefix(newVocabulary)
                .map { vocabQuestion($0, pool: vocabPool, direction: .randomVocab) }
        }

        let kanjiPool = deduped(kanji) { kanjiMeaning($0) }
        if kanjiPool.count >= 4 {
            fresh += kanjiPool
                .filter { !learnedIDs.contains("kanji-\($0.id)") }
                .prefix(newKanji)
                .map { kanjiQuestion($0, pool: kanjiPool, direction: .randomKanji) }
        }

        let grammarPool = deduped(grammar, by: \.meaning)
        if grammarPool.count >= 4 {
            fresh += grammarPool
                .filter { !learnedIDs.contains("grammar-\($0.id)") }
                .prefix(newGrammar)
                .map { grammarQuestion($0, pool: grammarPool, direction: .randomGrammar) }
        }

        for i in fresh.indices { fresh[i].isNew = true }

        // An item missed earlier today is both "due" and still unlearned; ask it once, as new.
        let freshIDs = Set(fresh.map(\.learnedID))
        let reviews = makeReviewQuiz(
            dueIDs: dueIDs.filter { !freshIDs.contains($0) },
            vocabulary: allVocabulary,
            kanji: allKanji,
            grammar: allGrammar,
            count: sessionReviewLimit(newCount: fresh.count)
        )

        // Mix them so new items show up throughout instead of after a block of reviews.
        return (reviews + fresh).shuffled()
    }

    /// How many new items today's session could still teach at a level, using the
    /// same rules as `makeDailySession` (deduped pools, at least 4 items per pool).
    /// Zero means the level is finished as far as the session is concerned.
    nonisolated static func remainingNew(
        learnedIDs: Set<String>,
        vocabulary: [VocabularyItem],
        kanji: [KanjiItem],
        grammar: [GrammarItem]
    ) -> Int {
        var count = 0
        let vocabPool = deduped(vocabulary, by: \.english)
        if vocabPool.count >= 4 {
            count += vocabPool.filter { !learnedIDs.contains("vocab-\($0.id)") }.count
        }
        let kanjiPool = deduped(kanji) { kanjiMeaning($0) }
        if kanjiPool.count >= 4 {
            count += kanjiPool.filter { !learnedIDs.contains("kanji-\($0.id)") }.count
        }
        let grammarPool = deduped(grammar, by: \.meaning)
        if grammarPool.count >= 4 {
            count += grammarPool.filter { !learnedIDs.contains("grammar-\($0.id)") }.count
        }
        return count
    }

    // MARK: - Question builders

    /// Builds one vocabulary question in the given direction.
    nonisolated private static func vocabQuestion(
        _ item: VocabularyItem,
        pool: [VocabularyItem],
        direction: Direction
    ) -> QuizQuestion {
        let japanese = item.kanji ?? item.hiragana

        switch direction {
        case .listening:
            let distractors = pool
                .filter { $0.english != item.english }
                .shuffled()
                .prefix(3)
                .map(\.english)
            return QuizQuestion(
                learnedID: "vocab-\(item.id)",
                prompt: japanese,
                reading: item.kanji != nil ? item.hiragana : nil,
                answer: item.english,
                options: ([item.english] + distractors).shuffled(),
                speakText: item.hiragana,
                promptIsJapanese: true,
                isListening: true
            )
        case .toEnglish, .fillBlank, .writing:
            let distractors = pool
                .filter { $0.english != item.english }
                .shuffled()
                .prefix(3)
                .map(\.english)
            return QuizQuestion(
                learnedID: "vocab-\(item.id)",
                prompt: japanese,
                reading: item.kanji != nil ? item.hiragana : nil,
                answer: item.english,
                options: ([item.english] + distractors).shuffled(),
                speakText: item.hiragana,
                promptIsJapanese: true
            )
        case .toJapanese:
            let distractors = pool
                .filter { ($0.kanji ?? $0.hiragana) != japanese }
                .shuffled()
                .prefix(3)
                .map { $0.kanji ?? $0.hiragana }
            return QuizQuestion(
                learnedID: "vocab-\(item.id)",
                prompt: item.english,
                reading: nil,
                answer: japanese,
                options: ([japanese] + distractors).shuffled(),
                speakText: nil,
                promptIsJapanese: false
            )
        }
    }

    /// Builds one kanji question in the given direction.
    nonisolated private static func kanjiQuestion(
        _ item: KanjiItem,
        pool: [KanjiItem],
        direction: Direction
    ) -> QuizQuestion {
        let meaning = kanjiMeaning(item)
        let reading = item.kunyomi.first ?? item.onyomi.first
        let speak = item.examples.first?.hiragana ?? item.kanji

        switch direction {
        case .toEnglish, .listening, .fillBlank:
            let distractors = pool
                .filter { kanjiMeaning($0) != meaning }
                .shuffled()
                .prefix(3)
                .map(kanjiMeaning)
            return QuizQuestion(
                learnedID: "kanji-\(item.id)",
                prompt: item.kanji,
                reading: reading,
                answer: meaning,
                options: ([meaning] + distractors).shuffled(),
                speakText: speak,
                promptIsJapanese: true
            )
        case .toJapanese, .writing:
            let distractors = pool
                .filter { $0.kanji != item.kanji }
                .shuffled()
                .prefix(3)
                .map(\.kanji)
            var isWriting = false
            if case .writing = direction { isWriting = true }

            var question = QuizQuestion(
                learnedID: "kanji-\(item.id)",
                prompt: meaning,
                // A reading narrows down which kanji to write.
                reading: isWriting ? reading : nil,
                answer: item.kanji,
                options: ([item.kanji] + distractors).shuffled(),
                speakText: nil,
                promptIsJapanese: false
            )
            // The options stay as a fallback for kanji without stroke data.
            if isWriting {
                question.writeKanji = item.kanji
            }
            return question
        }
    }

    /// Builds one grammar question in the given direction.
    nonisolated private static func grammarQuestion(
        _ item: GrammarItem,
        pool: [GrammarItem],
        direction: Direction
    ) -> QuizQuestion {
        let speak = item.examples.first?.hiragana

        if case .fillBlank = direction, let question = fillBlankQuestion(item, pool: pool) {
            return question
        }

        switch direction {
        case .toEnglish, .listening, .fillBlank, .writing:
            let distractors = pool
                .filter { $0.meaning != item.meaning }
                .shuffled()
                .prefix(3)
                .map(\.meaning)
            return QuizQuestion(
                learnedID: "grammar-\(item.id)",
                prompt: item.pattern,
                reading: item.romaji,
                answer: item.meaning,
                options: ([item.meaning] + distractors).shuffled(),
                speakText: speak,
                promptIsJapanese: true
            )
        case .toJapanese:
            let distractors = pool
                .filter { $0.pattern != item.pattern }
                .shuffled()
                .prefix(3)
                .map(\.pattern)
            return QuizQuestion(
                learnedID: "grammar-\(item.id)",
                prompt: item.meaning,
                reading: nil,
                answer: item.pattern,
                options: ([item.pattern] + distractors).shuffled(),
                speakText: nil,
                promptIsJapanese: false
            )
        }
    }

    // MARK: - Helpers

    /// Blanks the grammar piece out of an example sentence, e.g. 〜ながら:
    /// "音楽を聞きながら勉強します。" → "音楽を聞き＿＿勉強します。".
    /// Conjugated forms also match: 〜ことがある blanks "ことがあります" in
    /// "日本へ行ったことがあります。", with "ことがある" as the answer.
    /// Returns nil when no example contains the pattern, so the caller falls
    /// back to a meaning question.
    nonisolated private static func fillBlankQuestion(_ item: GrammarItem, pool: [GrammarItem]) -> QuizQuestion? {
        let pieces = patternPieces(item.pattern)
        guard !pieces.isEmpty else { return nil }

        var match: (sentence: String, answer: String, example: GrammarExample)?
        search: for example in item.examples {
            for piece in pieces {
                if let blanked = blank(piece, in: example.kanji) {
                    match = (blanked, piece, example)
                    break search
                }
            }
        }
        guard let match else { return nil }

        let ownPieces = Set(pieces)
        let others = pool
            .compactMap { patternPieces($0.pattern).first }
            .filter { !ownPieces.contains($0) && !match.example.kanji.contains($0) }
        let distractors = deduped(others) { $0 }.shuffled().prefix(3)
        guard distractors.count == 3 else { return nil }

        return QuizQuestion(
            learnedID: "grammar-\(item.id)",
            prompt: match.sentence,
            reading: match.example.english,
            answer: match.answer,
            options: ([match.answer] + distractors).shuffled(),
            speakText: nil,
            promptIsJapanese: false
        )
    }

    /// The literal pieces of a pattern, longest first. Notes in parentheses are
    /// dropped and "/" alternatives are split, so "〜ぐらい / 〜くらい" gives
    /// ["ぐらい", "くらい"] and "〜が (主語)" gives nothing. Single characters
    /// are skipped since they match too much text.
    nonisolated private static func patternPieces(_ pattern: String) -> [String] {
        let withoutNotes = pattern.replacingOccurrences(
            of: "[（(][^）)]*[）)]",
            with: "",
            options: .regularExpression
        )
        let pieces = withoutNotes
            .components(separatedBy: CharacterSet(charactersIn: "〜~／/・ "))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count >= 2 }
        return deduped(pieces) { $0 }.sorted { $0.count > $1.count }
    }

    /// Replaces the first occurrence of a grammar piece with a blank. If the
    /// exact piece isn't there, retries with its last one or two characters
    /// dropped and swallows the conjugated hiragana ending that follows.
    nonisolated private static func blank(_ piece: String, in sentence: String) -> String? {
        if let range = sentence.range(of: piece) {
            return sentence.replacingCharacters(in: range, with: "＿＿")
        }

        for drop in 1...2 {
            let stem = String(piece.dropLast(drop))
            guard stem.count >= 2, let range = sentence.range(of: stem) else { continue }

            var end = range.upperBound
            while end < sentence.endIndex, isHiragana(sentence[end]) {
                end = sentence.index(after: end)
            }
            return sentence.replacingCharacters(in: range.lowerBound..<end, with: "＿＿")
        }
        return nil
    }

    nonisolated private static func isHiragana(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        return (0x3041...0x309F).contains(scalar.value)
    }

    nonisolated private static func kanjiMeaning(_ item: KanjiItem) -> String {
        item.meaning.joined(separator: ", ")
    }

    /// Keeps only the first item for each distinct key so options stay unique.
    nonisolated private static func deduped<T>(_ items: [T], by key: (T) -> String) -> [T] {
        var seen = Set<String>()
        return items.filter { seen.insert(key($0)).inserted }
    }

    /// Picks `count` items for a Study quiz: items not learned yet come first, in list
    /// order (so Study works through the list like Today's session), then learned ones at
    /// random to fill any space. When everything is learned it's a random review.
    /// Question order is shuffled either way.
    nonisolated private static func newFirst<T>(
        _ pool: [T], count: Int, learnedIDs: Set<String>, id: (T) -> String
    ) -> [T] {
        let unlearned = pool.filter { !learnedIDs.contains(id($0)) }
        let learned = pool.filter { learnedIDs.contains(id($0)) }.shuffled()
        return Array((unlearned.prefix(count) + learned).prefix(count)).shuffled()
    }
}
