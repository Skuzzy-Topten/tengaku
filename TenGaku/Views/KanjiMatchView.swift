import SwiftUI

// MARK: - Game logic

/// One kanji ↔ meaning pair on the board.
nonisolated struct MatchPair: Identifiable, Hashable, Sendable {
    let id: String          // the kanji itself
    let kanji: String
    let meaning: String
}

nonisolated enum KanjiMatch {
    static let pairsPerRound = 5
    static let rounds = 3
    static let levels = ["N5", "N4", "N3", "N2", "N1"]

    static func bestKey(_ level: String) -> String { "kanjiMatchBest-\(level)" }

    /// Short meaning shown on the right-hand card, e.g. "sun, day".
    static func meaningText(_ item: KanjiItem) -> String {
        item.meaning.prefix(2).joined(separator: ", ")
    }

    /// Builds the rounds. Each round has 5 kanji whose meanings all look different,
    /// so a pair can never be ambiguous. Returns fewer rounds when the pool is small.
    static func makeRounds(from pool: [KanjiItem]) -> [[MatchPair]] {
        var result: [[MatchPair]] = []
        var remaining = pool.shuffled()
        while result.count < roundCount(for: pool.count), !remaining.isEmpty {
            var round: [MatchPair] = []
            var usedMeanings: Set<String> = []
            var leftover: [KanjiItem] = []
            for item in remaining {
                let text = meaningText(item)
                let key = (item.meaning.first ?? text).lowercased()
                if round.count < pairsPerRound, !text.isEmpty, !usedMeanings.contains(key) {
                    round.append(MatchPair(id: item.kanji, kanji: item.kanji, meaning: text))
                    usedMeanings.insert(key)
                } else {
                    leftover.append(item)
                }
            }
            guard round.count == pairsPerRound else { break }
            result.append(round)
            remaining = leftover
        }
        return result
    }

    private static func roundCount(for poolSize: Int) -> Int {
        min(rounds, poolSize / pairsPerRound)
    }

    /// 3 stars for no mistakes, 2 for up to 3, otherwise 1.
    static func stars(mistakes: Int) -> Int {
        switch mistakes {
        case 0: return 3
        case 1...3: return 2
        default: return 1
        }
    }

    static func timeText(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - Setup

/// Pick a level and which kanji to use, then play.
struct KanjiMatchView: View {
    @EnvironmentObject private var learned: LearnedStore
    @AppStorage("kanjiMatchLevel") private var level = "N5"
    @AppStorage("kanjiMatchLearnedOnly") private var learnedOnly = false

    @State private var levelKanji: [KanjiItem] = []
    @State private var gameID = UUID()
    @State private var playing = false

    private var learnedKanji: [KanjiItem] {
        levelKanji.filter { learned.isLearned("kanji-\($0.id)") }
    }

    private var canUseLearned: Bool {
        learnedKanji.count >= KanjiMatch.pairsPerRound
    }

    private var pool: [KanjiItem] {
        learnedOnly && canUseLearned ? learnedKanji : levelKanji
    }

    /// Refreshed when the level changes and when you come back from a game.
    @State private var best: Double = 0

    private func loadBest() {
        best = UserDefaults.standard.double(forKey: KanjiMatch.bestKey(level))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                    .riseIn(delay: 0)
                demo
                    .riseIn(delay: 0.05)
                options
                    .riseIn(delay: 0.1)
                startButton
                    .riseIn(delay: 0.15)
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Kanji Match")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: level) {
            levelKanji = KanjiLoader.load(level: level)
            loadBest()
        }
        .onChange(of: playing) { _, isPlaying in
            if !isPlaying { loadBest() }
        }
        .navigationDestination(isPresented: $playing) {
            KanjiMatchGameView(level: level, pool: pool) {
                gameID = UUID()
            }
            .id(gameID)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Match each kanji with its meaning")
                .font(.title3.weight(.bold))
                .foregroundColor(.primary)
            Text("Tap a kanji, then its meaning. Clear \(KanjiMatch.rounds) boards of \(KanjiMatch.pairsPerRound) pairs as fast as you can. Kanji you mix up go into your reviews.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    /// A tiny static board so learners see the idea before starting.
    private var demo: some View {
        HStack(spacing: 10) {
            VStack(spacing: 8) {
                demoCard("日", big: true, state: .matched)
                demoCard("山", big: true, state: .selected)
                demoCard("水", big: true, state: .idle)
            }
            Image(systemName: "arrow.left.arrow.right")
                .foregroundColor(.secondary)
            VStack(spacing: 8) {
                demoCard("water", big: false, state: .idle)
                demoCard("sun, day", big: false, state: .matched)
                demoCard("mountain", big: false, state: .idle)
            }
        }
        .padding(14)
        .background(Color.green.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.green.opacity(0.2), lineWidth: 1))
        .accessibilityHidden(true)
    }

    private func demoCard(_ text: String, big: Bool, state: MatchCard.Look) -> some View {
        MatchCard(text: text, isKanji: big, state: state, shakes: 0)
            .frame(height: 44)
    }

    private var options: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Level")
                Spacer()
                Picker("Level", selection: $level) {
                    ForEach(KanjiMatch.levels, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .selectSound(on: level)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider().padding(.leading, 14)

            Toggle(isOn: $learnedOnly) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Only kanji I've learned")
                    Text(canUseLearned
                         ? "\(learnedKanji.count) learned in \(level)"
                         : "Learn \(KanjiMatch.pairsPerRound) kanji in \(level) to use this")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .disabled(!canUseLearned)
            .toggleSound(learnedOnly)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if best > 0 {
                Divider().padding(.leading, 14)
                HStack {
                    Label("Best time", systemImage: "stopwatch")
                    Spacer()
                    Text(KanjiMatch.timeText(best))
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
        .foregroundColor(.primary)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.15), lineWidth: 1))
    }

    private var startButton: some View {
        let ready = pool.count >= KanjiMatch.pairsPerRound
        return Button {
            gameID = UUID()
            playing = true
        } label: {
            Text(ready ? "Start" : "No kanji for \(level) yet")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.primary.opacity(ready ? 1 : 0.3), in: Capsule())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
        .disabled(!ready)
    }
}

// MARK: - Board

struct KanjiMatchGameView: View {
    let level: String
    let pool: [KanjiItem]
    /// Called by "Play again" so the setup screen can start a fresh game.
    var onRestart: () -> Void = {}

    @EnvironmentObject private var reviews: ReviewStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Side { case kanji, meaning }

    @State private var rounds: [[MatchPair]] = []
    @State private var roundIndex = 0
    @State private var leftOrder: [MatchPair] = []
    @State private var rightOrder: [MatchPair] = []
    @State private var matched: Set<String> = []
    @State private var selected: (side: Side, id: String)?
    @State private var wrongIDs: [String] = []   // the two cards that just shook
    @State private var shakes: CGFloat = 0
    @State private var mistakes = 0
    @State private var missed: [String] = []     // kanji mixed up, in order
    @State private var startDate = Date()
    @State private var finishedTime: Double?
    @State private var newBest = false
    @State private var confettiBurst = 0
    @State private var matchTick = 0

    private var finished: Bool { finishedTime != nil }

    var body: some View {
        Group {
            if let time = finishedTime {
                results(time: time)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else {
                board
            }
        }
        .navigationTitle("Kanji Match")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if !reduceMotion {
                ConfettiView(burst: confettiBurst)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(.success, trigger: matchTick)
        .sensoryFeedback(.error, trigger: mistakes)
        .onAppear(perform: start)
    }

    // MARK: Board

    private var board: some View {
        VStack(spacing: 16) {
            statusBar

            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 10) {
                    ForEach(leftOrder) { pair in
                        card(pair, side: .kanji)
                    }
                }
                VStack(spacing: 10) {
                    ForEach(rightOrder) { pair in
                        card(pair, side: .meaning)
                    }
                }
            }
            .id(roundIndex)
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))

            Spacer(minLength: 0)
        }
        .padding()
    }

    private var statusBar: some View {
        HStack {
            Label("Board \(roundIndex + 1) of \(rounds.count)", systemImage: "square.grid.2x2")
                .contentTransition(.numericText(value: Double(roundIndex)))
            Spacer()
            Label("\(mistakes)", systemImage: "xmark.circle")
                .foregroundColor(mistakes > 0 ? .red : .secondary)
                .contentTransition(.numericText(value: Double(mistakes)))
            TimelineView(.periodic(from: startDate, by: 1)) { context in
                Label(KanjiMatch.timeText(context.date.timeIntervalSince(startDate)), systemImage: "stopwatch")
                    .monospacedDigit()
            }
            .padding(.leading, 10)
        }
        .font(.footnote.weight(.medium))
        .foregroundColor(.secondary)
        .animation(.snappy, value: mistakes)
    }

    private func card(_ pair: MatchPair, side: Side) -> some View {
        let isMatched = matched.contains(pair.id)
        let isSelected = selected?.side == side && selected?.id == pair.id
        let isWrong = wrongIDs.contains(cardKey(pair.id, side))
        let state: MatchCard.Look = isMatched ? .matched : isWrong ? .wrong : isSelected ? .selected : .idle

        return Button {
            tap(pair, side: side)
        } label: {
            MatchCard(
                text: side == .kanji ? pair.kanji : pair.meaning,
                isKanji: side == .kanji,
                state: state,
                shakes: isWrong ? shakes : 0
            )
            .frame(height: 64)
        }
        .buttonStyle(.pressable)
        .disabled(isMatched)
        .popOnChange(isMatched, haptics: false, strength: 0.15)
        .accessibilityLabel(side == .kanji ? "Kanji \(pair.kanji)" : "Meaning \(pair.meaning)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func cardKey(_ id: String, _ side: Side) -> String {
        "\(side == .kanji ? "k" : "m")-\(id)"
    }

    // MARK: Actions

    private func start() {
        guard rounds.isEmpty else { return }
        rounds = KanjiMatch.makeRounds(from: pool)
        loadRound(0)
        startDate = Date()
    }

    private func loadRound(_ index: Int) {
        guard rounds.indices.contains(index) else { return }
        roundIndex = index
        leftOrder = rounds[index].shuffled()
        rightOrder = rounds[index].shuffled()
        matched = []
        selected = nil
        wrongIDs = []
    }

    private func tap(_ pair: MatchPair, side: Side) {
        guard !finished, !matched.contains(pair.id) else { return }

        // First pick, a change of mind on the same side, or tapping it again to undo.
        guard let first = selected, first.side != side else {
            withAnimation(.snappy(duration: 0.2)) {
                selected = (selected?.side == side && selected?.id == pair.id) ? nil : (side, pair.id)
            }
            SoundEffects.play(.select)
            return
        }

        if first.id == pair.id {
            // Match
            SoundEffects.play(.correct)
            matchTick += 1
            withAnimation(.bouncy(duration: 0.35)) {
                matched.insert(pair.id)
                selected = nil
            }
            if matched.count == rounds[roundIndex].count {
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    nextRound()
                }
            }
        } else {
            // Mix-up: both cards shake; the kanji that was picked is the one to review.
            let kanjiID = first.side == .kanji ? first.id : pair.id
            mistakes += 1
            if !missed.contains(kanjiID) { missed.append(kanjiID) }
            reviews.review("kanji-\(kanjiID)", correct: false)
            SoundEffects.play(.wrong)

            wrongIDs = [cardKey(first.id, first.side), cardKey(pair.id, side)]
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
            withAnimation(.snappy(duration: 0.2)) { selected = nil }
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.easeOut(duration: 0.2)) { wrongIDs = [] }
            }
        }
    }

    private func nextRound() {
        if roundIndex + 1 < rounds.count {
            SoundEffects.play(.swish)
            withAnimation(.snappy(duration: 0.4)) { loadRound(roundIndex + 1) }
        } else {
            finish()
        }
    }

    private func finish() {
        let time = Date().timeIntervalSince(startDate)
        let key = KanjiMatch.bestKey(level)
        let previous = UserDefaults.standard.integer(forKey: key)   // whole seconds
        let seconds = max(Int(time.rounded()), 1)
        // Only full games count towards the best time.
        if rounds.count == KanjiMatch.rounds, previous == 0 || seconds < previous {
            UserDefaults.standard.set(seconds, forKey: key)
            newBest = previous > 0
        }
        SoundEffects.play(.celebrate)
        if !reduceMotion, mistakes == 0 || newBest { confettiBurst += 1 }
        withAnimation(.bouncy(duration: 0.5)) { finishedTime = time }
    }

    // MARK: Results

    private func results(time: Double) -> some View {
        let stars = KanjiMatch.stars(mistakes: mistakes)
        let missedItems = missed.compactMap { id in pool.first { $0.kanji == id } }
        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < stars ? "star.fill" : "star")
                                .font(.title)
                                .foregroundStyle(i < stars ? Color.yellow : Color.secondary.opacity(0.4))
                                .symbolEffect(.bounce, options: .nonRepeating, value: finishedTime)
                        }
                    }
                    Text(mistakes == 0 ? "Perfect match!" : stars == 2 ? "Nice work!" : "Board cleared!")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.primary)
                    if newBest {
                        Label("New best time", systemImage: "trophy.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                }
                .riseIn(delay: 0)

                HStack(spacing: 10) {
                    resultTile("Time", KanjiMatch.timeText(time))
                    resultTile("Mistakes", "\(mistakes)")
                    resultTile("Pairs", "\(rounds.count * KanjiMatch.pairsPerRound)")
                }
                .riseIn(delay: 0.05)

                if !missedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mixed up · added to your reviews")
                            .font(.headline)
                            .foregroundColor(.primary)
                        ForEach(missedItems) { item in
                            NavigationLink {
                                KanjiDetailView(item: item, level: level)
                            } label: {
                                HStack(spacing: 14) {
                                    Text(item.kanji)
                                        .font(.title2.weight(.bold))
                                        .frame(width: 44, height: 44)
                                        .background(Color.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(KanjiMatch.meaningText(item))
                                            .font(.subheadline.weight(.medium))
                                        Text((item.onyomi + item.kunyomi).prefix(3).joined(separator: " · "))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(.secondary)
                                }
                                .foregroundColor(.primary)
                                .padding(10)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.12), lineWidth: 1))
                            }
                            .buttonStyle(.pressable)
                            .tapSound(.press)
                        }
                    }
                    .riseIn(delay: 0.1)
                }

                VStack(spacing: 10) {
                    Button {
                        onRestart()
                    } label: {
                        Text("Play again")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.primary, in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)

                    Button("Done") { dismiss() }
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                        .tapSound(.press)
                }
                .riseIn(delay: 0.15)
            }
            .padding()
            .padding(.bottom, 90)
        }
    }

    private func resultTile(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundColor(.primary)
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Card

struct MatchCard: View {
    enum Look { case idle, selected, matched, wrong }

    let text: String
    let isKanji: Bool
    let state: Look
    let shakes: CGFloat

    private var tint: Color {
        switch state {
        case .idle: return .primary
        case .selected: return .green
        case .matched: return .green
        case .wrong: return .red
        }
    }

    var body: some View {
        ZStack {
            Text(text)
                .font(isKanji ? .system(size: 30, weight: .bold) : .subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .foregroundColor(state == .matched ? .secondary : .primary)
                .padding(.horizontal, 8)

            if state == .matched {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(6)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            tint.opacity(state == .idle ? 0.04 : state == .matched ? 0.08 : 0.14),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(tint.opacity(state == .idle ? 0.15 : 0.6), lineWidth: state == .selected ? 2 : 1)
        )
        .opacity(state == .matched ? 0.6 : 1)
        .scaleEffect(state == .selected ? 1.03 : 1)
        .modifier(ShakeEffect(shakes: shakes))
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

#Preview {
    NavigationStack {
        KanjiMatchView()
    }
    .environmentObject(LearnedStore())
    .environmentObject(ReviewStore())
    .environmentObject(KanjiBookmarkStore())
}
