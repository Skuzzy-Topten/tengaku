import SwiftUI

/// A read-only progress dashboard: streaks, per-level mastery, and review status.
struct StatsView: View {
    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore

    @State private var levels: [LevelMastery] = []
    @State private var chartShown = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let levelOrder = ["N5", "N4", "N3", "N2", "N1"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                overviewGrid
                LevelCard()
                    .riseIn(delay: 0.2)
                masterySection
                LevelReportsSection()
                    .riseIn(delay: 0.4)
                reviewSection
                    .riseIn(delay: 0.45)
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            levels = levelOrder.map { LevelMastery(level: $0, learned: learned) }
        }
    }

    // MARK: - Overview

    private var totalLearned: Int { levels.reduce(0) { $0 + $1.learned } }
    private var totalItems: Int { levels.reduce(0) { $0 + $1.total } }

    private var overviewGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            overviewTile(value: learned.currentStreak, label: "Day streak", accent: learned.currentStreak > 0 ? .orange : .secondary, icon: learned.currentStreak > 0 ? "flame.fill" : nil)
                .riseIn(delay: 0)
            overviewTile(value: learned.longestStreak, label: "Best streak", accent: .secondary)
                .riseIn(delay: 0.05)
            overviewTile(value: learned.totalLearned, label: "Items learned", accent: .primary)
                .riseIn(delay: 0.1)
            overviewTile(value: reviews.dueCount, label: "Reviews due", accent: reviews.dueCount > 0 ? .primary : .secondary)
                .riseIn(delay: 0.15)
        }
    }

    private func overviewTile(value: Int, label: String, accent: Color, icon: String? = nil) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.title3)
                        .symbolEffect(.bounce.up, options: .nonRepeating, value: levels.count)
                }
                CountUpText(value: value, font: .title.weight(.bold), delay: 0.15)
            }
            .foregroundStyle(accent)
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    // MARK: - Mastery by level

    private var masterySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Mastery by level")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)
                Spacer()
                if totalItems > 0 {
                    HStack(spacing: 0) {
                        CountUpText(value: Int((Double(totalLearned) / Double(totalItems)) * 100), font: .caption, delay: 0.2)
                        Text("% overall")
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
            }
            .riseIn(delay: 0.2)

            ForEach(Array(levels.enumerated()), id: \.element.id) { index, level in
                masteryCard(level)
                    .riseIn(delay: 0.25 + 0.06 * Double(index))
            }
        }
    }

    private func masteryCard(_ m: LevelMastery) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text(m.level)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Spacer()
                HStack(spacing: 0) {
                    CountUpText(value: m.learned, font: .caption, delay: 0.3)
                    Text(" / \(m.total)")
                        .font(.caption)
                }
                .foregroundColor(.secondary)
            }

            masteryBar(title: "Vocabulary", learned: m.vocabLearned, total: m.vocabTotal)
            masteryBar(title: "Grammar", learned: m.grammarLearned, total: m.grammarTotal)
            masteryBar(title: "Kanji", learned: m.kanjiLearned, total: m.kanjiTotal)
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func masteryBar(title: String, learned: Int, total: Int) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.footnote)
                    .foregroundColor(.primary)
                Spacer()
                Text("\(learned) / \(total)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            GrowingProgressBar(fraction: Double(min(learned, max(total, 1))) / Double(max(total, 1)))
        }
    }

    // MARK: - Review status

    private var boxCounts: [Int] {
        var counts = Array(repeating: 0, count: 6)
        for item in reviews.items.values {
            counts[min(max(item.stage, 0), counts.count - 1)] += 1
        }
        return counts
    }

    private var reviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Review queue")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            if reviews.items.isEmpty {
                Text("Nothing in review yet. Answer quiz questions to start building your spaced-repetition queue.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack {
                    Text("\(reviews.items.count) in rotation")
                        .font(.footnote)
                        .foregroundColor(.primary)
                    Spacer()
                    Text("\(reviews.dueCount) due now")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 8) {
                    ForEach(Array(boxCounts.enumerated()), id: \.offset) { index, count in
                        VStack(spacing: 4) {
                            CountUpText(value: count, font: .subheadline.weight(.semibold), delay: 0.5)
                                .foregroundColor(.primary)
                            Text(boxLabel(index))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                    }
                }

                Divider()

                forecastView
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    // MARK: - Forecast

    /// Reviews due on each of the next 7 days. Anything overdue counts as today.
    private var forecast: [(day: Date, count: Int)] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var counts = Array(repeating: 0, count: 7)

        for item in reviews.items.values {
            let dueDay = calendar.startOfDay(for: item.due)
            let offset = max(calendar.dateComponents([.day], from: today, to: dueDay).day ?? 0, 0)
            if offset < counts.count { counts[offset] += 1 }
        }

        return counts.enumerated().map { offset, count in
            (day: calendar.date(byAdding: .day, value: offset, to: today) ?? today, count: count)
        }
    }

    private var forecastView: some View {
        let days = forecast
        let peak = max(days.map { $0.count }.max() ?? 0, 1)
        let tomorrow = days.count > 1 ? days[1].count : 0
        let week = days.reduce(0) { $0 + $1.count }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Next 7 days")
                    .font(.footnote)
                    .foregroundColor(.primary)
                Spacer()
                Text("\(tomorrow) tomorrow · \(week) this week")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, entry in
                    VStack(spacing: 4) {
                        Text("\(entry.count)")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(entry.count > 0 ? .primary : .secondary)
                            .opacity(chartShown ? 1 : 0)

                        // Bars grow up from the baseline one after another.
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.primary.opacity(index == 0 ? 1 : 0.35))
                            .frame(height: chartShown ? max(CGFloat(entry.count) / CGFloat(peak) * 60, 3) : 3)

                        Text(dayLabel(entry.day, index: index))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .animation(.spring(duration: 0.6, bounce: 0.3).delay(0.5 + 0.05 * Double(index)), value: chartShown)
                }
            }
            .frame(height: 100, alignment: .bottom)
            .onAppear {
                if reduceMotion {
                    chartShown = true
                } else {
                    // Next run loop so the bars render short first, then grow.
                    DispatchQueue.main.async { chartShown = true }
                }
            }
        }
    }

    private func dayLabel(_ day: Date, index: Int) -> String {
        if index == 0 { return "Today" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: day)
    }

    /// Leitner box → the review interval that box represents.
    private func boxLabel(_ box: Int) -> String {
        ["Learn", "1–2d", "3–6d", "1–2w", "2–6w", "6w+"][min(box, 5)]
    }
}

/// Learned counts for one level, computed against the bundled data.
struct LevelMastery: Identifiable {
    let level: String
    let vocabLearned: Int
    let vocabTotal: Int
    let grammarLearned: Int
    let grammarTotal: Int
    let kanjiLearned: Int
    let kanjiTotal: Int

    var id: String { level }
    var learned: Int { vocabLearned + grammarLearned + kanjiLearned }
    var total: Int { vocabTotal + grammarTotal + kanjiTotal }

    init(level: String, learned store: LearnedStore) {
        self.level = level

        let vocab = VocabularyLoader.load(level: level)
        let grammar = GrammarLoader.load(level: level)
        let kanji = KanjiLoader.load(level: level)

        self.vocabTotal = vocab.count
        self.grammarTotal = grammar.count
        self.kanjiTotal = kanji.count

        self.vocabLearned = vocab.filter { store.isLearned("vocab-\($0.id)") }.count
        self.grammarLearned = grammar.filter { store.isLearned("grammar-\($0.id)") }.count
        self.kanjiLearned = kanji.filter { store.isLearned("kanji-\($0.id)") }.count
    }
}

#Preview {
    NavigationStack {
        StatsView()
            .environmentObject(LearnedStore())
            .environmentObject(ReviewStore())
    }
}
