import SwiftUI

/// Offline dictionary: search any word or kanji in English, romaji, kana or kanji,
/// or point the camera at Japanese text.
struct DictionaryView: View {
    var initialQuery = ""

    @State private var query = ""
    @State private var results: [DictionaryEntry] = []
    @State private var kanjiResults: [DictionaryKanji] = []
    @State private var showingScanner = false
    @State private var searchTask: Task<Void, Never>?

    private let dictionary = JapaneseDictionary.shared
    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !dictionary.isAvailable {
                    missingDictionary
                } else if trimmed.isEmpty {
                    emptyState
                } else if results.isEmpty && kanjiResults.isEmpty {
                    Text("No results for “\(trimmed)”.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else {
                    if !kanjiResults.isEmpty {
                        sectionTitle("Kanji")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(kanjiResults) { kanji in
                                    NavigationLink {
                                        DictionaryKanjiView(kanji: kanji)
                                    } label: {
                                        kanjiChip(kanji)
                                    }
                                    .buttonStyle(.pressable)
                                }
                            }
                        }
                    }
                    if !results.isEmpty {
                        sectionTitle("Words")
                        LazyVStack(spacing: 10) {
                            ForEach(results) { entry in
                                NavigationLink {
                                    DictionaryEntryView(entry: entry)
                                } label: {
                                    DictionaryRow(entry: entry)
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                    }
                }

                if dictionary.isAvailable {
                    DictionaryCredit()
                        .padding(.top, 12)
                }
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Dictionary")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "English, romaji, kana or kanji")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingScanner = true
                    SoundEffects.play(.press)
                } label: {
                    Image(systemName: "camera.viewfinder")
                }
                .accessibilityLabel("Scan text with the camera")
                .disabled(!dictionary.isAvailable)
            }
        }
        .fullScreenCover(isPresented: $showingScanner) {
            ScanLookupView()
        }
        .onAppear {
            if query.isEmpty && !initialQuery.isEmpty { query = initialQuery }
        }
        .onChange(of: query) { _, _ in scheduleSearch() }
    }

    /// Waits for a short pause in typing, then searches.
    private func scheduleSearch() {
        searchTask?.cancel()
        let text = trimmed
        searchTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            results = dictionary.search(text)
            kanjiResults = JapaneseDictionary.kanjiCharacters(in: text).prefix(8).compactMap(dictionary.kanji)
        }
    }

    // MARK: - Pieces

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                showingScanner = true
                SoundEffects.play(.press)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "camera.viewfinder")
                        .font(.title3)
                        .foregroundStyle(Color(.systemBackground))
                        .frame(width: 44, height: 44)
                        .background(Color.primary, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Scan with the camera")
                            .font(.body.weight(.semibold))
                            .foregroundColor(.primary)
                        Text("Point at a menu, sign or label, then tap the text")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                }
                .padding()
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.pressable)

            Text("Look up any Japanese word or kanji, even ones outside your N5–N1 lists. Works offline.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            sectionTitle("Try")
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(["食べました", "taberu", "station", "駅", "コンビニ", "make a reservation"], id: \.self) { sample in
                    Button {
                        query = sample
                    } label: {
                        Text(sample)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .overlay(Capsule().stroke(Color.primary.opacity(0.25), lineWidth: 1))
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    private var missingDictionary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Dictionary data not installed")
                .font(.headline)
            Text("This build doesn't include dictionary.sqlite yet. Build it with Tools/BuildDictionary.swift (see the instructions at the top of that file) and add it to Data/Dictionary.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.medium))
            .foregroundColor(.secondary)
    }

    private func kanjiChip(_ kanji: DictionaryKanji) -> some View {
        VStack(spacing: 4) {
            Text(kanji.literal)
                .font(.system(size: 34, weight: .semibold))
                .foregroundColor(.primary)
            Text(kanji.meanings.first ?? "")
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(width: 84, height: 84)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }
}

/// One search result: word, reading, short meaning, common / in-your-lists tags.
struct DictionaryRow: View {
    let entry: DictionaryEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(entry.word)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.primary)
                    if entry.showsReading {
                        Text(entry.reading)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                Text(entry.shortMeaning)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 4) {
                if let level = AppLists.vocabulary(for: entry)?.level {
                    dictionaryTag(level, filled: true)
                }
                if entry.isCommon {
                    dictionaryTag("Common", filled: false)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 6))
    }
}

private func dictionaryTag(_ text: String, filled: Bool) -> some View {
    Text(text)
        .font(.caption2.weight(.semibold))
        .foregroundStyle(filled ? Color(.systemBackground) : Color.secondary)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(filled ? Color.primary : Color.clear, in: Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(filled ? 0 : 0.25), lineWidth: 1))
}

// MARK: - Word page

struct DictionaryEntryView: View {
    let entry: DictionaryEntry

    @EnvironmentObject private var bookmarks: BookmarkStore

    private var inLists: (item: VocabularyItem, level: String)? { AppLists.vocabulary(for: entry) }

