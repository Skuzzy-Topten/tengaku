import SwiftUI

/// The round "learned" check used on cards and detail screens. Pops with a ring
/// and a few sparks, plus a success haptic, when an item is marked learned.
struct LearnedCheckIcon: View {
    let isLearned: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pops = 0

    var body: some View {
        Image("icon-check")
            .renderingMode(.template)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 16, height: 16)
            .foregroundStyle(isLearned ? Color(.systemBackground) : Color.secondary)
            .frame(width: 32, height: 32)
            .background(isLearned ? Color.primary : Color.clear, in: Circle())
            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
            .contentShape(Circle())
            .keyframeAnimator(initialValue: 1.0, trigger: pops) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(0.8, duration: 0.08)
                    SpringKeyframe(1.25, duration: 0.18, spring: .bouncy)
                    SpringKeyframe(1.0, duration: 0.35, spring: .bouncy)
                }
            }
            .overlay {
                burst.allowsHitTesting(false)
            }
            .onChange(of: isLearned) { old, new in
                if new && !old && !reduceMotion { pops += 1 }
            }
            .sensoryFeedback(.success, trigger: isLearned) { old, new in new && !old }
            .sensoryFeedback(.impact(weight: .light), trigger: isLearned) { old, new in old && !new }
    }

    /// Ring and sparks that spread out from the check. Rests at progress 1 (invisible).
    private var burst: some View {
        Color.clear
            .keyframeAnimator(initialValue: 1.0, trigger: pops) { _, progress in
                let opacity = progress < 1 ? 1 - progress : 0
                ZStack {
                    Circle()
                        .stroke(Color.primary.opacity(0.5 * opacity), lineWidth: 1.5)
                        .frame(width: 32, height: 32)
                        .scaleEffect(1 + 0.8 * progress)

                    ForEach(0..<6, id: \.self) { index in
                        let angle = Double(index) / 6 * 2 * .pi - .pi / 2
                        let distance = 18 + 14 * progress
                        Circle()
                            .fill(Color.primary.opacity(opacity))
                            .frame(width: 3.5, height: 3.5)
                            .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                    }
                }
            } keyframes: { _ in
                KeyframeTrack {
                    MoveKeyframe(0)
                    CubicKeyframe(1, duration: 0.5)
                }
            }
    }
}

/// Watches learning progress app-wide and shows a banner (and confetti for goals)
/// when a goal is reached or the day's streak is extended.
struct CelebrationOverlay: ViewModifier {
    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore
    @AppStorage("goalPeriod") private var goalPeriod: VocabularyCalendarView.GoalPeriod = .daily
    @AppStorage("goalVocabulary") private var goalVocabulary: Int = 10
    @AppStorage("goalGrammar") private var goalGrammar: Int = 3
    @AppStorage("goalKanji") private var goalKanji: Int = 5
    @AppStorage(ConversationUnlocks.testedLevelsKey) private var testedLevelsRaw = ""
    /// Highest XP level already celebrated (0 = not set yet).
    @AppStorage("celebratedXPLevel") private var celebratedLevel = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var current: Celebration?
    @State private var confettiBurst = 0
    @State private var queue: [Queued] = []
    @State private var runner: Task<Void, Never>?
    /// Level Completion Report waiting to pop up after the banners.
    @State private var reportToShow: LevelReport?

    private let calendar = Calendar.current

    struct Celebration: Identifiable, Equatable {
        let id = UUID()
        let icon: String
        let tint: Color
        let title: String
        let subtitle: String
    }

