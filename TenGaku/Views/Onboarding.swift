import SwiftUI

/// First-launch setup: pick a starting level, a daily goal, and a reminder.
/// Shown once; `hasOnboarded` is stored so it never appears again.
struct OnboardingView: View {
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    @AppStorage("selectedLevel") private var vocabLevel: VocabularyView.Level = .n5

    @AppStorage("goalPeriod") private var goalPeriod: VocabularyCalendarView.GoalPeriod = .daily
    @AppStorage("goalVocabulary") private var goalVocabulary = 10
    @AppStorage("goalGrammar") private var goalGrammar = 3
    @AppStorage("goalKanji") private var goalKanji = 5

    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 19
    @AppStorage("reminderMinute") private var reminderMinute = 0

    @State private var page = 0
    @State private var showingPlacement = false
    @State private var placementResult: String?
    @State private var goal: GoalPreset = .regular
    @State private var reminderTime = Calendar.current.date(from: DateComponents(hour: 19, minute: 0)) ?? Date()

    private let pageCount = 4

    /// Daily item targets for vocabulary / grammar / kanji.
    enum GoalPreset: String, CaseIterable, Identifiable {
        case casual = "Casual"
        case regular = "Regular"
        case serious = "Serious"

        var id: String { rawValue }

        var targets: (vocab: Int, grammar: Int, kanji: Int) {
            switch self {
            case .casual: return (5, 1, 3)
            case .regular: return (10, 3, 5)
            case .serious: return (20, 5, 10)
            }
        }

        var detail: String {
            let t = targets
            return "\(t.vocab) words · \(t.grammar) grammar · \(t.kanji) kanji a day"
        }
    }

    var body: some View {
        VStack(spacing: 24) {
            progressDots
                .padding(.top, 24)

            Group {
                switch page {
                case 0: welcomePage
                case 1: levelPage
                case 2: goalPage
                default: reminderPage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
            .id(page)

            bottomBar
        }
        .padding()
        .interactiveDismissDisabled()
    }

    // MARK: - Pages

    private var welcomePage: some View {
        VStack(spacing: 16) {
            Spacer()

            Text("TenGaku")
                .font(.system(size: 48, weight: .semibold))
                .foregroundColor(.primary)

            Text("Welcome")
                .font(.title2.weight(.semibold))
                .foregroundColor(.secondary)

            Text("Learn Japanese vocabulary, grammar, and kanji from N5 to N1, with quizzes, spaced review, and stroke-order practice.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()
        }
    }

    private var levelPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader(
                    title: "Where are you starting?",
                    subtitle: placementResult == nil
                        ? "Take a quick test, or pick your level. You can change it any time on each tab."
                        : "The test suggests \(placementResult!). You can still pick another level."
                )

                placementCard

                Text("Or choose yourself")
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.secondary)
                    .padding(.top, 4)

                ForEach(VocabularyView.Level.allCases) { level in
                    optionRow(
                        title: level.rawValue,
                        detail: levelDetail(level.rawValue),
                        isSelected: vocabLevel == level
                    ) {
                        vocabLevel = level
                    }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .fullScreenCover(isPresented: $showingPlacement) {
            NavigationStack {
                PlacementTestView { level in
                    showingPlacement = false
                    if let level, let picked = VocabularyView.Level(rawValue: level) {
                        placementResult = level
                        vocabLevel = picked
                        // Straight on to the goal page.
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(0.4))
                            withAnimation(.snappy(duration: 0.3)) { page = 2 }
                        }
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            showingPlacement = false
                        } label: {
                            Image(systemName: "xmark")
                        }
                    }
                }
            }
        }
    }

    private var placementCard: some View {
        Button {
            showingPlacement = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: placementResult == nil ? "sparkles" : "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(Color(.systemBackground))
                    .frame(width: 40, height: 40)
                    .background(Color.primary, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(placementResult == nil ? "Take the placement test" : "Placement result: \(placementResult!)")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(placementResult == nil ? "About 2 minutes · finds your level" : "Tap to take it again")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondary)
            }
            .padding()
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }

    private var goalPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader(
                title: "Set a daily goal",
                subtitle: "Small and steady works best. You can adjust this later."
            )

            ForEach(GoalPreset.allCases) { preset in
                optionRow(
                    title: preset.rawValue,
                    detail: preset.detail,
                    isSelected: goal == preset
                ) {
                    goal = preset
                }
            }
        }
    }

    private var reminderPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader(
                title: "Daily reminder",
                subtitle: "Get a nudge to keep your streak going."
            )

            VStack(spacing: 12) {
                HStack {
                    Text("Remind me")
                        .font(.body)
                        .foregroundColor(.primary)
                    Spacer()
                    Toggle("", isOn: $reminderEnabled)
                        .toggleSound(reminderEnabled)
                        .labelsHidden()
                        .tint(.primary)
                }

                if reminderEnabled {
                    Divider()

                    HStack {
                        Text("Time")
                            .font(.body)
                            .foregroundColor(.primary)
                        Spacer()
                        DatePicker("", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
            )
        }
    }

    // MARK: - Components

    private var progressDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<pageCount, id: \.self) { i in
                Capsule()
                    .fill(i == page ? Color.primary : Color.primary.opacity(0.2))
                    .frame(width: i == page ? 20 : 6, height: 6)
            }
        }
        .animation(.snappy(duration: 0.25), value: page)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            if page > 0 {
                Button {
                    withAnimation(.snappy(duration: 0.3)) { page -= 1 }
                } label: {
                    Text("Back")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Button {
                if page + 1 < pageCount {
                    withAnimation(.snappy(duration: 0.3)) { page += 1 }
                } else {
                    finish()
                }
            } label: {
                Text(page == 0 ? "Get started" : page + 1 < pageCount ? "Continue" : "Start learning")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.primary, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func pageHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.title2.weight(.semibold))
                .foregroundColor(.primary)
            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }

    private func optionRow(title: String, detail: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            }
            .padding()
            .background(isSelected ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(isSelected ? 0.4 : 0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func levelDetail(_ level: String) -> String {
        switch level {
        case "N5": return "Beginner — basic words, hiragana and katakana"
        case "N4": return "Elementary — everyday conversation"
        case "N3": return "Intermediate — bridging to real-world Japanese"
        case "N2": return "Upper intermediate — news and work"
        default: return "Advanced — near-fluent comprehension"
        }
    }

    // MARK: - Finish

    private func finish() {
        // Every tab and practice screen opens at the chosen level.
        Placement.apply(level: vocabLevel.rawValue)

        let targets = goal.targets
        goalPeriod = .daily
        goalVocabulary = targets.vocab
        goalGrammar = targets.grammar
        goalKanji = targets.kanji

        if reminderEnabled {
            let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            reminderHour = components.hour ?? 19
            reminderMinute = components.minute ?? 0
            NotificationManager.shared.scheduleDailyReminder(hour: reminderHour, minute: reminderMinute)
        }

        withAnimation(.easeOut(duration: 0.3)) {
            hasOnboarded = true
        }
    }
}

#Preview {
    OnboardingView()
}