    /// Saved words go into the Vocabulary bookmarks, so they can be studied later.
    private var bookmark: BookmarkedWord {
        if let inLists { return BookmarkedWord(level: inLists.level, item: inLists.item) }
        let romaji = entry.reading.applyingTransform(.toLatin, reverse: false) ?? entry.reading
        return BookmarkedWord(level: "Dictionary", item: VocabularyItem(
            kanji: entry.word == entry.reading ? nil : entry.word,
            hiragana: entry.reading,
            romaji: romaji,
            english: entry.senses.first?.g.prefix(3).joined(separator: ", ") ?? "",
            type: entry.senses.first?.partsOfSpeech.first ?? "Word",
            tier: "Dictionary"
        ))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if let inLists {
                    NavigationLink {
                        VocabularyDetailView(item: inLists.item, level: inLists.level)
                    } label: {
                        HStack {
                            Image(systemName: "graduationcap.fill")
                            Text("In your \(inLists.level) vocabulary · open study page")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                        }
                        .foregroundColor(.primary)
                        .padding()
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.pressable)
                }

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(entry.senses.enumerated()), id: \.offset) { index, sense in
                        senseRow(index + 1, sense)
                    }
                }

                if !entry.otherForms.isEmpty || !entry.otherReadings.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Other forms")
                            .font(.footnote.weight(.medium))
                            .foregroundColor(.secondary)
                        Text((entry.otherForms + entry.otherReadings).joined(separator: "・"))
                            .font(.subheadline)
                    }
                }

                let kanji = entry.kanjiCharacters.compactMap(JapaneseDictionary.shared.kanji)
                if !kanji.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Kanji in this word")
                            .font(.footnote.weight(.medium))
                            .foregroundColor(.secondary)
                        ForEach(kanji) { k in
                            NavigationLink {
                                DictionaryKanjiView(kanji: k)
                            } label: {
                                HStack(spacing: 14) {
                                    Text(k.literal)
                                        .font(.system(size: 30, weight: .semibold))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(k.meanings.prefix(3).joined(separator: ", "))
                                            .font(.subheadline)
                                        Text((k.onyomi.prefix(2) + k.kunyomi.prefix(2)).joined(separator: "・"))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(Color.secondary)
                                }
                                .foregroundColor(.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }

                DictionaryCredit()
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle(entry.word)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    bookmarks.toggle(bookmark)
                    SoundEffects.play(bookmarks.isBookmarked(bookmark) ? .bookmark : .unbookmark)
                } label: {
                    Image(systemName: bookmarks.isBookmarked(bookmark) ? "bookmark.fill" : "bookmark")
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel("Save to Vocabulary bookmarks")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            if entry.showsReading {
                Text(entry.reading)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            HStack(alignment: .center, spacing: 12) {
                Text(entry.word)
                    .font(.system(size: 44, weight: .semibold))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Button {
                    Speaker.speak(entry.reading)
                } label: {
                    Image("icon-voice")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                        .foregroundStyle(Color.secondary)
                        .frame(width: 34, height: 34)
                        .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 6) {
                if entry.isCommon { dictionaryTag("Common word", filled: false) }
                if let level = inLists?.level { dictionaryTag(level, filled: true) }
            }
        }
    }

    private func senseRow(_ number: Int, _ sense: DictionarySense) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number).")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                if !sense.partsOfSpeech.isEmpty {
                    Text(sense.partsOfSpeech.joined(separator: " · "))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text(sense.glosses.joined(separator: "; "))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                if !sense.notes.isEmpty {
                    Text(sense.notes.joined(separator: " · "))
                        .font(.caption)
                        .italic()
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

// MARK: - Kanji page

struct DictionaryKanjiView: View {
    let kanji: DictionaryKanji

    @State private var words: [DictionaryEntry] = []

    private var inLists: (item: KanjiItem, level: String)? { AppLists.kanji(kanji.literal) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 18) {
                    Text(kanji.literal)
                        .font(.system(size: 88, weight: .semibold))
                        .frame(width: 120, height: 120)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(kanji.meanings.joined(separator: ", "))
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        if kanji.strokes > 0 {
                            Text("\(kanji.strokes) strokes")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        if let grade = kanji.gradeText {
                            Text(grade)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        if let frequency = kanji.frequency {
                            Text("#\(frequency) most used in newspapers")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                if let inLists {
                    NavigationLink {
                        KanjiDetailView(item: inLists.item, level: inLists.level)
                    } label: {
                        HStack {
                            Image(systemName: "pencil.tip")
                            Text("In your \(inLists.level) kanji · stroke order and writing")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                        }
                        .foregroundColor(.primary)
                        .padding()
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.pressable)
                }

                readingRow("On'yomi", kanji.onyomi)
                readingRow("Kun'yomi", kanji.kunyomi)
                if !kanji.nanori.isEmpty {
                    readingRow("In names", Array(kanji.nanori.prefix(8)))
                }

                if !words.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Common words with \(kanji.literal)")
                            .font(.footnote.weight(.medium))
                            .foregroundColor(.secondary)
                        LazyVStack(spacing: 10) {
                            ForEach(words) { entry in
                                NavigationLink {
                                    DictionaryEntryView(entry: entry)
                                } label: {
                                    DictionaryRow(entry: entry)
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                    }
                }

                DictionaryCredit()
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle(kanji.literal)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            words = JapaneseDictionary.shared.words(containing: kanji.literal)
        }
    }

    @ViewBuilder
    private func readingRow(_ title: String, _ readings: [String]) -> some View {
        if !readings.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.secondary)
                HStack(spacing: 12) {
                    Text(readings.joined(separator: "、"))
                        .font(.title3)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button {
                        // Speak the reading without the okurigana dot (た.べる → たべる).
                        Speaker.speak(readings.first!.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: "-", with: ""))
                    } label: {
                        Image("icon-voice")
                            .renderingMode(.template)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 14, height: 14)
                            .foregroundStyle(Color.secondary)
                            .frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// The EDRDG licence asks for a visible acknowledgement wherever dictionary data is shown.
struct DictionaryCredit: View {
    var body: some View {
        Text("Dictionary data: [JMdict](https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project) and [KANJIDIC2](https://www.edrdg.org/wiki/index.php/KANJIDIC_Project) © EDRDG, used under [CC BY-SA 4.0](https://www.edrdg.org/edrdg/licence.html).")
            .font(.caption2)
            .foregroundColor(.secondary)
            .tint(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