    private struct Queued {
        let celebration: Celebration
        let sound: SoundEffect
        let confetti: Bool
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    ConfettiView(burst: confettiBurst)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .top) {
                if let current {
                    banner(current)
                        .id(current.id)
                        .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                        .onTapGesture { dismiss() }
                }
            }
            .animation(.bouncy(duration: 0.45), value: current)
            .sensoryFeedback(.success, trigger: confettiBurst)
            .onChange(of: learned.learnedDates) { old, new in
                // Only react to a single item being marked, not restores or resets.
                if new.count == old.count + 1,
                   let added = new.first(where: { old[$0.key] == nil }) {
                    celebrate(added: added.key, old: old, new: new)
                    // That was the last new item at this level: move up.
                    if let move = Placement.advanceIfFinished(learned: new) {
                        show(Celebration(
                            icon: "arrow.up.circle.fill",
                            tint: .green,
                            title: "\(move.from) complete! On to \(move.to)",
                            subtitle: "Today's session now teaches \(move.to)"
                        ), sound: .celebrate, confetti: true)
                    }
                    // Finished every word, grammar point and kanji in a level: save its
                    // report and open it once the "complete" banner has had its moment.
                    if let level = ConversationUnlocks.level(containing: added.key),
                       let report = LevelReports.recordIfComplete(level, learned: new) {
                        Task {
                            try? await Task.sleep(for: .seconds(3))
                            reportToShow = report
                        }
                    }
                }
                checkAchievements(announce: new.count == old.count + 1)
            }
            .sheet(item: $reportToShow) { report in
                NavigationStack {
                    LevelReportView(report: report, isPopup: true)
                }
                .presentationDragIndicator(.visible)
            }
            .onChange(of: reviews.items.values.reduce(0) { $0 + $1.reps }) { old, new in
                // Reviews give XP and count toward review badges.
                checkAchievements(announce: new == old + 1)
            }
            .task {
                // First launch after updating: record what's already earned, quietly.
                checkAchievements(announce: false)
                LevelReports.backfill(learned: learned.learnedDates)
            }
            .onChange(of: testedLevelsRaw) { old, new in
                // A level's unlock test was just passed.
                let passed = ConversationUnlocks.testedLevels(new).subtracting(ConversationUnlocks.testedLevels(old))
                guard let level = passed.first else { return }
                show(Celebration(
                    icon: "lock.open.fill",
                    tint: .orange,
                    title: "All \(level) conversations unlocked",
                    subtitle: "Test passed. Time to talk!"
                ), sound: .unlock, confetti: true)
            }
    }

    /// Level-ups and new badges, queued after any goal or streak message.
    /// `announce` is false for launches, restores and resets: those update quietly.
    private func checkAchievements(announce: Bool) {
        let stats = Achievements.stats(learned: learned, reviews: reviews)
        let level = Achievements.level(for: stats.xp)
        let newBadges = Achievements.recordNewBadges(stats)

        if announce && celebratedLevel > 0 && level > celebratedLevel {
            show(Celebration(
                icon: "star.circle.fill",
                tint: .yellow,
                title: "Level \(level)!",
                subtitle: Achievements.title(for: level)
            ), sound: .celebrate, confetti: true)
        }
        // Never go down (un-marking items), so a level is only celebrated once.
        if level > celebratedLevel { celebratedLevel = level }

        guard announce else { return }
        for badge in newBadges.prefix(3) {
            show(Celebration(
                icon: badge.symbol,
                tint: badge.tint,
                title: "Badge earned: \(badge.title)",
                subtitle: badge.detail
            ), sound: .unlock, confetti: true)
        }
    }

    private func celebrate(added id: String, old: [String: Date], new: [String: Date]) {
        // Learning this item opened a new conversation; that beats every other message.
        if let level = ConversationUnlocks.level(containing: id) {
            let tested = ConversationUnlocks.testedLevels(testedLevelsRaw).contains(level)
            let before = ConversationUnlocks.unlockedCount(level: level, learned: old, tested: tested)
            let after = ConversationUnlocks.unlockedCount(level: level, learned: new, tested: tested)
            if after > before {
                let opened = after - before
                show(Celebration(
                    icon: "bubble.left.and.bubble.right.fill",
                    tint: .orange,
                    title: opened == 1 ? "New conversation unlocked" : "\(opened) conversations unlocked",
                    subtitle: "Find it in the \(level) Conversation tab"
                ), sound: .unlock, confetti: true)
                return
            }
        }
        let interval = calendar.dateInterval(of: goalPeriod.component, for: Date())
            ?? DateInterval(start: calendar.startOfDay(for: Date()), duration: 86_400)
        let goals: [(prefix: String, name: String, target: Int)] = [
            ("vocab-", "Vocabulary", goalVocabulary),
            ("grammar-", "Grammar", goalGrammar),
            ("kanji-", "Kanji", goalKanji),
        ]
        let period = goalPeriod.rawValue.lowercased()
        let periodUnit: String
        switch goalPeriod {
        case .daily: periodUnit = "day"
        case .weekly: periodUnit = "week"
        case .monthly: periodUnit = "month"
        }

        if let goal = goals.first(where: { id.hasPrefix($0.prefix) }), goal.target > 0,
           count(old, in: interval, prefix: goal.prefix) < goal.target,
           count(new, in: interval, prefix: goal.prefix) >= goal.target {
            let allMet = goals.allSatisfy { count(new, in: interval, prefix: $0.prefix) >= $0.target }
            show(Celebration(
                icon: allMet ? "trophy.fill" : "checkmark.seal.fill",
                tint: allMet ? .orange : .primary,
                title: allMet ? "All \(period) goals reached" : "\(goal.name) goal reached",
                subtitle: allMet ? "Amazing work. お疲れ様!" : "\(goal.target) of \(goal.target) this \(periodUnit)"
            ), sound: .celebrate, confetti: true)
            return
        }

        // First item learned today extends (or starts) the streak.
        let learnedTodayBefore = old.values.contains { calendar.isDateInToday($0) }
        if !learnedTodayBefore {
            let streak = learned.currentStreak
            show(Celebration(
                icon: "flame.fill",
                tint: .orange,
                title: streak > 1 ? "\(streak)-day streak" : "Streak started",
                subtitle: streak > 1 ? "Keep it going tomorrow" : "Come back tomorrow to grow it"
            ), sound: .streak)
        }
    }

    private func count(_ dates: [String: Date], in interval: DateInterval, prefix: String) -> Int {
        dates.filter { $0.key.hasPrefix(prefix) && interval.contains($0.value) }.count
    }

    /// Adds a banner to the queue; banners show one after another.
    private func show(_ celebration: Celebration, sound: SoundEffect, confetti: Bool = false) {
        queue.append(Queued(celebration: celebration, sound: sound, confetti: confetti))
        startRunner()
    }

    private func startRunner() {
        guard runner == nil else { return }
        runner = Task { @MainActor in
            // Let the check-mark pop (and its sound) land first.
            try? await Task.sleep(for: .seconds(0.25))
            while !queue.isEmpty, !Task.isCancelled {
                let next = queue.removeFirst()
                current = next.celebration
                SoundEffects.play(next.sound)
                if next.confetti && !reduceMotion { confettiBurst += 1 }
                try? await Task.sleep(for: .seconds(2.8))
                guard !Task.isCancelled else { break }
                current = nil
                try? await Task.sleep(for: .seconds(0.35))
            }
            runner = nil
        }
    }

    /// Tapping a banner skips to the next one.
    private func dismiss() {
        runner?.cancel()
        runner = nil
        current = nil
        if !queue.isEmpty { startRunner() }
    }

    private func banner(_ celebration: Celebration) -> some View {
        HStack(spacing: 12) {
            Image(systemName: celebration.icon)
                .font(.title2)
                .foregroundStyle(celebration.tint)
                .symbolEffect(.bounce, options: .repeat(.periodic(2, delay: 0.2)), isActive: true)

            VStack(alignment: .leading, spacing: 2) {
                Text(celebration.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)

                Text(celebration.subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: Capsule())
        .padding(.top, 8)
    }
}

/// Falling confetti, drawn in one canvas. Each change of `burst` drops a new shower.
struct ConfettiView: View {
    let burst: Int

    @State private var start: Date?
    @State private var pieces: [Piece] = []

    private let lifetime: Double = 3.2

    struct Piece {
        let x: Double
        let delay: Double
        let duration: Double
        let size: CGSize
        let spin: Double
        let sway: Double
        let swaySpeed: Double
        let colorIndex: Int
        let isCircle: Bool
    }

    private let colors: [Color] = [.primary, .orange, .secondary, .primary.opacity(0.6)]

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { timeline in
            Canvas { context, size in
                guard let start else { return }
                let elapsed = timeline.date.timeIntervalSince(start)

                for piece in pieces {
                    let t = elapsed - piece.delay
                    guard t > 0, t < piece.duration else { continue }
                    let progress = t / piece.duration
                    // Ease-in fall, like gravity, with a gentle side-to-side sway.
                    let y = -20 + (size.height + 40) * (0.35 * progress + 0.65 * progress * progress)
                    let x = piece.x * size.width + sin(t * piece.swaySpeed) * piece.sway
                    let fade = progress > 0.85 ? (1 - progress) / 0.15 : 1

                    var pieceContext = context
                    pieceContext.opacity = fade
                    pieceContext.translateBy(x: x, y: y)
                    pieceContext.rotate(by: .radians(t * piece.spin))
                    // Flip on one axis so pieces look like they tumble.
                    pieceContext.scaleBy(x: 1, y: cos(t * piece.spin * 0.7))

                    let rect = CGRect(
                        x: -piece.size.width / 2, y: -piece.size.height / 2,
                        width: piece.size.width, height: piece.size.height
                    )
                    let path = piece.isCircle ? Path(ellipseIn: rect) : Path(rect)
                    pieceContext.fill(path, with: .color(colors[piece.colorIndex]))
                }
            }
        }
        .onChange(of: burst) {
            pieces = (0..<70).map { _ in
                let isCircle = Bool.random(probability: 0.3)
                let width = Double.random(in: 5...9)
                return Piece(
                    x: .random(in: 0...1),
                    delay: .random(in: 0...0.5),
                    duration: .random(in: 2.0...2.7),
                    size: CGSize(width: width, height: isCircle ? width : width * .random(in: 1.4...2.2)),
                    spin: .random(in: -9...9),
                    sway: .random(in: 8...26),
                    swaySpeed: .random(in: 2...5),
                    colorIndex: .random(in: 0..<colors.count),
                    isCircle: isCircle
                )
            }
            let thisStart = Date()
            start = thisStart
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(lifetime))
                if start == thisStart { start = nil }
            }
        }
    }
}

private extension Bool {
    static func random(probability: Double) -> Bool {
        Double.random(in: 0..<1) < probability
    }
}

extension View {
    func celebrations() -> some View { modifier(CelebrationOverlay()) }
}

#Preview {
    VStack(spacing: 24) {
        LearnedCheckIcon(isLearned: true)
        LearnedCheckIcon(isLearned: false)
    }
}
