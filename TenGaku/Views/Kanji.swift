import SwiftUI

struct KanjiView: View {
    @EnvironmentObject private var learned: LearnedStore
    @Namespace private var cardZoom

    @AppStorage("selectedKanjiLevel") private var selectedLevel: Level = .n5
    @State private var allItems: [KanjiItem] = []
    /// The next level's kanji, used by Study once this level is all learned.
    @State private var nextLevelItems: [KanjiItem] = []
    @State private var searchText = ""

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

    private var learnedIDs: Set<String> { Set(learned.learnedDates.keys) }
    private var isSearching: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    /// New kanji in this level alone (no backfill).
    private var listNewCount: Int {
        QuizBuilder.studyNewCount(kanji: displayedItems, learnedIDs: learnedIDs)
    }

    /// The next level's kanji, for Study once this level is nearly all learned. Off while searching.
    private var studyBackfill: [KanjiItem] {
        isSearching || listNewCount >= 10 ? [] : nextLevelItems
    }

    /// Shown under Study when this level has no new kanji left.
    private var backfillNote: String? {
        guard listNewCount == 0, !displayedItems.isEmpty, !isSearching else { return nil }
        guard let next = selectedLevel.next,
              nextLevelItems.contains(where: { !learned.isLearned("kanji-\($0.id)") }) else {
            return "All \(selectedLevel.rawValue) kanji learned 🎉"
        }
        return "All \(selectedLevel.rawValue) kanji learned · new kanji come from \(next.rawValue)"
    }

    private var displayedItems: [KanjiItem] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return allItems }
        let lower = query.lowercased()
        return allItems.filter { item in
            item.kanji.contains(query)
                || item.meaning.contains { $0.lowercased().contains(lower) }
                || item.onyomi.contains { $0.contains(query) }
                || item.kunyomi.contains { $0.contains(query) }
        }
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

                    LevelProgressRow(
                        level: selectedLevel.rawValue,
                        learned: allItems.filter { learned.isLearned("kanji-\($0.id)") }.count,
                        total: allItems.count
                    )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                )

                if allItems.isEmpty {
                    Spacer()
                    Text("No kanji available for \(selectedLevel.rawValue).")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer()
                } else {
                    if displayedItems.count >= 4 {
                        NavigationLink {
                            QuizView { QuizBuilder.makeKanjiQuiz(from: displayedItems, learnedIDs: learnedIDs, backfill: studyBackfill) }
                        } label: {
                            HStack(spacing: 8) {
                                Image("icon-play")
                                    .renderingMode(.template)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 14, height: 14)
                                Text("Study")
                                StudyNewBadge(count: QuizBuilder.studyNewCount(kanji: displayedItems, learnedIDs: learnedIDs, backfill: studyBackfill))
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
                        Text("\(displayedItems.count) kanji")
                            .font(.footnote)
                            .foregroundColor(.secondary)

                        Spacer()

                        HStack(spacing: 8) {
                            NavigationLink {
                                VocabularyCalendarView()
                            } label: {
                                circleIcon("icon-calendar")
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                KanjiBookmarkView()
                            } label: {
                                circleIcon("icon-bookmark")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if displayedItems.isEmpty {
                                Text("No results for “\(searchText)” in \(selectedLevel.rawValue).")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 40)
                            }

                            ForEach(displayedItems) { item in
                                NavigationLink {
                                    KanjiDetailView(item: item, level: selectedLevel.rawValue)
                                        .navigationTransition(.zoom(sourceID: item.id, in: cardZoom))
                                } label: {
                                    KanjiCard(item: item, level: selectedLevel.rawValue)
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
            .navigationTitle("Kanji")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search kanji")
            .task(id: selectedLevel) {
                allItems = KanjiLoader.load(level: selectedLevel.rawValue)
                nextLevelItems = selectedLevel.next.map { KanjiLoader.load(level: $0.rawValue) } ?? []
            }
        }
    }

    private func circleIcon(_ name: String) -> some View {
        Image(name)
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
}

#Preview {
    KanjiView()
        .environmentObject(KanjiBookmarkStore())
        .environmentObject(LearnedStore())
}
