import WidgetKit
import SwiftUI

// MARK: - Timeline

nonisolated struct TodayEntry: TimelineEntry {
    let date: Date
    let status: WidgetSnapshot.Status
}

nonisolated struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, status: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        // The widget gallery shows sample numbers until the app has saved real ones.
        let status = WidgetSnapshot.load()?.status(at: .now) ?? .preview
        completion(TodayEntry(date: .now, status: status))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        guard let snapshot = WidgetSnapshot.load() else {
            completion(Timeline(entries: [TodayEntry(date: now, status: .empty)], policy: .after(now.addingTimeInterval(3600))))
            return
        }

        // Redraw when something visible changes even if the app isn't opened:
        // every hour, at midnight (streak and daily goal reset), and when reviews come due.
        var dates: Set<Date> = [now]
        for hour in 1...12 {
            if let date = calendar.date(byAdding: .hour, value: hour, to: now) { dates.insert(date) }
        }
        if let midnight = calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime) {
            dates.insert(midnight)
        }
        let dayAhead = now.addingTimeInterval(24 * 3600)
        for due in snapshot.reviewDue where due > now && due < dayAhead {
            dates.insert(due)
            if dates.count > 40 { break }
        }

        let entries = dates.sorted().map { TodayEntry(date: $0, status: snapshot.status(at: $0)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Widget

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.todayKind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Your streak, today's goal and reviews due.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium:
            MediumTodayView(status: entry.status)
                .containerBackground(for: .widget) { TodayBackground() }
        case .accessoryCircular:
            CircularTodayView(status: entry.status)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryRectangular:
            RectangularTodayView(status: entry.status)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryInline:
            InlineTodayView(status: entry.status)
                .containerBackground(for: .widget) { Color.clear }
        default:
            SmallTodayView(status: entry.status)
                .containerBackground(for: .widget) { TodayBackground() }
        }
    }
}

// MARK: - Shared pieces

/// Same soft orange tint as the Today card on Home.
private struct TodayBackground: View {
    var body: some View {
        ZStack {
            Color(.systemBackground)
            LinearGradient(
                colors: [Color.orange.opacity(0.18), Color.red.opacity(0.07), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

private struct StreakFlame: View {
    let status: WidgetSnapshot.Status
    var font: Font = .title3

    var body: some View {
        Image(systemName: "flame.fill")
            .font(font)
            .foregroundStyle(status.streak > 0 ? Color.orange : Color.secondary)
            .widgetAccentable()
    }
}

private struct GoalBar: View {
    let fraction: Double
    var tint: Color = .orange

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(tint)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
                    .widgetAccentable()
            }
        }
        .frame(height: 5)
    }
}

private extension WidgetSnapshot.Status {
    var statusLine: String {
        if !hasData { return "Open TenGaku to start" }
        if doneToday { return goalMet ? "Goal met 🎉" : "Done today" }
        return streak > 0 ? "Keep your streak" : "Study today"
    }

    var dueText: String {
        if dueCount > 0 { return "\(dueCount) due" }
        return "All caught up"
    }

    var periodGoalTitle: String {
        switch period {
        case "Weekly": return "This week"
        case "Monthly": return "This month"
        default: return "Today"
        }
    }
}

// MARK: - Home Screen
//
// Widgets are small: about 126 × 126 pt of usable space for small and
// 300 × 126 pt for medium. Every line here is single-line and allowed to
// shrink slightly, and the system margins are kept (no extra padding).

private struct SmallTodayView: View {
    let status: WidgetSnapshot.Status

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Streak
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                StreakFlame(status: status, font: .headline)
                Text("\(status.streak)")
                    .font(.title2.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText(value: Double(status.streak)))
                Text(status.streak == 1 ? "day" : "days")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            Spacer(minLength: 4)

            // Goal
            HStack(alignment: .firstTextBaseline) {
                Text(status.periodGoalTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text("\(Int((status.goalFraction * 100).rounded()))%")
                    .font(.subheadline.weight(.bold).monospacedDigit())
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)

            GoalBar(fraction: status.goalFraction, tint: status.goalMet ? .green : .orange)
                .padding(.top, 4)

            // Reviews
            Label(status.dueText, systemImage: "arrow.triangle.2.circlepath")
                .font(.caption2.weight(.medium))
                .foregroundStyle(status.dueCount > 0 ? Color.teal : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct MediumTodayView: View {
    let status: WidgetSnapshot.Status

    var body: some View {
        HStack(spacing: 14) {
            // Streak column
            VStack(alignment: .leading, spacing: 0) {
                StreakFlame(status: status, font: .title3)
                Spacer(minLength: 2)
                Text("\(status.streak)")
                    .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText(value: Double(status.streak)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("day streak")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(status.statusLine)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(status.doneToday ? Color.green : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 84, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .leading)

            // Goals and reviews
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(status.periodGoalTitle)
                        .font(.caption2.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text(status.level)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)

                Spacer(minLength: 4)
                VStack(spacing: 7) {
                    goalRow("Words", status.words, status.goalWords)
                    goalRow("Grammar", status.grammar, status.goalGrammar)
                    goalRow("Kanji", status.kanji, status.goalKanji)
                }
                Spacer(minLength: 4)

                Label(reviewLine, systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(status.dueCount > 0 ? Color.teal : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var reviewLine: String {
        if status.dueCount > 0 { return "\(status.dueCount) reviews due" }
        if let next = status.nextReview {
            return "Next review \(next.formatted(.relative(presentation: .named)))"
        }
        return "All caught up"
    }

    /// One line per goal: name, bar, count.
    private func goalRow(_ title: String, _ done: Int, _ goal: Int) -> some View {
        let fraction = goal > 0 ? Double(min(done, goal)) / Double(goal) : 1
        let met = fraction >= 1
        return HStack(spacing: 8) {
            Text(title)
                .font(.caption2)
                .lineLimit(1)
                .frame(width: 50, alignment: .leading)
            GoalBar(fraction: fraction, tint: met ? .green : .orange)
            Text("\(min(done, goal))/\(goal)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(met ? Color.green : Color.secondary)
                .lineLimit(1)
                .frame(width: 34, alignment: .trailing)
        }
    }
}

// MARK: - Lock Screen

/// Ring = goal progress, centre = streak.
private struct CircularTodayView: View {
    let status: WidgetSnapshot.Status

    var body: some View {
        Gauge(value: status.goalFraction) {
            Image(systemName: "flame.fill")
        } currentValueLabel: {
            VStack(spacing: 0) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 10))
                    .widgetAccentable()
                Text("\(status.streak)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel("\(status.streak)-day streak, goal \(Int(status.goalFraction * 100)) percent")
    }
}

private struct RectangularTodayView: View {
    let status: WidgetSnapshot.Status

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("\(status.streak)-day streak", systemImage: "flame.fill")
                .font(.headline)
                .widgetAccentable()
            Text("\(status.dueText) · Goal \(Int((status.goalFraction * 100).rounded()))%")
                .font(.caption)
            Text(status.statusLine)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct InlineTodayView: View {
    let status: WidgetSnapshot.Status

    var body: some View {
        Label("\(status.streak) · \(status.dueText)", systemImage: "flame.fill")
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, status: .preview)
}

#Preview("Medium", as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, status: .preview)
}

#Preview("Lock circle", as: .accessoryCircular) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, status: .preview)
}

#Preview("Lock rectangle", as: .accessoryRectangular) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, status: .preview)
}
