import SwiftUI

struct QuizView: View {
    let makeQuestions: () -> [QuizQuestion]

    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var reviews: ReviewStore
    @Environment(\.dismiss) private var dismiss

    @State private var questions: [QuizQuestion] = []
    @State private var index = 0
    @State private var selected: String?
    @State private var score = 0
    @State private var finished = false
    @State private var writing = WritingProgress()
    /// Questions answered wrong this round, offered again on the results screen.
    @State private var missed: [QuizQuestion] = []
    /// True while retrying mistakes, which don't count toward reviews again.
    @State private var isRetry = false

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
            } else if let current {
                questionView(current)
            }
        }
        .navigationTitle("Study")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: startIfNeeded)
    }

    private func questionView(_ question: QuizQuestion) -> some View {
        VStack(spacing: 20) {
            ProgressView(value: Double(index + 1), total: Double(questions.count))
                .tint(.primary)

            Text("Question \(index + 1) of \(questions.count)")
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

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
            .task(id: question.id) {
                if question.isListening, let speakText = question.speakText {
                    Speaker.speak(speakText)
                }
            }

            if let strokes = writingStrokes(for: question) {
                writingSection(question, strokes: strokes)
            } else {
                VStack(spacing: 10) {
                    ForEach(question.options, id: \.self) { option in
                        optionButton(option, question: question)
                    }
                }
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
                .buttonStyle(.plain)
            }
        }
        .padding()
        .padding(.bottom, 90)
    }

    @ViewBuilder
    private func promptContent(_ question: QuizQuestion) -> some View {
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
                         : "Write the kanji, stroke by stroke.")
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
                } else if isAnswered && isChosen {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.red)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .disabled(isAnswered)
    }

    private var resultsView: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.primary)

            Text("\(score) / \(questions.count)")
                .font(.system(size: 44, weight: .bold))
                .foregroundColor(.primary)

            Text(isRetry ? "fixed" : "correct")
                .font(.subheadline)
                .foregroundColor(.secondary)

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
            return copy
        }
        start(retry, retry: true)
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
        selected = option
        let correct = option == question.answer
        if correct {
            score += 1
        } else {
            missed.append(question)
        }
        guard question.tracksProgress else { return }
        if correct {
            learned.markLearned(question.learnedID)
        }
        reviews.review(question.learnedID, correct: correct)
    }

    private func advance() {
        if index + 1 == questions.count {
            finished = true
        } else {
            index += 1
            selected = nil
            writing = WritingProgress()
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
