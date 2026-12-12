import SwiftUI

/// Level, XP and every badge, grouped. Opened from the Home level card and the Progress page.
struct AchievementsView: View {
    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore

    @State private var stats = Achievements.Stats()
    @State private var earned: [String: Date] = [:]
    @State private var selected: Achievements.Badge?

    private var level: Int { Achievements.level(for: stats.xp) }
    private var earnedCount: Int { Achievements.badges.filter { earned[$0.id] != nil || $0.isEarned(stats) }.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                levelCard
                    .riseIn(delay: 0)
                xpGuide
                    .riseIn(delay: 0.08)

                HStack {
                    Text("Badges")
                        .font(.headline)
                    Spacer()
                    Text("\(earnedCount) of \(Achievements.badges.count)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .contentTransition(.numericText(value: Double(earnedCount)))
                }
                .riseIn(delay: 0.12)

                ForEach(Array(Achievements.Category.allCases.enumerated()), id: \.element) { index, category in
                    badgeSection(category)
                        .riseIn(delay: 0.16 + Double(index) * 0.04)
                }
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Achievements")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            stats = Achievements.stats(learned: learned, reviews: reviews)
            Achievements.recordNewBadges(stats)
            earned = Achievements.earnedDates()
        }
        .sheet(item: $selected) { badge in
            badgeSheet(badge)
                .presentationDetents([.height(300)])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Level

    private var levelCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Level \(level)")
                        .font(.largeTitle.weight(.bold))
                        .contentTransition(.numericText(value: Double(level)))
                    Text(Achievements.title(for: level))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    CountUpText(value: stats.xp, font: .title2.weight(.semibold).monospacedDigit())
                    Text("XP")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            GrowingProgressBar(fraction: Achievements.progressToNext(xp: stats.xp))

            Text("\(Achievements.xpRequired(for: level + 1) - stats.xp) XP to level \(level + 1)")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    private var xpGuide: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How to earn XP")
                .font(.subheadline.weight(.medium))
            let rows: [(String, String)] = [
                ("Word", "+10"), ("Kanji", "+15"), ("Grammar point", "+20"),
                ("Conversation", "+25"), ("Reading passage", "+40"), ("Sentence", "+10"),
                ("Kana", "+5"), ("Review", "+\(Achievements.xpPerReview)"), ("Study day", "+\(Achievements.xpPerStudyDay)"),
            ]
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                ForEach(rows, id: \.0) { row in
                    HStack {
                        Text(row.0)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(row.1)
                            .fontWeight(.medium)
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .padding(.trailing, 8)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    // MARK: - Badges

    private func badgeSection(_ category: Achievements.Category) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(category.rawValue)
                .font(.footnote.weight(.medium))
                .foregroundColor(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Achievements.badges.filter { $0.group == category }) { badge in
                    Button {
                        selected = badge
                    } label: {
                        badgeTile(badge)
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)
                }
            }
        }
    }

    private func isEarned(_ badge: Achievements.Badge) -> Bool {
        earned[badge.id] != nil || badge.isEarned(stats)
    }

    private func badgeTile(_ badge: Achievements.Badge) -> some View {
        let done = isEarned(badge)
        return VStack(spacing: 8) {
            BadgeMedal(badge: badge, earned: done, size: 52)
            Text(badge.title)
                .font(.caption.weight(.medium))
                .foregroundColor(done ? .primary : .secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
            if !done {
                GrowingProgressBar(fraction: badge.progress(stats))
                    .padding(.horizontal, 6)
            } else {
                Color.clear.frame(height: 4)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(done ? 0.25 : 0.12), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 6))
    }

    private func badgeSheet(_ badge: Achievements.Badge) -> some View {
        let done = isEarned(badge)
        let value = badge.value(stats)
        return VStack(spacing: 14) {
            BadgeMedal(badge: badge, earned: done, size: 84)
                .padding(.top, 28)
            Text(badge.title)
                .font(.title3.weight(.semibold))
            Text(badge.detail)
                .font(.subheadline)
                .foregroundColor(.secondary)
            if done {
                if let date = earned[badge.id] {
                    Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            } else {
                VStack(spacing: 6) {
                    GrowingProgressBar(fraction: badge.progress(stats))
                    Text(badge.target < 1.5
                         ? "\(Int((value * 100).rounded()))% of the way"
                         : "\(Int(value)) of \(Int(badge.target))")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 60)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

/// A round medal for a badge: colored and bouncing when earned, grey with a lock otherwise.
struct BadgeMedal: View {
    let badge: Achievements.Badge
    let earned: Bool
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            Circle()
                .fill(earned ? badge.tint.opacity(0.18) : Color.primary.opacity(0.06))
            Circle()
                .stroke(earned ? badge.tint.opacity(0.7) : Color.primary.opacity(0.15), lineWidth: 2)
            Image(systemName: badge.symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(earned ? badge.tint : Color.secondary.opacity(0.5))
                .symbolEffect(.bounce, value: earned)
            if !earned {
                Image(systemName: "lock.fill")
                    .font(.system(size: size * 0.2, weight: .bold))
                    .foregroundStyle(Color.secondary)
                    .padding(4)
                    .background(Color(.systemBackground), in: Circle())
                    .offset(x: size * 0.34, y: size * 0.34)
            }
        }
        .frame(width: size, height: size)
    }
}

/// The Home card: level, XP bar and badge count. Opens the Achievements page.
struct LevelCard: View {
    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore

    var body: some View {
        let stats = Achievements.stats(learned: learned, reviews: reviews)
        let level = Achievements.level(for: stats.xp)
        let badgeCount = Achievements.badges.filter { $0.isEarned(stats) }.count

        NavigationLink {
            AchievementsView()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.primary)
                    Text("\(level)")
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(.systemBackground))
                        .contentTransition(.numericText(value: Double(level)))
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Level \(level)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Spacer()
                        Text("\(stats.xp) XP")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                    GrowingProgressBar(fraction: Achievements.progressToNext(xp: stats.xp))
                    HStack(spacing: 4) {
                        Image(systemName: "rosette")
                        Text("\(badgeCount) of \(Achievements.badges.count) badges")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }
}

#Preview {
    NavigationStack {
        AchievementsView()
            .environmentObject(LearnedStore())
            .environmentObject(ReviewStore())
    }
}
