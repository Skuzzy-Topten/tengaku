import SwiftUI

/// One search result, tagged with the level it came from. The id includes the
/// level because the same word can appear in more than one level.
struct SearchHit<Item: Identifiable>: Identifiable where Item.ID == String {
    let level: String
    let item: Item

    var id: String { "\(level)-\(item.id)" }
}

/// Searches vocabulary, grammar, and kanji across every level at once.
struct SearchView: View {
    @State private var query = ""
    @State private var scope: Scope = .all

    @State private var vocabulary: [SearchHit<VocabularyItem>] = []
    @State private var grammar: [SearchHit<GrammarItem>] = []
    @State private var kanji: [SearchHit<KanjiItem>] = []

    private let levels = ["N5", "N4", "N3", "N2", "N1"]
    /// Results shown per section, so a one-letter query stays fast.
    private let limit = 30

    enum Scope: String, CaseIterable, Identifiable {
        case all = "All"
        case vocabulary = "Vocabulary"
        case grammar = "Grammar"
        case kanji = "Kanji"

        var id: String { rawValue }
    }

    private var trimmed: String { query.trimmingCharacters(in: .whitespaces) }

    private var vocabularyResults: [SearchHit<VocabularyItem>] {
        guard !trimmed.isEmpty, scope == .all || scope == .vocabulary else { return [] }
        let lower = trimmed.lowercased()
        return Array(vocabulary.filter { entry in
            let item = entry.item
            return (item.kanji?.contains(trimmed) ?? false)
                || item.hiragana.contains(trimmed)
                || item.romaji.lowercased().contains(lower)
                || item.english.lowercased().contains(lower)
        }.prefix(limit))
    }

    private var grammarResults: [SearchHit<GrammarItem>] {
        guard !trimmed.isEmpty, scope == .all || scope == .grammar else { return [] }
        let lower = trimmed.lowercased()
        return Array(grammar.filter { entry in
            let item = entry.item
            return item.pattern.contains(trimmed)
                || item.romaji.lowercased().contains(lower)
                || item.meaning.lowercased().contains(lower)
        }.prefix(limit))
    }

    private var kanjiResults: [SearchHit<KanjiItem>] {
        guard !trimmed.isEmpty, scope == .all || scope == .kanji else { return [] }
        let lower = trimmed.lowercased()
        return Array(kanji.filter { entry in
            let item = entry.item
            return item.kanji.contains(trimmed)
                || item.meaning.contains { $0.lowercased().contains(lower) }
                || item.onyomi.contains { $0.contains(trimmed) }
                || item.kunyomi.contains { $0.contains(trimmed) }
        }.prefix(limit))
    }

    /// Not in the app's lists: offer the full offline dictionary.
    private var dictionaryLink: some View {
        NavigationLink {
            DictionaryView(initialQuery: trimmed)
        } label: {
            HStack {
                Image(systemName: "character.book.closed")
                Text("Look up “\(trimmed)” in the dictionary")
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Picker("Scope", selection: $scope) {
                    ForEach(Scope.allCases) { scope in
                        Text(scope.rawValue).tag(scope)
                    }
                }
                .pickerStyle(.segmented)
                .selectSound(on: scope)

                if trimmed.isEmpty {
                    message("Search words, grammar, and kanji from N5 to N1 in English, romaji, kana, or kanji.")
                } else if vocabularyResults.isEmpty && grammarResults.isEmpty && kanjiResults.isEmpty {
                    message("No results for “\(trimmed)” in your N5–N1 lists.")
                    dictionaryLink
                } else {
                    if !kanjiResults.isEmpty {
                        section("Kanji", count: kanjiResults.count) {
                            ForEach(kanjiResults) { entry in
                                NavigationLink {
                                    KanjiDetailView(item: entry.item, level: entry.level)
                                } label: {
                                    KanjiCard(item: entry.item, level: entry.level, showsLevel: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !vocabularyResults.isEmpty {
                        section("Vocabulary", count: vocabularyResults.count) {
                            ForEach(vocabularyResults) { entry in
                                NavigationLink {
                                    VocabularyDetailView(item: entry.item, level: entry.level)
                                } label: {
                                    VocabularyCard(item: entry.item, level: entry.level, showsLevelDifficulty: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !grammarResults.isEmpty {
                        section("Grammar", count: grammarResults.count) {
                            ForEach(grammarResults) { entry in
                                NavigationLink {
                                    GrammarDetailView(item: entry.item, level: entry.level)
                                } label: {
                                    GrammarCard(item: entry.item, level: entry.level, showsLevel: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search all levels")
        .task {
            guard vocabulary.isEmpty else { return }
            vocabulary = levels.flatMap { level in VocabularyLoader.load(level: level).map { SearchHit(level: level, item: $0) } }
            grammar = levels.flatMap { level in GrammarLoader.load(level: level).map { SearchHit(level: level, item: $0) } }
            kanji = levels.flatMap { level in KanjiLoader.load(level: level).map { SearchHit(level: level, item: $0) } }
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }

    private func section<Content: View>(_ title: String, count: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)
                Spacer()
                Text(count >= limit ? "First \(limit)" : "\(count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            content()
        }
    }
}

#Preview {
    NavigationStack {
        SearchView()
            .environmentObject(LearnedStore())
            .environmentObject(BookmarkStore())
            .environmentObject(GrammarBookmarkStore())
            .environmentObject(KanjiBookmarkStore())
    }
}
