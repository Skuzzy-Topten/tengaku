import SwiftUI

struct VocabularyView: View {
    @EnvironmentObject private var learned: LearnedStore
    @Namespace private var cardZoom

    @AppStorage("selectedLevel") private var selectedLevel: Level = .n5
    @AppStorage("selectedDifficulty") private var selectedDifficulty: Difficulty = .basic

    @State private var allItems: [VocabularyItem] = []
    /// The next level's words, used by Study once this level is all learned.
    @State private var nextLevelItems: [VocabularyItem] = []
    @State private var searchText = ""

    private var learnedIDs: Set<String> { Set(learned.learnedDates.keys) }

    /// New words in the selected list alone (no backfill).
    private var listNewCount: Int {
        QuizBuilder.studyNewCount(vocabulary: filteredItems, learnedIDs: learnedIDs)
    }

    /// Other difficulties at this level (harder ones first), then the next level.
    /// Study takes new words from here once the selected list is nearly all learned.
    /// Off while searching.
    private var studyBackfill: [VocabularyItem] {
        guard searchText.trimmingCharacters(in: .whitespaces).isEmpty, listNewCount < 10 else { return [] }
        let tiers = Difficulty.allCases
        guard let index = tiers.firstIndex(of: selectedDifficulty) else { return [] }
        let order = tiers[(index + 1)...] + tiers[..<index]
        return order.flatMap { tier in allItems.filter { $0.tier == tier.rawValue.lowercased() } } + nextLevelItems
    }

    /// Shown under Study when the selected list has no new words left.
    private var backfillNote: String? {
        guard listNewCount == 0, !filteredItems.isEmpty, searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let nextLevelIDs = Set(nextLevelItems.map(\.id))
        guard let source = studyBackfill.first(where: { !learned.isLearned("vocab-\($0.id)") }) else {
            return "All \(selectedLevel.rawValue) words learned 🎉"
        }
        if nextLevelIDs.contains(source.id), let next = selectedLevel.next {
            return "All \(selectedLevel.rawValue) words learned · new words come from \(next.rawValue)"
        }
        return "All \(selectedDifficulty.rawValue) words learned · new words come from \(source.tier.capitalized)"
    }

    private var filteredItems: [VocabularyItem] {
        let base = allItems.filter { $0.tier == selectedDifficulty.rawValue.lowercased() }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return base }
        let lower = query.lowercased()
        return base.filter { item in
            (item.kanji?.contains(query) ?? false)
                || item.hiragana.contains(query)
                || item.romaji.lowercased().contains(lower)
                || item.english.lowercased().contains(lower)
        }
    }

    enum Level: String, CaseIterable, Identifiable {
        case n5 = "N5"
        case n4 = "N4"
        case n3 = "N3"
        case n2 = "N2"
        case n1 = "N1"

        var id: String { rawValue }

        /// The level after this one (N5 → N4 … N2 → N1); nil for N1.
        var next: Level? {
            let all = Self.allCases
            guard let i = all.firstIndex(of: self), i + 1 < all.count else { return nil }
            return all[i + 1]
        }
    }

    enum Difficulty: String, CaseIterable, Identifiable {
        case basic = "Basic"
        case intermediate = "Intermediate"
        case advanced = "Advanced"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 12) {
                    HStack {
                        Text("Level")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Picker("Level", selection: $selectedLevel) {
                            ForEach(Level.allCases) { level in
                                Text(level.rawValue).tag(level)
                            }
                        }
                        .pickerStyle(.menu)
                        .selectSound(on: selectedLevel)
                    }

                    Divider()

                    HStack {
                        Text("Difficulty")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Picker("Difficulty", selection: $selectedDifficulty) {
                            ForEach(Difficulty.allCases) { difficulty in
                                Text(difficulty.rawValue).tag(difficulty)
                            }
                        }
                        .pickerStyle(.menu)
                        .selectSound(on: selectedDifficulty)
                    }

                    Divider()

                    LevelProgressRow(
                        level: selectedLevel.rawValue,
                        learned: allItems.filter { learned.isLearned("vocab-\($0.id)") }.count,
                        total: allItems.count
                    )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                )

                if filteredItems.isEmpty {
                    Spacer()
                    Text(searchText.isEmpty
                        ? "No vocabulary available for \(selectedLevel.rawValue) · \(selectedDifficulty.rawValue)."
                        : "No results for “\(searchText)” in \(selectedLevel.rawValue) · \(selectedDifficulty.rawValue).")
                        .multilineTextAlignment(.center)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer()
                } else {
                    if filteredItems.count >= 4 {
                        NavigationLink {
                            QuizView { QuizBuilder.makeVocabularyQuiz(from: filteredItems, learnedIDs: learnedIDs, backfill: studyBackfill) }
                        } label: {
                            HStack(spacing: 8) {
                                Image("icon-play")
                                    .renderingMode(.template)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 14, height: 14)
                                Text("Study")
                                StudyNewBadge(count: QuizBuilder.studyNewCount(vocabulary: filteredItems, learnedIDs: learnedIDs, backfill: studyBackfill))
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primary, in: Capsule())
                        }
                        .buttonStyle(.pressable)
                        .tapSound(.press)

                        if let note = backfillNote {
                            Label(note, systemImage: "sparkles")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }

                    HStack {
                        Text("\(filteredItems.count) words")
                            .font(.footnote)
                            .foregroundColor(.secondary)

                        Spacer()

                        HStack(spacing: 8) {
                            NavigationLink {
                                VocabularyCalendarView()
                            } label: {
                                Image("icon-calendar")
                                    .renderingMode(.template)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 16, height: 16)
                                    .foregroundStyle(Color.secondary)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                                    )
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                VocabularyBookmarkView()
                            } label: {
                                Image("icon-bookmark")
                                    .renderingMode(.template)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 16, height: 16)
                                    .foregroundStyle(Color.secondary)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                                    )
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredItems) { item in
                                NavigationLink {
                                    VocabularyDetailView(item: item, level: selectedLevel.rawValue)
                                        .navigationTransition(.zoom(sourceID: item.id, in: cardZoom))
                                } label: {
                                    VocabularyCard(item: item, level: selectedLevel.rawValue)
                                }
                                .buttonStyle(.pressable)
                                .tapSound(.press)
                                .matchedTransitionSource(id: item.id, in: cardZoom)
                                .cardScrollTransition()
                            }
                        }
                        .padding(.bottom, 90)
                    }
                    .scrollEdgeEffectHidden(true, for: .bottom)
                }
            }
            .padding([.top, .horizontal])
            .navigationTitle("Vocabulary")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search words")
            .task(id: selectedLevel) {
                allItems = VocabularyLoader.load(level: selectedLevel.rawValue)
                nextLevelItems = selectedLevel.next.map { VocabularyLoader.load(level: $0.rawValue) } ?? []
            }
        }
    }
}

#Preview {
    VocabularyView()
        .environmentObject(LearnedStore())
}
