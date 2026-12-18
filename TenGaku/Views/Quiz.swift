import SwiftUI

struct QuizView: View {
    let makeQuestions: () -> [QuizQuestion]
    /// Set for a test: share of first-try answers needed to pass, shown on the results screen.
    var passMark: Double? = nil
    /// Message shown when a test is passed.
    var passMessage = "Passed"
    /// Called with (score, question count) when a first run finishes (not on retries).
    var onFinish: ((Int, Int) -> Void)? = nil

    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore
    @Environment(\.dismiss) private var dismiss

    @State private var questions: [QuizQuestion] = []
    @State private var index = 0
    @State private var selected: String?
    /// What the learner typed, for typed-answer questions.
    @State private var typed = ""
    @FocusState private var typingFocused: Bool
    @State private var score = 0
    @State private var finished = false
    @State private var writing = WritingProgress()
    /// Questions answered wrong this round, offered again on the results screen.
    @State private var missed: [QuizQuestion] = []
    /// True while retrying mistakes, which don't count toward reviews again.
    @State private var isRetry = false
    /// Bumped on each wrong answer to shake the chosen option.
    @State private var wrongShakes: CGFloat = 0
    @State private var confettiBurst = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// New questions slide in from the right; answered ones slide out to the left.
    private let questionTransition: AnyTransition = .asymmetric(
        insertion: .move(edge: .trailing).combined(with: .opacity),
        removal: .move(edge: .leading).combined(with: .opacity)
    )

    private var current: QuizQuestion? {
        questions.indices.contains(index) ? questions[index] : nil
    }

