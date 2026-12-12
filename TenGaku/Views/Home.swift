import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var grammarBookmarks: GrammarBookmarkStore
    @EnvironmentObject private var kanjiBookmarks: KanjiBookmarkStore
    @EnvironmentObject private var reviews: ReviewStore

    @AppStorage("goalPeriod") private var goalPeriod: VocabularyCalendarView.GoalPeriod = .daily
    @AppStorage("goalVocabulary") private var goalVocabulary: Int = 10
    @AppStorage("goalGrammar") private var goalGrammar: Int = 3
    @AppStorage("goalKanji") private var goalKanji: Int = 5
    @AppStorage("selectedLevel") private var vocabLevel: VocabularyView.Level = .n5
    @State private var showingSettings = false
    @AppStorage("selectedAppearance") private var selectedAppearance: SettingsView.AppearanceMode = .system

    @State private var wordOfDay: VocabularyItem?

    private let calendar = Calendar.current

    private var goalInterval: DateInterval {
        calendar.dateInterval(of: goalPeriod.component, for: Date())
            ?? DateInterval(start: Date(), duration: 0)
    }

    private var vocabularyProgress: Int { learned.count(in: goalInterval, prefix: "vocab-") }
    private var grammarProgress: Int { learned.count(in: goalInterval, prefix: "grammar-") }
    private var kanjiProgress: Int { learned.count(in: goalInterval, prefix: "kanji-") }
    private var todayDone: Bool { learned.count(on: Date()) > 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    streakCard
                    LevelCard()
                    studyButton
                    if reviews.dueCount > 0 {
                        reviewButton
                    }
                    goalCard

                    NavigationLink {
                        StatsView()
                    } label: {
                        VStack(spacing: 12) {
                            HStack {
                                Text("Progress")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.secondary)
                            }
                            statsRow
                        }
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)

                    NavigationLink {
                        KanaView()
                    } label: {
                        HStack(spacing: 12) {
                            Text("あア")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.primary)
                                .frame(width: 48, height: 48)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Hiragana & Katakana")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.primary)
                                Text("Charts, audio, and drills")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)

                    NavigationLink {
                        ReadingView()
                    } label: {
                        HStack(spacing: 12) {
                            Text("読む")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.primary)
                                .frame(width: 48, height: 48)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Reading")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.primary)
                                Text("Graded passages with furigana and questions")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)

                    NavigationLink {
                        SentenceBuildingView()
                    } label: {
                        HStack(spacing: 12) {
                            Text("文")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.primary)
                                .frame(width: 48, height: 48)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sentences")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.primary)
                                Text("Word order and particle drills")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)

                    NavigationLink {
                        ConjugationView()
                    } label: {
                        HStack(spacing: 12) {
                            Text("活用")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.primary)
                                .frame(width: 48, height: 48)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Conjugation")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.primary)
                                Text("て, ない, past, potential and more")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)

                    if let wordOfDay {
                        Text("Word of the day")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)

                        NavigationLink {
                            VocabularyDetailView(item: wordOfDay, level: vocabLevel.rawValue)
                        } label: {
                            VocabularyCard(item: wordOfDay, level: vocabLevel.rawValue)
                        }
                        .buttonStyle(.pressable)
                        .tapSound(.press)
                    }
                }
                .padding()
                .padding(.bottom, 90)
            }
            .scrollEdgeEffectHidden(true, for: .bottom)
            .navigationTitle("TenGaku")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        DictionaryView()
                    } label: {
                        Image(systemName: "character.book.closed")
                    }
                    .accessibilityLabel("Dictionary")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SearchView()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("Search all levels")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                        SoundEffects.play(.press)
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
                    .presentationDragIndicator(.visible)
                    .preferredColorScheme(selectedAppearance.colorScheme)
            }
        }
        .task(id: vocabLevel) {
            loadWordOfDay()
        }
    }

    private var header: some View {
        Text(greeting)
            .font(.title3.weight(.semibold))
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var greeting: String {
        let hour = calendar.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning 👋"
        case 12..<17: return "Good afternoon 👋"
        case 17..<22: return "Good evening 👋"
        default: return "Studying late 🌙"
        }
    }

    private var studyButton: some View {
        NavigationLink {
            QuizView { makeSession() }
        } label: {
            HStack(spacing: 8) {
                Image("icon-play")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 14, height: 14)
                Text(sessionTitle)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.primary, in: Capsule())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }

    // MARK: - Today's session

    /// New items still needed to hit each goal this period, capped so a weekly
    /// or monthly goal doesn't turn one session into dozens of questions.
    private var newVocabulary: Int { min(max(goalVocabulary - vocabularyProgress, 0), 10) }
    private var newGrammar: Int { min(max(goalGrammar - grammarProgress, 0), 3) }
    private var newKanji: Int { min(max(goalKanji - kanjiProgress, 0), 5) }
    private var newTotal: Int { newVocabulary + newGrammar + newKanji }

    private var sessionTitle: String {
        let due = min(reviews.dueCount, 15)
        switch (due > 0, newTotal > 0) {
        case (true, true): return "Today's session · \(due) review · \(newTotal) new"
        case (true, false): return "Today's session · \(due) review"
        case (false, true): return "Today's session · \(newTotal) new"
        case (false, false): return "Goal met · Extra practice"
        }
    }

    /// Due reviews plus new items at the selected level, sized to the remaining
    /// goals. Once goals are met and nothing is due, falls back to extra practice.
    private func makeSession() -> [QuizQuestion] {
        // Finished this level (e.g. before this update)? Start the next one.
        let level = Placement.advanceIfFinished(learned: learned.learnedDates)?.to ?? vocabLevel.rawValue
        let vocabulary = VocabularyLoader.load(level: level)
        let kanji = KanjiLoader.load(level: level)
        let grammar = GrammarLoader.load(level: level)

        let ids = vocabulary.map { "vocab-\($0.id)" }
            + kanji.map { "kanji-\($0.id)" }
            + grammar.map { "grammar-\($0.id)" }
        let learnedIDs = Set(ids.filter { learned.isLearned($0) })

        let extra = newTotal == 0 && reviews.dueCount == 0
        let session = QuizBuilder.makeDailySession(
            dueIDs: reviews.dueIDs,
            learnedIDs: learnedIDs,
            vocabulary: vocabulary,
            kanji: kanji,
            grammar: grammar,
            allVocabulary: VocabularyLoader.loadAll(),
            allKanji: KanjiLoader.loadAll(),
            allGrammar: GrammarLoader.loadAll(),
            newVocabulary: extra ? 5 : newVocabulary,
            newKanji: extra ? 3 : newKanji,
            newGrammar: extra ? 2 : newGrammar
        )
        // A finished level has nothing new left; keep practising it instead.
        return session.isEmpty ? QuizBuilder.makeVocabularyQuiz(from: vocabulary) : session
    }

    private var reviewButton: some View {
        NavigationLink {
            ReviewSessionView()
        } label: {
            HStack(spacing: 8) {
                Image("icon-review")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                Text("Review \(reviews.dueCount) due")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }

    private var streakCard: some View {
        HStack {
            HStack(spacing: 10) {
                Image(systemName: "flame.fill")
                    .font(.title2)
                    .foregroundStyle(learned.currentStreak > 0 ? Color.orange : Color.secondary)
                    .symbolEffect(.breathe.pulse, options: .repeat(.continuous), isActive: learned.currentStreak > 0 && !todayDone)
                    .symbolEffect(.bounce.up, value: learned.currentStreak)

                VStack(alignment: .leading, spacing: 2) {
                    CountUpText(value: learned.currentStreak, font: .title.weight(.bold))
                        .foregroundColor(.primary)

                    Text("day streak")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: todayDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(todayDone ? Color.green : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))

                Text(todayDone ? "Done today" : "Study today")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .contentTransition(.opacity)
            }
            .animation(.bouncy, value: todayDone)
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var goalCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("\(goalPeriod.rawValue) goal")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)

                Spacer()
            }

            goalRow(title: "Vocabulary", progress: vocabularyProgress, target: goalVocabulary)
            goalRow(title: "Grammar", progress: grammarProgress, target: goalGrammar)
            goalRow(title: "Kanji", progress: kanjiProgress, target: goalKanji)
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func goalRow(title: String, progress: Int, target: Int) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.footnote)
                    .foregroundColor(.primary)

                Spacer()

                Text("\(progress) / \(max(target, 0))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(progress)))
                    .animation(.snappy, value: progress)
            }

            GrowingProgressBar(fraction: Double(min(progress, max(target, 1))) / Double(max(target, 1)))
        }
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            statTile(title: "Learned", value: learned.totalLearned)
            statTile(title: "Saved", value: bookmarks.words.count + grammarBookmarks.points.count + kanjiBookmarks.characters.count)
            statTile(title: "Due", value: reviews.dueCount)
        }
    }

    private func statTile(title: String, value: Int) -> some View {
        VStack(spacing: 4) {
            CountUpText(value: value)
                .foregroundColor(.primary)

            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
    }

    private func loadWordOfDay() {
        let items = VocabularyLoader.load(level: vocabLevel.rawValue)
        guard !items.isEmpty else { return }
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: Date()) ?? 0
        wordOfDay = items[dayOfYear % items.count]
    }
}

#Preview {
    HomeView()
        .environmentObject(LearnedStore())
        .environmentObject(BookmarkStore())
        .environmentObject(GrammarBookmarkStore())
        .environmentObject(KanjiBookmarkStore())
        .environmentObject(ReviewStore())
}
