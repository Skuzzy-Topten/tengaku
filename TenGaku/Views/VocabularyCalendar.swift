import SwiftUI

struct VocabularyCalendarView: View {
    @EnvironmentObject private var learned: LearnedStore

    @State private var month: Date = Calendar.current.startOfDay(for: Date())
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())

    @AppStorage("goalPeriod") private var goalPeriod: GoalPeriod = .daily
    @AppStorage("goalVocabulary") private var goalVocabulary: Int = 10
    @AppStorage("goalGrammar") private var goalGrammar: Int = 3
    @AppStorage("goalKanji") private var goalKanji: Int = 5

    @State private var showResetTodayConfirm = false
    @State private var showResetAllConfirm = false

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    enum GoalPeriod: String, CaseIterable, Identifiable {
        case daily = "Daily"
        case weekly = "Weekly"
        case monthly = "Monthly"

        var id: String { rawValue }

        var component: Calendar.Component {
            switch self {
            case .daily: return .day
            case .weekly: return .weekOfYear
            case .monthly: return .month
            }
        }
    }

    private struct CalendarDay: Identifiable {
        let id = UUID()
        let date: Date?
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private var monthTitle: String {
        month.formatted(.dateTime.month(.wide).year())
    }

    private var days: [CalendarDay] {
        guard
            let interval = calendar.dateInterval(of: .month, for: month),
            let range = calendar.range(of: .day, in: .month, for: month)
        else {
            return []
        }

        let firstOfMonth = interval.start
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingBlanks = (firstWeekday - calendar.firstWeekday + 7) % 7

        var result = (0..<leadingBlanks).map { _ in CalendarDay(date: nil) }
        for offset in 0..<range.count {
            if let date = calendar.date(byAdding: .day, value: offset, to: firstOfMonth) {
                result.append(CalendarDay(date: date))
            }
        }
        return result
    }

    private var selectedVocabulary: Int { learned.count(on: selectedDate, prefix: "vocab-") }
    private var selectedGrammar: Int { learned.count(on: selectedDate, prefix: "grammar-") }
    private var selectedKanji: Int { learned.count(on: selectedDate, prefix: "kanji-") }
    private var selectedTotal: Int { learned.count(on: selectedDate) }

    private var goalInterval: DateInterval {
        calendar.dateInterval(of: goalPeriod.component, for: Date())
            ?? DateInterval(start: Date(), duration: 0)
    }

    private var goalVocabularyProgress: Int { learned.count(in: goalInterval, prefix: "vocab-") }
    private var goalGrammarProgress: Int { learned.count(in: goalInterval, prefix: "grammar-") }
    private var goalKanjiProgress: Int { learned.count(in: goalInterval, prefix: "kanji-") }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                streakCard
                calendarCard
                selectedCard
                goalCard
                resetButtons
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var streakCard: some View {
        let todayDone = learned.count(on: Date()) > 0

        return VStack(spacing: 12) {
            HStack {
                HStack(spacing: 10) {
                    Image(systemName: "flame.fill")
                        .font(.title2)
                        .foregroundStyle(learned.currentStreak > 0 ? Color.orange : Color.secondary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(learned.currentStreak)")
                            .font(.title.weight(.bold))
                            .foregroundColor(.primary)

                        Text("day streak")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(learned.longestStreak)")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.primary)

                    Text("longest")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Divider()

            HStack(spacing: 6) {
                Image(systemName: todayDone ? "checkmark.circle.fill" : "circle")
                    .font(.footnote)
                    .foregroundStyle(todayDone ? Color.green : Color.secondary)

                Text(todayDone ? "You've studied today" : "Study today to keep your streak")
                    .font(.footnote)
                    .foregroundColor(todayDone ? .primary : .secondary)

                Spacer()
            }
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var calendarCard: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    changeMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)

                Spacer()

                Text(monthTitle)
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                Button {
                    changeMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(days) { day in
                    dayCell(day)
                }
            }
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func dayCell(_ day: CalendarDay) -> some View {
        if let date = day.date {
            let count = learned.count(on: date)
            let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
            let isToday = calendar.isDateInToday(date)

            Button {
                if selectedDate != date { SoundEffects.play(.select) }
                selectedDate = date
            } label: {
                Text("\(calendar.component(.day, from: date))")
                    .font(.callout)
                    .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        isSelected ? Color.primary : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                    .overlay(alignment: .topTrailing) {
                        if count > 0 {
                            Circle()
                                .fill(isSelected ? Color(.systemBackground) : Color.primary)
                                .frame(width: 6, height: 6)
                                .padding(6)
                        }
                    }
                    .overlay {
                        if isToday && !isSelected {
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.4), lineWidth: 1)
                        }
                    }
            }
            .buttonStyle(.plain)
        } else {
            Color.clear.frame(height: 42)
        }
    }

    private var selectedCard: some View {
        VStack(spacing: 12) {
            Text(selectedDate, style: .date)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 12) {
                statTile(title: "Vocab", value: selectedVocabulary)
                statTile(title: "Grammar", value: selectedGrammar)
                statTile(title: "Kanji", value: selectedKanji)
            }
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func statTile(title: String, value: Int) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title.weight(.bold))
                .foregroundColor(.primary)

            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
    }

    private var goalCard: some View {
        VStack(spacing: 12) {
            Text("Goal")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Text("Period")
                    .font(.body)
                    .foregroundColor(.primary)

                Spacer()

                Picker("Period", selection: $goalPeriod) {
                    ForEach(GoalPeriod.allCases) { period in
                        Text(period.rawValue).tag(period)
                    }
                }
                .pickerStyle(.menu)
                .selectSound(on: goalPeriod)
            }

            Divider()

            goalRow(title: "Vocabulary", goal: $goalVocabulary, progress: goalVocabularyProgress)

            Divider()

            goalRow(title: "Grammar", goal: $goalGrammar, progress: goalGrammarProgress)

            Divider()

            goalRow(title: "Kanji", goal: $goalKanji, progress: goalKanjiProgress)
        }
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func goalRow(title: String, goal: Binding<Int>, progress: Int) -> some View {
        let target = max(goal.wrappedValue, 0)
        let reached = target > 0 && progress >= target

        return VStack(spacing: 8) {
            HStack {
                Text(title)
                    .font(.body)
                    .foregroundColor(.primary)

                Spacer()

                Stepper(value: goal, in: 0...500) {
                    Text("\(goal.wrappedValue)")
                        .font(.body.weight(.medium))
                        .foregroundColor(.primary)
                }
                .fixedSize()
                .selectSound(on: goal.wrappedValue)
            }

            HStack {
                Text("\(progress) / \(target)")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                if reached {
                    Text("Goal reached")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.primary)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .animation(.bouncy, value: reached)

            GrowingProgressBar(fraction: Double(min(progress, max(target, 1))) / Double(max(target, 1)))
        }
    }

    private var resetButtons: some View {
        HStack(spacing: 12) {
            resetButton(
                title: "Reset Today",
                isPresented: $showResetTodayConfirm,
                message: "Reset today's records?"
            ) {
                learned.resetToday()
            }

            resetButton(
                title: "Reset All",
                isPresented: $showResetAllConfirm,
                message: "Reset all records?"
            ) {
                learned.resetAll()
            }
        }
    }

    private func resetButton(
        title: String,
        isPresented: Binding<Bool>,
        message: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: .destructive) {
            isPresented.wrappedValue = true
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: Capsule())
        }
        .buttonStyle(.plain)
        .popover(isPresented: isPresented) {
            VStack(spacing: 12) {
                Text(message)
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)

                Button(role: .destructive) {
                    withAnimation(.snappy(duration: 0.25)) {
                        action()
                    }
                    isPresented.wrappedValue = false
                } label: {
                    Text("Reset")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }

                Button {
                    isPresented.wrappedValue = false
                } label: {
                    Text("Cancel")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            }
            .padding()
            .frame(width: 220)
            .presentationCompactAdaptation(.popover)
        }
    }

    private func changeMonth(by value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: month) {
            withAnimation(.snappy(duration: 0.2)) {
                month = newMonth
            }
        }
    }
}

#Preview {
    NavigationStack {
        VocabularyCalendarView()
            .environmentObject(LearnedStore())
    }
}
