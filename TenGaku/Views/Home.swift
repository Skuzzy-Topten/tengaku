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
    @AppStorage("selectedReadingLevel") private var readingLevel = "N5"
    @State private var showingSettings = false
    @AppStorage("selectedAppearance") private var selectedAppearance: SettingsView.AppearanceMode = .system

    @State private var wordOfDay: VocabularyItem?
    @State private var readingIDs: [String] = []

    private let calendar = Calendar.current

    private var goalInterval: DateInterval {
        calendar.dateInterval(of: goalPeriod.component, for: Date())
            ?? DateInterval(start: Date(), duration: 0)
    }

    private var vocabularyProgress: Int { learned.count(in: goalInterval, prefix: "vocab-") }
    private var grammarProgress: Int { learned.count(in: goalInterval, prefix: "grammar-") }
    private var kanjiProgress: Int { learned.count(in: goalInterval, prefix: "kanji-") }
    private var todayDone: Bool { learned.count(on: Date()) > 0 }

    /// All three goals together, 0...1, for the bar on the Today card.
    private var goalFraction: Double {
        let done = min(vocabularyProgress, goalVocabulary) + min(grammarProgress, goalGrammar) + min(kanjiProgress, goalKanji)
        let total = max(goalVocabulary + goalGrammar + goalKanji, 1)
        return Double(done) / Double(total)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                        .riseIn(delay: 0)
                    todayCard
                        .riseIn(delay: 0.05)

                    sectionTitle("Practice")
                        .riseIn(delay: 0.1)
                    practiceGrid
                        .riseIn(delay: 0.12)
                    kanjiMatchTile
                        .riseIn(delay: 0.14)

                    if let wordOfDay {
                        VStack(alignment: .leading, spacing: 10) {
                            sectionTitle("Word of the day")
                            NavigationLink {
                                VocabularyDetailView(item: wordOfDay, level: vocabLevel.rawValue)
                            } label: {
                                VocabularyCard(item: wordOfDay, level: vocabLevel.rawValue)
                            }
                            .buttonStyle(.pressable)
                            .tapSound(.press)
                        }
                        .riseIn(delay: 0.16)
                    }

                    progressCard
                        .riseIn(delay: 0.2)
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
        .task(id: readingLevel) {
            readingIDs = ReadingLoader.load(level: readingLevel).map { "reading-\($0.id)" }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
            streakChip
        }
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

    /// Streak count with the flame; pulses until something is learned today.
    private var streakChip: some View {
        let active = learned.currentStreak > 0
        return VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(active ? Color.orange : Color.secondary)
                    .symbolEffect(.breathe.pulse, options: .repeat(.continuous), isActive: active && !todayDone)
                    .symbolEffect(.bounce.up, value: learned.currentStreak)
                CountUpText(value: learned.currentStreak, font: .title3.weight(.bold))
                    .foregroundColor(.primary)
            }
            Text(todayDone ? "Done today" : "Study today")
                .font(.caption2.weight(.medium))
                .foregroundColor(todayDone ? .green : .secondary)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(active ? 0.12 : 0.05), in: RoundedRectangle(cornerRadius: 14))
        .animation(.bouncy, value: todayDone)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(learned.currentStreak)-day streak, \(todayDone ? "done today" : "not studied today yet")")
    }

    // MARK: - Today card

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(vocabLevel.rawValue) · \(goalPeriod.rawValue) goal")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text(sessionHeadline)
                .font(.title2.weight(.bold))
                .foregroundColor(.primary)
                .contentTransition(.numericText())

            VStack(alignment: .leading, spacing: 8) {
                GrowingProgressBar(fraction: goalFraction)
                HStack(spacing: 14) {
                    goalPill("Words", vocabularyProgress, goalVocabulary)
                    goalPill("Grammar", grammarProgress, goalGrammar)
                    goalPill("Kanji", kanjiProgress, goalKanji)
                }
            }

            sessionBadges

            NavigationLink {
                QuizView { makeSession() }
            } label: {
                HStack(spacing: 8) {
                    Image("icon-play")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 14, height: 14)
                    Text(newTotal == 0 ? "Extra practice" : "Start today's session")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.primary, in: Capsule())
            }
            .buttonStyle(.pressable)
            .tapSound(.press)

            Divider()

            levelRow
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color.orange.opacity(0.14), Color.red.opacity(0.06), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20)
        )
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.primary.opacity(0.12), lineWidth: 1))
    }

    private var sessionHeadline: String {
        let due = sessionReviews
        if newTotal == 0 { return "Goal met 🎉" }
        return due > 0 ? "\(due) to review · \(newTotal) new" : "\(newTotal) new to learn"
    }

    /// Small badges above the Start button: new items per type, then reviews.
    private var sessionBadges: some View {
        HStack(spacing: 6) {
            if sessionVocabulary > 0 { sessionBadge("\(sessionVocabulary) new words", tint: .orange) }
            if sessionKanji > 0 { sessionBadge("\(sessionKanji) new kanji", tint: .orange) }
            if sessionGrammar > 0 { sessionBadge("\(sessionGrammar) new grammar", tint: .orange) }
            if sessionReviews > 0 { sessionBadge("\(sessionReviews) review", tint: .secondary) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func sessionBadge(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.14), in: Capsule())
            .contentTransition(.numericText())
    }

    private func goalPill(_ title: String, _ progress: Int, _ target: Int) -> some View {
        let met = target > 0 && progress >= target
        return HStack(spacing: 4) {
            Image(systemName: met ? "checkmark.circle.fill" : "circle")
                .font(.caption2)
                .foregroundStyle(met ? Color.green : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
            Text("\(title) \(min(progress, max(target, 0)))/\(max(target, 0))")
                .font(.caption.monospacedDigit())
                .foregroundColor(met ? .primary : .secondary)
                .contentTransition(.numericText(value: Double(progress)))
        }
        .animation(.snappy, value: progress)
    }

    /// XP level, its bar and the badge count; opens Achievements.
    private var levelRow: some View {
        let stats = Achievements.stats(learned: learned, reviews: reviews)
        let level = Achievements.level(for: stats.xp)
        let badges = Achievements.badges.filter { $0.isEarned(stats) }.count
        return NavigationLink {
            AchievementsView()
        } label: {
            HStack(spacing: 12) {
                Text("Lv \(level)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundColor(.primary)
                    .contentTransition(.numericText(value: Double(level)))
                GrowingProgressBar(fraction: Achievements.progressToNext(xp: stats.xp))
                HStack(spacing: 3) {
                    Image(systemName: "rosette")
                    Text("\(badges)")
                        .monospacedDigit()
                }
                .font(.caption)
                .foregroundColor(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
        .accessibilityLabel("Level \(level), \(stats.xp) XP, \(badges) badges. Open achievements")
    }

    // MARK: - Practice grid

    private var practiceGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            reviewsTile

            NavigationLink { ReadingView() } label: {
                PracticeTile(glyph: "読", title: "Reading", subtitle: readingSubtitle, tint: .indigo)
            }
            .buttonStyle(.pressable).tapSound(.press)

            NavigationLink { SentenceBuildingView() } label: {
                PracticeTile(glyph: "文", title: "Sentences", subtitle: "Word order · particles", tint: .purple)
            }
            .buttonStyle(.pressable).tapSound(.press)

            NavigationLink { ConjugationView() } label: {
                PracticeTile(glyph: "活", title: "Conjugation", subtitle: "て, ない, past…", tint: .orange)
            }
            .buttonStyle(.pressable).tapSound(.press)

            NavigationLink { KanaView() } label: {
                PracticeTile(glyph: "あ", title: "Kana", subtitle: "Charts · audio · drills", tint: .pink)
            }
            .buttonStyle(.pressable).tapSound(.press)

            NavigationLink { DictionaryView() } label: {
                PracticeTile(glyph: "辞", title: "Dictionary", subtitle: "Any word · camera", tint: .blue)
            }
            .buttonStyle(.pressable).tapSound(.press)
        }
    }

    /// Full-width game tile under the grid (keeps the grid an even 2 × 3).
    private var kanjiMatchTile: some View {
        NavigationLink { KanjiMatchView() } label: {
            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    Text("日")
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption2.weight(.bold))
                    Text("sun")
                        .font(.caption.weight(.semibold))
                }
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.green)
                .frame(width: 92, height: 46)
                .background(Color.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Kanji Match")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(kanjiMatchSubtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "gamecontroller.fill")
                    .foregroundStyle(Color.green.opacity(0.8))
            }
            .padding(14)
            .background(Color.green.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.green.opacity(0.22), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
        .accessibilityLabel("Kanji Match game. \(kanjiMatchSubtitle)")
    }

    private var kanjiMatchSubtitle: String {
        let level = UserDefaults.standard.string(forKey: "kanjiMatchLevel") ?? "N5"
        let best = UserDefaults.standard.double(forKey: KanjiMatch.bestKey(level))
        return best > 0
            ? "\(level) · best \(KanjiMatch.timeText(best))"
            : "Match kanji to meanings, beat the clock"
    }

    /// Always visible, so learners know where reviews live even when nothing is due.
    @ViewBuilder
    private var reviewsTile: some View {
        if reviews.dueCount > 0 {
            NavigationLink { ReviewSessionView() } label: {
                PracticeTile(glyph: "復", title: "Reviews", subtitle: "\(reviews.dueCount) due now", tint: .teal, badge: reviews.dueCount)
            }
            .buttonStyle(.pressable).tapSound(.press)
        } else {
            PracticeTile(glyph: "復", title: "Reviews", subtitle: nextReviewText, tint: .teal, dimmed: true)
                .accessibilityHint("No reviews are due right now")
        }
    }

    private var nextReviewText: String {
        guard let next = reviews.items.values.map(\.due).filter({ $0 > Date() }).min() else {
            return "Study to start"
        }
        if calendar.isDateInToday(next) { return "Next later today" }
        if calendar.isDateInTomorrow(next) { return "Next tomorrow" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: next)).day ?? 0
        return "Next in \(days) days"
    }

    private var readingSubtitle: String {
        guard !readingIDs.isEmpty else { return "Graded passages" }
        let done = readingIDs.filter { learned.isLearned($0) }.count
        return "\(readingLevel) · \(done) of \(readingIDs.count) read"
    }

    // MARK: - Progress

    private var progressCard: some View {
        NavigationLink {
            StatsView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    sectionTitle("Progress")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                }

                let mastery = ConversationUnlocks.progress(level: vocabLevel.rawValue, learned: learned.learnedDates)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("\(vocabLevel.rawValue) mastery")
                            .font(.footnote)
                            .foregroundColor(.primary)
                        Spacer()
                        Text("\(Int((mastery * 100).rounded()))%")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundColor(.primary)
                    }
                    GrowingProgressBar(fraction: mastery)
                }

                HStack(spacing: 10) {
                    statTile(title: "Learned", value: learned.totalLearned)
                    statTile(title: "Saved", value: bookmarks.words.count + grammarBookmarks.points.count + kanjiBookmarks.characters.count)
                    statTile(title: "Best streak", value: learned.longestStreak)
                }
            }
            .padding()
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.15), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }

    private func statTile(title: String, value: Int) -> some View {
        VStack(spacing: 4) {
            CountUpText(value: value, font: .title3.weight(.bold))
                .foregroundColor(.primary)
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .foregroundColor(.primary)
    }

    // MARK: - Today's session

    /// New items still needed to hit each goal this period, capped so a weekly
    /// or monthly goal doesn't turn one session into dozens of questions.
    private var newVocabulary: Int { min(max(goalVocabulary - vocabularyProgress, 0), 10) }
    private var newGrammar: Int { min(max(goalGrammar - grammarProgress, 0), 3) }
    private var newKanji: Int { min(max(goalKanji - kanjiProgress, 0), 5) }
    private var newTotal: Int { newVocabulary + newGrammar + newKanji }

    /// What the session actually adds. A type whose goal is already met still gets a
    /// few new items (5 words, 3 kanji, 2 grammar) so sessions never turn into reviews
    /// only. A goal set to 0 turns that type off.
    private var sessionVocabulary: Int { goalVocabulary <= 0 ? 0 : (newVocabulary > 0 ? newVocabulary : 5) }
    private var sessionKanji: Int { goalKanji <= 0 ? 0 : (newKanji > 0 ? newKanji : 3) }
    private var sessionGrammar: Int { goalGrammar <= 0 ? 0 : (newGrammar > 0 ? newGrammar : 2) }
    private var sessionNewTotal: Int { sessionVocabulary + sessionKanji + sessionGrammar }
    private var sessionReviews: Int {
        min(reviews.dueCount, QuizBuilder.sessionReviewLimit(newCount: sessionNewTotal))
    }

    /// Due reviews plus new items at the selected level, sized to the remaining
    /// goals. New items always outnumber reviews; extra reviews wait in Review.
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

        let session = QuizBuilder.makeDailySession(
            dueIDs: reviews.dueIDs,
            learnedIDs: learnedIDs,
            vocabulary: vocabulary,
            kanji: kanji,
            grammar: grammar,
            allVocabulary: VocabularyLoader.loadAll(),
            allKanji: KanjiLoader.loadAll(),
            allGrammar: GrammarLoader.loadAll(),
            newVocabulary: sessionVocabulary,
            newKanji: sessionKanji,
            newGrammar: sessionGrammar
        )
        // A finished level has nothing new left; keep practising it instead.
        return session.isEmpty ? QuizBuilder.makeVocabularyQuiz(from: vocabulary, learnedIDs: learnedIDs) : session
    }

    private func loadWordOfDay() {
        let items = VocabularyLoader.load(level: vocabLevel.rawValue)
        guard !items.isEmpty else { return }
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: Date()) ?? 0
        wordOfDay = items[dayOfYear % items.count]
    }
}

/// A square-ish tile in the Practice grid: a tinted kanji badge, title and one line of status.
struct PracticeTile: View {
    let glyph: String
    let title: String
    let subtitle: String
    let tint: Color
    var badge: Int? = nil
    var dimmed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text(glyph)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(tint)
                    .frame(width: 46, height: 46)
                    .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                Spacer()
                if let badge {
                    Text("\(badge)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(tint, in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(dimmed ? 0.03 : 0.07), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(tint.opacity(dimmed ? 0.12 : 0.22), lineWidth: 1))
        .opacity(dimmed ? 0.75 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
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