    var body: some View {
        Group {
            if questions.isEmpty {
                Text("Not enough items to start a quiz.\nNeed at least 4.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            } else if finished {
                resultsView
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else if let current {
                scrollableQuestion(current)
            }
        }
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
        .navigationTitle("Study")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: startIfNeeded)
    }

    private func questionView(_ question: QuizQuestion) -> some View {
        VStack(spacing: 20) {
            GrowingProgressBar(fraction: Double(index + 1) / Double(questions.count))

            HStack {
                Text("Question \(index + 1) of \(questions.count)")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .contentTransition(.numericText(value: Double(index)))
                Spacer()
                learningBadge(question)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ZStack {
                VStack(spacing: 10) {
                    if question.isListening && selected == nil {
                        listeningPrompt(question)
                    } else {
                        promptContent(question)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                )
                .id(question.id)
                .transition(questionTransition)
            }
            .task(id: question.id) {
                if question.isListening, let speakText = question.speakText {
                    Speaker.speak(speakText)
                }
            }

            if question.typesAnswer {
                typingSection(question)
            } else if let strokes = writingStrokes(for: question) {
                writingSection(question, strokes: strokes)
            } else {
                // ZStack so the outgoing and incoming options overlap while sliding.
                ZStack {
                    VStack(spacing: 10) {
                        ForEach(question.options, id: \.self) { option in
                            optionButton(option, question: question)
                        }
                    }
                    .id(question.id)
                    .transition(questionTransition)
                }
            }

            if selected != nil, let explanation = question.explanation {
                explanationCard(explanation)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Spacer()

            if selected != nil {
                Button {
                    advance()
                } label: {
                    Text(index + 1 == questions.count ? "See results" : "Next")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.pressable)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(nextButtonID)
            }
        }
        .padding()
        .padding(.bottom, 90)
    }

    private let nextButtonID = "quiz-next-button"

    /// Scrolls when the answer, rule card and Next button don't fit above the navbar.
    /// The Spacer still pushes Next to the bottom when everything fits.
    private func scrollableQuestion(_ question: QuizQuestion) -> some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView {
                    questionView(question)
                        .frame(minHeight: geo.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollEdgeEffectHidden(true, for: .bottom)
                // Tracing a kanji uses drags, so don't let the page scroll under the finger.
                .scrollDisabled(writingStrokes(for: question) != nil && selected == nil)
                .onChange(of: selected) { _, new in
                    guard new != nil else { return }
                    Task { @MainActor in
                        // Wait for the rule card and Next button to appear.
                        try? await Task.sleep(for: .seconds(0.35))
                        withAnimation(.smooth(duration: 0.4)) {
                            proxy.scrollTo(nextButtonID, anchor: .bottom)
                        }
                    }
                }
            }
        }
    }

    /// "✨ New word / kanji / grammar" for items you're learning for the first time,
    /// "Review" for ones you've learned. Kana drills, conjugation and retry rounds
    /// don't track learning, so they get no badge.
    @ViewBuilder
    private func learningBadge(_ question: QuizQuestion) -> some View {
        if question.tracksProgress && question.marksLearned {
            let kind = question.learnedID.hasPrefix("kanji-") ? "kanji"
                : question.learnedID.hasPrefix("grammar-") ? "grammar" : "word"
            let tint = question.isNew ? Color.orange : Color.secondary
            Label(question.isNew ? "New \(kind)" : "Review",
                  systemImage: question.isNew ? "sparkles" : "arrow.clockwise")
                .font(.footnote.weight(.bold))
                .foregroundStyle(question.isNew ? Color.white : tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(question.isNew ? tint : tint.opacity(0.15), in: Capsule())
                .transition(.scale.combined(with: .opacity))
                .id("badge-\(question.id)")
        }
    }

    @ViewBuilder
    private func promptContent(_ question: QuizQuestion) -> some View {
        // Learning items (words, kanji, grammar) say whether they're new or a review.
        // The badge itself is shown in the header row (see `learningBadge`).
        if let tag = question.promptTag {
            Text(tag)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.primary, in: Capsule())
        }

        Text(question.prompt)
            .font(.system(size: question.promptIsJapanese ? 44 : 26, weight: .semibold))
            .foregroundColor(.primary)
            .multilineTextAlignment(.center)
            .padding(.horizontal)

        if let reading = question.reading {
            Text(reading)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }

        if let speakText = question.speakText {
            Button {
                Speaker.speak(speakText)
            } label: {
                Image("icon-voice")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                    .foregroundStyle(Color.secondary)
                    .frame(width: 32, height: 32)
                    .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func listeningPrompt(_ question: QuizQuestion) -> some View {
        VStack(spacing: 12) {
            Button {
                if let speakText = question.speakText {
                    Speaker.speak(speakText)
                }
            } label: {
                Image("icon-voice")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 32, height: 32)
                    .foregroundStyle(Color(.systemBackground))
                    .frame(width: 80, height: 80)
                    .background(Color.primary, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Text("Listen and choose the meaning")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Writing questions

    /// Stroke data for a writing question, or nil to fall back to multiple choice.
    private func writingStrokes(for question: QuizQuestion) -> [KanjiStrokeData]? {
        guard let character = question.writeKanji?.first else { return nil }
        return KanjiVGLoader.strokes(for: character)
    }

    private func writingSection(_ question: QuizQuestion, strokes: [KanjiStrokeData]) -> some View {
        let isAnswered = selected != nil
        let isCorrect = selected == question.answer

        return VStack(spacing: 12) {
            KanjiWritingPad(
                strokes: strokes,
                progress: $writing,
                showGuide: false,
                revealed: isAnswered
            )
            .frame(maxWidth: 260)
            .id(question.id)
            .onChange(of: writing.completed) { _, completed in
                guard completed >= strokes.count, selected == nil else { return }
                // Writing it without needing a hint counts as correct.
                answer(writing.hintsUsed == 0 ? question.answer : "", question: question)
            }

            if isAnswered {
                HStack(spacing: 6) {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(isCorrect ? Color.green : Color.red)
                    Text(isCorrect ? "Correct — \(question.answer)" : "The answer is \(question.answer)")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                }
            } else {
                HStack {
                    Text(writing.misses >= KanjiWritingPad.hintAfter
                         ? "Follow the red stroke from the dot."
                         : "Write it stroke by stroke.")
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    Spacer()

                    Button("Show answer") {
                        answer("", question: question)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.primary)
                }
                .frame(maxWidth: 260)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func optionButton(_ option: String, question: QuizQuestion) -> some View {
        let isAnswered = selected != nil
        let isCorrect = option == question.answer
        let isChosen = option == selected

        let background: Color = {
            guard isAnswered else { return Color.primary.opacity(0.06) }
            if isCorrect { return Color.green.opacity(0.2) }
            if isChosen { return Color.red.opacity(0.2) }
            return Color.primary.opacity(0.06)
        }()

        return Button {
            answer(option, question: question)
        } label: {
            HStack {
                Text(option)
                    .font(.body)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)

                Spacer()

                if isAnswered && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                        .transition(
                            .scale(scale: 0.2).animation(.bouncy(duration: 0.45, extraBounce: 0.3))
                                .combined(with: .opacity)
                        )
                } else if isAnswered && isChosen {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.red)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 6))
            // The row is full width, so it only nudges; the checkmark carries the big bounce.
            .popOnChange(isAnswered && isCorrect, haptics: false, strength: 0.1)
            .modifier(ShakeEffect(shakes: isChosen && !isCorrect ? wrongShakes : 0))
        }
        .buttonStyle(.pressable)
        .disabled(isAnswered)
    }

    private var resultsView: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.primary)
                .symbolEffect(.bounce, options: .repeat(.periodic(2, delay: 0.3)), isActive: !reduceMotion)

            HStack(alignment: .firstTextBaseline, spacing: 0) {
                CountUpText(value: score, font: .system(size: 44, weight: .bold), delay: 0.3)
                Text(" / \(questions.count)")
                    .font(.system(size: 44, weight: .bold))
            }
            .foregroundColor(.primary)

            Text(isRetry ? "fixed" : "correct")
                .font(.subheadline)
                .foregroundColor(.secondary)

            if let passMark, !isRetry {
                let needed = Int((passMark * Double(questions.count)).rounded(.up))
                let passed = score >= needed
                HStack(spacing: 6) {
                    Image(systemName: passed ? "lock.open.fill" : "lock.fill")
                        .symbolEffect(.bounce, value: passed)
                    Text(passed ? passMessage : "Get \(needed) of \(questions.count) to pass. Try again!")
                }
                .font(.subheadline.weight(.medium))
                .foregroundColor(passed ? .primary : .secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .overlay(Capsule().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                .riseIn(delay: 0.6)
            }

            Spacer()

            VStack(spacing: 10) {
                if !missed.isEmpty {
                    Button {
                        retryMistakes()
                    } label: {
                        Text("Retry \(missed.count) \(missed.count == 1 ? "mistake" : "mistakes")")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .tapSound(.press)
                }

                Button {
                    buildQuiz()
                } label: {
                    Text("Study again")
                        .font(.subheadline.weight(missed.isEmpty ? .semibold : .medium))
                        .foregroundStyle(missed.isEmpty ? Color(.systemBackground) : Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(missed.isEmpty ? Color.primary : Color.clear, in: Capsule())
                        .overlay(Capsule().stroke(Color.primary.opacity(missed.isEmpty ? 0 : 0.3), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .tapSound(.press)

                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .padding(.bottom, 90)
    }

    private func startIfNeeded() {
        if questions.isEmpty {
            buildQuiz()
        }
    }

    private func buildQuiz() {
        start(makeQuestions(), retry: false)
    }

    /// Replays this round's misses with fresh ids (so views reset) and
    /// reshuffled options. Retries only affect the score shown here; the
    /// original miss was already recorded for spaced review.
    private func retryMistakes() {
        let retry = missed.shuffled().map { question in
            var copy = QuizQuestion(
                learnedID: question.learnedID,
                prompt: question.prompt,
                reading: question.reading,
                answer: question.answer,
                options: question.options.shuffled(),
                speakText: question.speakText,
                promptIsJapanese: question.promptIsJapanese,
                isListening: question.isListening,
                writeKanji: question.writeKanji
            )
            copy.tracksProgress = false
            copy.marksLearned = question.marksLearned
            copy.typesAnswer = question.typesAnswer
            copy.acceptedAnswers = question.acceptedAnswers
            copy.explanation = question.explanation
            copy.promptTag = question.promptTag
            copy.answerSpeech = question.answerSpeech
            copy.isNew = question.isNew
            return copy
        }
        start(retry, retry: true)
    }

    // MARK: - Typed answers

    private func typingSection(_ question: QuizQuestion) -> some View {
        let isAnswered = selected != nil
        let isCorrect = selected == question.answer

        return VStack(spacing: 12) {
            if isAnswered {
                HStack(spacing: 6) {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(isCorrect ? Color.green : Color.red)
                        .transition(.scale.combined(with: .opacity))
                    if isCorrect {
                        Text("Correct")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                    } else {
                        Text(typed.isEmpty ? "Skipped" : "You wrote \(typed)")
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .strikethrough(!typed.isEmpty, color: .red)
                    }
                }
                .modifier(ShakeEffect(shakes: isCorrect ? 0 : wrongShakes))
            } else {
                HStack(spacing: 8) {
                    TextField("Type in hiragana", text: $typed)
                        .font(.title3)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($typingFocused)
                        .onSubmit { checkTyped(question) }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.primary.opacity(typingFocused ? 0.5 : 0.2), lineWidth: 1)
                        )

                    Button {
                        checkTyped(question)
                    } label: {
                        Text("Check")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(Color.primary, in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(typed.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
                }

                HStack {
                    Text("Use the Japanese (かな) keyboard")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Button("Show answer") {
                        typed = ""
                        answer("", question: question)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.primary)
                }
            }
        }
        .id(question.id)
        .onAppear { typingFocused = true }
    }

    private func checkTyped(_ question: QuizQuestion) {
        let entry = typed.filter { !$0.isWhitespace && $0 != "。" }
        guard !entry.isEmpty, selected == nil else { return }
        let accepted = Set([question.answer] + question.acceptedAnswers)
        typingFocused = false
        answer(accepted.contains(entry) ? question.answer : entry, question: question)
    }

    private func explanationCard(_ text: String) -> some View {
        let lines = text.split(separator: "\n", maxSplits: 1).map(String.init)
        return VStack(alignment: .leading, spacing: 4) {
            if let first = lines.first {
                Text(first)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.primary)
            }
            if lines.count > 1 {
                Text(lines[1])
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }

    private func start(_ newQuestions: [QuizQuestion], retry: Bool) {
        questions = newQuestions
        isRetry = retry
        missed = []
        index = 0
        selected = nil
        score = 0
        finished = false
        writing = WritingProgress()
    }

    private func answer(_ option: String, question: QuizQuestion) {
        guard selected == nil else { return }
        let correct = option == question.answer
        withAnimation(.snappy(duration: 0.3)) {
            selected = option
        }
        if let speech = question.answerSpeech {
            // Let the result sound play first, then read the correct form.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { Speaker.speak(speech) }
        }
        if correct {
            score += 1
            SoundEffects.play(.correct)
        } else {
            missed.append(question)
            SoundEffects.play(.wrong)
            withAnimation(.linear(duration: 0.4)) { wrongShakes += 1 }
        }
        guard question.tracksProgress else { return }
        if correct {
            if question.marksLearned { learned.markLearned(question.learnedID) }
        }
        reviews.review(question.learnedID, correct: correct)
    }

    private func advance() {
        wrongShakes = 0
        withAnimation(.snappy(duration: 0.4)) {
            if index + 1 == questions.count {
                finished = true
            } else {
                index += 1
                SoundEffects.play(.swish)
                selected = nil
                typed = ""
                writing = WritingProgress()
            }
        }
        // A perfect first run earns confetti.
        if finished && !isRetry && score == questions.count {
            SoundEffects.play(.celebrate)
            if !reduceMotion { confettiBurst += 1 }
        }
        if finished && !isRetry {
            onFinish?(score, questions.count)
        }
    }
}

/// "N new" pill shown inside a Study button; hidden when the quiz has nothing new.
struct StudyNewBadge: View {
    let count: Int

    var body: some View {
        if count > 0 {
            Text("\(count) new")
                .font(.caption2.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.orange, in: Capsule())
        }
    }
}

#Preview {
    NavigationStack {
        QuizView { QuizBuilder.makeVocabularyQuiz(from: VocabularyLoader.load(level: "N5")) }
            .environmentObject(LearnedStore())
            .environmentObject(ReviewStore())
    }
}
