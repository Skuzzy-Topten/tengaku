import SwiftUI

struct GrammarView: View {
    @EnvironmentObject private var learned: LearnedStore
    @Namespace private var cardZoom

    @AppStorage("selectedGrammarLevel") private var selectedLevel: Level = .n5
    @State private var selectedCategory: String = "All"
    @State private var allItems: [GrammarItem] = []
    @State private var searchText = ""

    enum Level: String, CaseIterable, Identifiable {
        case n5 = "N5"
        case n4 = "N4"
        case n3 = "N3"
        case n2 = "N2"
        case n1 = "N1"

        var id: String { rawValue }
    }

    private var categories: [String] {
        var seen = Set<String>()
        let ordered = allItems.map(\.category).filter { seen.insert($0).inserted }
        return ["All"] + ordered
    }

    private var filteredItems: [GrammarItem] {
        let base = selectedCategory == "All"
            ? allItems
            : allItems.filter { $0.category == selectedCategory }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return base }
        let lower = query.lowercased()
        return base.filter { item in
            item.pattern.contains(query)
                || item.romaji.lowercased().contains(lower)
                || item.meaning.lowercased().contains(lower)
                || item.category.lowercased().contains(lower)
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

                    HStack {
                        Text("Category")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Picker("Category", selection: $selectedCategory) {
                            ForEach(categories, id: \.self) { category in
                                Text(category.capitalized).tag(category)
                            }
                        }
                        .pickerStyle(.menu)
                        .selectSound(on: selectedCategory)
                    }

                    Divider()

                    LevelProgressRow(
                        level: selectedLevel.rawValue,
                        learned: allItems.filter { learned.isLearned("grammar-\($0.id)") }.count,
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
                        ? "No grammar available for \(selectedLevel.rawValue)."
                        : "No results for “\(searchText)” in \(selectedLevel.rawValue).")
                        .multilineTextAlignment(.center)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer()
                } else {
                    if filteredItems.count >= 4 {
                        NavigationLink {
                            QuizView { QuizBuilder.makeGrammarQuiz(from: filteredItems, learnedIDs: Set(learned.learnedDates.keys)) }
                        } label: {
                            HStack(spacing: 8) {
                                Image("icon-play")
                                    .renderingMode(.template)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 14, height: 14)
                                Text("Study")
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primary, in: Capsule())
                        }
                        .buttonStyle(.pressable)
                        .tapSound(.press)
                    }

                    HStack {
                        Text("\(filteredItems.count) points")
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
                                GrammarBookmarkView()
                            } label: {
                                circleIcon("icon-bookmark")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredItems) { item in
                                NavigationLink {
                                    GrammarDetailView(item: item, level: selectedLevel.rawValue)
                                        .navigationTransition(.zoom(sourceID: item.id, in: cardZoom))
                                } label: {
                                    GrammarCard(item: item, level: selectedLevel.rawValue)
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
            .navigationTitle("Grammar")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search grammar")
            .task(id: selectedLevel) {
                allItems = GrammarLoader.load(level: selectedLevel.rawValue)
                selectedCategory = "All"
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
    GrammarView()
        .environmentObject(GrammarBookmarkStore())
        .environmentObject(LearnedStore())
}
