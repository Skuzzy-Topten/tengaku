import SwiftUI

/// The placement test screen: intro → questions level by level → suggested level.
/// Used from onboarding (as a full-screen cover) and from Settings (pushed).
struct PlacementTestView: View {
    /// Called with the level the learner chose to use, or nil to pick one themselves.
    var onFinish: (String?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Stage { case intro, testing, result }

    @State private var stage: Stage = .intro
    @State private var levelIndex = 0
    @State private var questions: [QuizQuestion] = []
    @State private var index = 0
    @State private var correctThisLevel = 0
    @State private var scores: [String: Int] = [:]
    @State private var selected: String?
    @State private var confettiBurst = 0

    private var level: String { Placement.levels[levelIndex] }
    private var current: QuizQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    private var suggested: String { Placement.suggestedLevel(scores: scores) }

    var body: some View {
        Group {
            switch stage {
            case .intro: intro
            case .testing:
                if let current { questionView(current) }
            case .result: result
            }
        }
        .animation(.snappy(duration: 0.3), value: stage)
        .overlay {
            if !reduceMotion {
                ConfettiView(burst: confettiBurst)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(trigger: selected) { _, new in
            guard let new, let current else { return nil }
            return new == current.answer ? .success : .error
        }
        .navigationTitle("Placement test")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Intro

    private var intro: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()

            Text("Find your level")
                .font(.largeTitle.weight(.semibold))

            Text("A few quick questions on words, grammar and kanji, starting easy and getting harder. It stops as soon as it finds your level.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 10) {
                point("timer", "About 1–3 minutes")
                point("questionmark.circle", "Not sure? Tap \"I don't know\" instead of guessing")
                point("checkmark.seal", "Your progress and streak aren't changed")
            }
            .padding(.top, 4)

            Spacer()

            primaryButton("Start test") { start() }
            secondaryButton("Skip, I'll choose my level") { onFinish(nil) }
        }
        .padding()
        .padding(.bottom, 20)
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .frame(width: 22)
                .foregroundStyle(Color.secondary)
            Text(text)
                .font(.subheadline)
                .foregroundColor(.primary)
        }
    }

    // MARK: - Questions

    private func questionView(_ question: QuizQuestion) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                // Progress grows with levels passed: each level is a fifth of the bar.
                GrowingProgressBar(fraction: (Double(levelIndex) + Double(index) / Double(max(questions.count, 1))) / Double(Placement.levels.count))

                HStack {
                    Text("Level \(level)")
                        .font(.footnote.weight(.semibold))
                    Spacer()
                    Text("Question \(index + 1) of \(questions.count)")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .contentTransition(.numericText(value: Double(index)))
                }

                VStack(spacing: 10) {
                    Text(question.prompt)
                        .font(.system(size: promptSize(question), weight: .semibold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    if let reading = question.reading {
                        Text(reading)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                .id(question.id)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))

                VStack(spacing: 10) {
                    ForEach(question.options, id: \.self) { option in
                        optionButton(option, question: question)
                    }
                }
                .id("options-\(question.id)")

                Button {
                    answer(nil, question: question)
                } label: {
                    Text("I don't know")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.secondary)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .disabled(selected != nil)
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func promptSize(_ question: QuizQuestion) -> CGFloat {
        let long = question.prompt.count > 10
        if question.promptIsJapanese { return long ? 24 : 44 }
        return long ? 20 : 26
    }

    private func optionButton(_ option: String, question: QuizQuestion) -> some View {
        let isAnswer = option == question.answer
        let isPicked = option == selected
        let revealed = selected != nil
        var color: Color?
        if revealed && isAnswer {
            color = .green
        } else if revealed && isPicked {
            color = .red
        }
        let tint = color

        return Button {
            answer(option, question: question)
        } label: {
            HStack {
                Text(option)
                    .font(.body)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
                if let tint {
                    Image(systemName: isAnswer ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(tint)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding()
            .background((tint ?? .clear).opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke((tint ?? Color.primary).opacity(tint == nil ? 0.2 : 0.6), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.pressable)
        .disabled(revealed)
    }

    // MARK: - Result

    private var result: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Your starting level")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.top, 24)

                Text(suggested)
                    .font(.system(size: 64, weight: .bold))
                    .contentTransition(.numericText())

                Text(resultMessage)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 10) {
                    ForEach(Placement.levels, id: \.self) { lvl in
                        levelRow(lvl)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))

                Text("Every tab (Vocabulary, Grammar, Kanji, Conversation, Reading, Sentences and Conjugation) will open at \(suggested). Earlier levels stay available any time.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                primaryButton("Start at \(suggested)") {
                    Placement.save(result: suggested)
                    onFinish(suggested)
                }
                secondaryButton("I'll choose my level") { onFinish(nil) }
                secondaryButton("Take the test again") { start() }
            }
            .padding()
            .padding(.bottom, 90)
        }
    }

    private var resultMessage: String {
        let passed = scores.filter { $0.value >= Placement.passMark }.count
        switch passed {
        case 0: return "Let's build strong foundations, starting from the basics."
        case Placement.levels.count: return "Impressive! You passed every level. N1 is where you belong."
        default:
            let last = Placement.levels[passed - 1]
            return "You did well up to \(last). \(suggested) is where things get new for you."
        }
    }

    private func levelRow(_ lvl: String) -> some View {
        let score = scores[lvl]
        let passed = (score ?? 0) >= Placement.passMark
        return HStack(spacing: 10) {
            Text(lvl)
                .font(.subheadline.weight(.semibold))
                .frame(width: 30, alignment: .leading)
            GrowingProgressBar(fraction: Double(score ?? 0) / Double(Placement.questionsPerLevel))
            Group {
                if let score {
                    Text("\(score)/\(Placement.questionsPerLevel)")
                } else {
                    Text("—")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundColor(.secondary)
            .frame(width: 34, alignment: .trailing)
            Image(systemName: score == nil ? "circle.dashed" : passed ? "checkmark.circle.fill" : "arrow.right.circle.fill")
                .foregroundStyle(score == nil ? Color.secondary.opacity(0.5) : passed ? Color.green : Color.primary)
        }
    }

    // MARK: - Buttons

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.primary, in: Capsule())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
    }

    // MARK: - Flow

    private func start() {
        scores = [:]
        levelIndex = 0
        stage = .testing
        loadLevel()
    }

    private func loadLevel() {
        questions = Placement.questions(for: level)
        index = 0
        correctThisLevel = 0
        selected = nil
        // No data for this level: treat it as where to start.
        if questions.isEmpty { finish() }
    }

    /// `option` is nil for "I don't know".
    private func answer(_ option: String?, question: QuizQuestion) {
        guard selected == nil else { return }
        let right = option == question.answer
        withAnimation(.snappy(duration: 0.2)) {
            // Show the right answer even for "I don't know".
            selected = option ?? ""
        }
        if right { correctThisLevel += 1 }
        SoundEffects.play(right ? .correct : .wrong)

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(right ? 0.6 : 1.1))
            next()
        }
    }

    private func next() {
        let remaining = questions.count - (index + 1)
        let wrongSoFar = (index + 1) - correctThisLevel
        let maxWrong = questions.count - Placement.passMark

        // Stop a level early once it can no longer be passed, so the test stays short.
        let levelDone = remaining == 0 || wrongSoFar > maxWrong

        if !levelDone {
            withAnimation(.snappy(duration: 0.3)) {
                selected = nil
                index += 1
            }
            return
        }

        scores[level] = correctThisLevel
        let passed = correctThisLevel >= Placement.passMark
        if passed && levelIndex + 1 < Placement.levels.count {
            SoundEffects.play(.unlock)
            withAnimation(.snappy(duration: 0.3)) {
                levelIndex += 1
                loadLevel()
            }
        } else {
            finish()
        }
    }

    private func finish() {
        withAnimation(.snappy(duration: 0.35)) { stage = .result }
        SoundEffects.play(.celebrate)
        confettiBurst += 1
    }
}

#Preview {
    NavigationStack {
        PlacementTestView { _ in }
    }
}
