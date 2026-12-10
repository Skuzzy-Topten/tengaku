import SwiftUI

struct ConversationView: View {
    @Namespace private var cardZoom

    @AppStorage("selectedConversationLevel") private var selectedLevel: Level = .n5
    @State private var selectedSituation: String = "All"
    @State private var allItems: [ConversationItem] = []
    @State private var searchText = ""
    /// Position of each conversation in its level's file, which sets unlock order.
    @State private var order: [String: Int] = [:]
    @State private var lockedTaps: [String: Int] = [:]
    @State private var showingTest = false
    /// Level the open test is for, fixed when it starts.
    @State private var testLevel = "N5"

    @EnvironmentObject private var learned: LearnedStore
    @AppStorage(ConversationUnlocks.testedLevelsKey) private var testedLevelsRaw = ""

    enum Level: String, CaseIterable, Identifiable {
        case n5 = "N5"
        case n4 = "N4"
        case n3 = "N3"
        case n2 = "N2"
        case n1 = "N1"

        var id: String { rawValue }
    }

    private var situations: [String] {
        var seen = Set<String>()
        let ordered = allItems.map(\.situation).filter { seen.insert($0).inserted }
        return ["All"] + ordered
    }

    private var filteredItems: [ConversationItem] {
        let base = selectedSituation == "All"
            ? allItems
            : allItems.filter { $0.situation == selectedSituation }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return base }
        let lower = query.lowercased()
        return base.filter { item in
            item.title.lowercased().contains(lower)
                || (item.titleJapanese?.contains(query) ?? false)
                || item.situation.lowercased().contains(lower)
                || item.lines.contains { line in
                    line.kanji.contains(query)
                        || line.hiragana.contains(query)
                        || line.romaji.lowercased().contains(lower)
                        || line.english.lowercased().contains(lower)
                }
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
                        Text("Situation")
                            .font(.body)
                            .foregroundColor(.primary)

                        Spacer()

                        Picker("Situation", selection: $selectedSituation) {
                            ForEach(situations, id: \.self) { situation in
                                Text(situation).tag(situation)
                            }
                        }
                        .pickerStyle(.menu)
                        .selectSound(on: selectedSituation)
                    }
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
                        ? "No conversations available for \(selectedLevel.rawValue) yet."
                        : "No results for “\(searchText)” in \(selectedLevel.rawValue).")
                        .multilineTextAlignment(.center)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer()
                } else {
                    HStack {
                        Text("\(filteredItems.count) conversations")
                            .font(.footnote)
                            .foregroundColor(.secondary)

                        Spacer()

                        NavigationLink {
                            VocabularyCalendarView()
                        } label: {
                            circleIcon("icon-calendar")
                        }
                        .buttonStyle(.plain)
                    }

                    ScrollView {
                        LazyVStack(spacing: 12) {
                            unlockCard

                            ForEach(filteredItems) { item in
                                if let hint = lockHint(for: item) {
                                    Button {
                                        lockedTaps[item.id, default: 0] += 1
                                        SoundEffects.play(.locked)
                                    } label: {
                                        ConversationCard(item: item, level: selectedLevel.rawValue, lockHint: hint)
                                    }
                                    .buttonStyle(.pressable)
                                    .modifier(ShakeEffect(shakes: CGFloat(lockedTaps[item.id, default: 0])))
                                    .animation(.linear(duration: 0.4), value: lockedTaps[item.id, default: 0])
                                    .sensoryFeedback(.warning, trigger: lockedTaps[item.id, default: 0])
                                    .cardScrollTransition()
                                } else {
                                    NavigationLink {
                                        ConversationDetailView(item: item, level: selectedLevel.rawValue)
                                            .navigationTransition(.zoom(sourceID: item.id, in: cardZoom))
                                    } label: {
                                        ConversationCard(item: item, level: selectedLevel.rawValue)
                                    }
                                    .buttonStyle(.pressable)
                                    .tapSound(.press)
                                    .matchedTransitionSource(id: item.id, in: cardZoom)
                                    .cardScrollTransition()
                                }
                            }
                        }
                        .padding(.bottom, 90)
                    }
                    .scrollEdgeEffectHidden(true, for: .bottom)
                }
            }
            .padding([.top, .horizontal])
            .navigationTitle("Conversation")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search conversations")
            // Opened from here, outside the scrolling list, so redrawing the list
            // (every answer updates learned progress) can't close the test.
            .navigationDestination(isPresented: $showingTest) {
                QuizView(
                    makeQuestions: { ConversationUnlocks.makeTest(level: testLevel) },
                    passMark: ConversationUnlocks.passMark,
                    passMessage: "All \(testLevel) conversations unlocked",
                    onFinish: { score, total in
                        guard total > 0,
                              Double(score) / Double(total) >= ConversationUnlocks.passMark else { return }
                        testedLevelsRaw = ConversationUnlocks.addingTested(testLevel, to: testedLevelsRaw)
                    }
                )
            }
            .task(id: selectedLevel) {
                allItems = ConversationLoader.load(level: selectedLevel.rawValue)
                order = Dictionary(allItems.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
                selectedSituation = "All"
            }
        }
    }

    // MARK: - Unlocking

    private var level: String { selectedLevel.rawValue }

    private var isTested: Bool {
        ConversationUnlocks.testedLevels(testedLevelsRaw).contains(level)
    }

    private var levelProgress: Double {
        ConversationUnlocks.progress(level: level, learned: learned.learnedDates)
    }

    private var unlockedCount: Int {
        ConversationUnlocks.unlockedCount(total: allItems.count, progress: levelProgress, tested: isTested)
    }

    /// The next locked conversation's requirement, in file order.
    private var nextRequirement: Double? {
        allItems.indices.lazy
            .filter { !ConversationUnlocks.isUnlocked(index: $0, total: allItems.count, progress: levelProgress, tested: isTested) }
            .compactMap { ConversationUnlocks.requiredProgress(index: $0, total: allItems.count) }
            .first
    }

    private func lockHint(for item: ConversationItem) -> String? {
        guard let index = order[item.id],
              !ConversationUnlocks.isUnlocked(index: index, total: allItems.count, progress: levelProgress, tested: isTested),
              let required = ConversationUnlocks.requiredProgress(index: index, total: allItems.count)
        else { return nil }
        let needed = ConversationUnlocks.itemsNeeded(level: level, for: required, learned: learned.learnedDates)
        return "Learn \(needed) more \(level) \(needed == 1 ? "item" : "items") to unlock"
    }

    @ViewBuilder
    private var unlockCard: some View {
        if !allItems.isEmpty && searchText.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: unlockedCount == allItems.count ? "lock.open.fill" : "lock.fill")
                        .foregroundStyle(Color.primary)
                        .contentTransition(.symbolEffect(.replace))
                    Text("\(unlockedCount) of \(allItems.count) unlocked")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                        .contentTransition(.numericText(value: Double(unlockedCount)))
                    Spacer()
                    Text("\(Int(levelProgress * 100))% of \(level)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }

                GrowingProgressBar(fraction: levelProgress)

                if let next = nextRequirement {
                    Text("Next unlock at \(Int(next * 100))% — learn vocabulary, grammar and kanji in \(level).")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Button {
                        testLevel = level
                        showingTest = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                            Text("Already know \(level)? Unlock with a quick test")
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .overlay(Capsule().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)
                } else {
                    Text(isTested ? "Unlocked with the \(level) test." : "Every \(level) conversation is open. すごい!")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(14)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
            )
            .animation(.bouncy(duration: 0.4), value: unlockedCount)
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
    ConversationView()
        .environmentObject(LearnedStore())
}
