import SwiftUI

/// A graded passage: furigana text with tap-to-lookup words, audio, translation,
/// and comprehension questions underneath.
struct ReadingPassageView: View {
    let passage: ReadingPassage
    let level: String

    @EnvironmentObject private var learned: LearnedStore
    @EnvironmentObject private var bookmarks: BookmarkStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var player = SentencePlayer()

    @AppStorage("showFurigana") private var showFurigana = true
    @AppStorage("readingShowTranslation") private var showTranslation = false

    @State private var lookup: LookupSelection?
    /// Shuffled option order for each question.
    @State private var order: [[Int]] = []
    /// Question index → chosen option index (in the data's order).
    @State private var answers: [Int: Int] = [:]
    @State private var flashedSentence: Int?
    @State private var confettiBurst = 0

    private let passageID = "reading-passage-text"

    private var learnedID: String { "reading-\(passage.id)" }
    private var score: Int { answers.filter { passage.questions[$0.key].answer == $0.value }.count }
    private var finished: Bool { !passage.questions.isEmpty && answers.count == passage.questions.count }

    struct LookupSelection: Identifiable {
        let id = UUID()
        let token: ReadingToken
        let entry: WordEntry
    }

    /// A token with its place in the passage.
    private struct Placed: Identifiable {
        let id: String
        let sentence: Int
        let token: ReadingToken
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    controls
                    passageCard
                        .id(passageID)
                    if !passage.questions.isEmpty {
                        questionsSection(proxy: proxy)
                    }
                    ReportMistakeButton(item: passage.title, level: level, kind: "Reading")
                }
                .padding()
                .padding(.bottom, 90)
            }
            .scrollEdgeEffectHidden(true, for: .bottom)
        }
        .overlay {
            if !reduceMotion {
                ConfettiView(burst: confettiBurst)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle(passage.titleJapanese ?? passage.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $lookup) { selection in
            WordLookupSheet(token: selection.token, entry: selection.entry)
                .presentationDetents([.height(300), .medium])
                .presentationDragIndicator(.visible)
                .environmentObject(learned)
                .environmentObject(bookmarks)
        }
        .onAppear {
            player.load(passage.sentences.map(\.spoken))
            if order.isEmpty {
                order = passage.questions.map { Array($0.options.indices).shuffled() }
            }
        }
        .onDisappear { player.stop() }
        .onChange(of: answers.count) { _, count in
            guard count == passage.questions.count, count > 0 else { return }
            learned.markLearned(learnedID)
            if score == count {
                SoundEffects.play(.celebrate)
                if !reduceMotion { confettiBurst += 1 }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 8) {
            if let titleJapanese = passage.titleJapanese {
                Text(titleJapanese)
                    .font(.title2.weight(.semibold))
                    .foregroundColor(.primary)
            }
            Text(passage.title)
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                chip(passage.topic, filled: true)
                chip(level, filled: false)
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        learned.toggle(learnedID)
                        SoundEffects.play(learned.isLearned(learnedID) ? .learned : .tap)
                    }
                } label: {
                    LearnedCheckIcon(isLearned: learned.isLearned(learnedID))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button {
                player.isPlaying ? player.stop() : player.playAll()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: player.isPlaying ? "stop.fill" : "speaker.wave.2.fill")
                        .contentTransition(.symbolEffect(.replace))
                    Text(player.isPlaying ? "Stop" : "Listen")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.primary, in: Capsule())
            }
            .buttonStyle(.pressable)
            .tapSound(.press)

            HStack(spacing: 8) {
                togglePill("Furigana", isOn: $showFurigana)
                togglePill("Translation", isOn: $showTranslation)
                Spacer()
                Text("Tap a word to look it up")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Passage

    private var passageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showTranslation {
                // Sentence by sentence, each with its translation.
                ForEach(Array(passage.sentences.enumerated()), id: \.offset) { index, sentence in
                    VStack(alignment: .leading, spacing: 4) {
                        tokenFlow(placed(in: [index]))
                        Text(sentence.english)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
            } else {
                // One flowing paragraph.
                tokenFlow(placed(in: Array(passage.sentences.indices)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
        .animation(.snappy(duration: 0.3), value: showTranslation)
    }

    private func placed(in sentences: [Int]) -> [Placed] {
        sentences.flatMap { s in
            passage.sentences[s].tokens.enumerated().map { i, token in
                Placed(id: "\(s)-\(i)", sentence: s, token: token)
            }
        }
    }

    private func tokenFlow(_ tokens: [Placed]) -> some View {
        FlowLayout(lineSpacing: 6) {
            ForEach(tokens) { placed in
                tokenView(placed)
            }
        }
    }

    private func tokenView(_ placed: Placed) -> some View {
        let token = placed.token
        let entry = WordLookup.entry(for: token)
        let isLearnedWord = entry?.item.map { learned.isLearned("vocab-\($0.id)") } ?? false
        let isSpeaking = player.currentLine == placed.sentence
        let isFlashed = flashedSentence == placed.sentence
        let segments = token.reading.flatMap { Furigana.segments(text: token.text, reading: $0) }
            ?? [Furigana.Segment(base: token.text, ruby: token.reading)]

        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                Text(segment.base)
                    .font(.title3)
                    .foregroundColor(.primary)
                    .fixedSize()
                    .overlay(alignment: .top) {
                        if showFurigana, let ruby = segment.ruby, ruby != segment.base {
                            Text(ruby)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .offset(y: -15)
                        }
                    }
            }
        }
        // Room for furigana above every token, so lines don't jump when it's toggled.
        .padding(.top, 15)
        .padding(.horizontal, entry == nil ? 0 : 1)
        .background(alignment: .bottom) {
            if isLearnedWord {
                Capsule().fill(Color.green.opacity(0.45)).frame(height: 2).offset(y: 2)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(isFlashed ? Color.orange.opacity(0.22) : isSpeaking ? Color.primary.opacity(0.08) : Color.clear)
        )
        .animation(.snappy(duration: 0.25), value: isSpeaking)
        .animation(.easeInOut(duration: 0.3), value: isFlashed)
        .contentShape(Rectangle())
        .onTapGesture {
            guard let entry else { return }
            SoundEffects.play(.tap)
            Speaker.speak(token.spoken)
            lookup = LookupSelection(token: token, entry: entry)
        }
    }

    // MARK: - Questions

    private func questionsSection(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Questions")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(answers.count) / \(passage.questions.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(answers.count)))
            }
            .foregroundColor(.primary)

            ForEach(Array(passage.questions.enumerated()), id: \.offset) { index, question in
                questionCard(question, index: index, proxy: proxy)
                    .riseIn(delay: 0.05 * Double(index))
            }

            if finished {
                resultsCard
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .animation(.bouncy(duration: 0.4), value: finished)
    }

    private func questionCard(_ question: ReadingQuestion, index: Int, proxy: ScrollViewProxy) -> some View {
        let chosen = answers[index]
        let optionOrder = order.indices.contains(index) ? order[index] : Array(question.options.indices)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Q\(index + 1)")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)

            if let reading = question.questionReading {
                FuriganaText(text: question.question, reading: reading, font: .body)
            } else {
                Text(question.question)
                    .font(.body)
                    .foregroundColor(.primary)
            }
            if showTranslation, let english = question.questionEnglish {
                Text(english)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            VStack(spacing: 8) {
                ForEach(optionOrder, id: \.self) { option in
                    optionButton(question, index: index, option: option, chosen: chosen)
                }
            }

            if chosen != nil {
                VStack(alignment: .leading, spacing: 6) {
                    if let explanation = question.explanation {
                        Text(explanation)
                            .font(.footnote)
                            .foregroundColor(.primary)
                    }
                    if let sentence = question.sentence, passage.sentences.indices.contains(sentence) {
                        Button {
                            showSentence(sentence, proxy: proxy)
                        } label: {
                            Label("Show where it says this", systemImage: "text.magnifyingglass")
                                .font(.footnote.weight(.medium))
                                .foregroundColor(.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
        .animation(.snappy(duration: 0.3), value: chosen)
    }

    private func optionButton(_ question: ReadingQuestion, index: Int, option: Int, chosen: Int?) -> some View {
        let answered = chosen != nil
        let isCorrect = option == question.answer
        let isChosen = option == chosen
        let background: Color = {
            guard answered else { return Color.primary.opacity(0.06) }
            if isCorrect { return Color.green.opacity(0.2) }
            if isChosen { return Color.red.opacity(0.2) }
            return Color.primary.opacity(0.06)
        }()

        return Button {
            guard answers[index] == nil else { return }
            answers[index] = option
            SoundEffects.play(isCorrect ? .correct : .wrong)
        } label: {
            HStack {
                Text(question.options[option])
                    .font(.body)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
                if answered && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                        .transition(.scale(scale: 0.2).animation(.bouncy(duration: 0.45, extraBounce: 0.3)))
                } else if answered && isChosen {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.red)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 6))
            .popOnChange(answered && isCorrect, haptics: false, strength: 0.1)
        }
        .buttonStyle(.pressable)
        .disabled(answered)
        .sensoryFeedback(trigger: chosen) { _, new in
            guard new == option else { return nil }
            return isCorrect ? .success : .error
        }
    }

    private var resultsCard: some View {
        let total = passage.questions.count
        let perfect = score == total
        return VStack(spacing: 10) {
            Image(systemName: perfect ? "star.fill" : "checkmark.seal.fill")
                .font(.system(size: 36))
                .foregroundStyle(perfect ? Color.orange : Color.primary)
                .symbolEffect(.bounce, value: finished)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                CountUpText(value: score, font: .system(size: 34, weight: .bold), delay: 0.2)
                Text(" / \(total)")
                    .font(.system(size: 34, weight: .bold))
            }
            .foregroundColor(.primary)
            Text(perfect ? "Perfect! よくできました" : "Read it again and try the ones you missed")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Button {
                withAnimation(.snappy) {
                    answers = [:]
                    order = passage.questions.map { Array($0.options.indices).shuffled() }
                }
                SoundEffects.play(.swish)
            } label: {
                Text("Try again")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.pressable)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Scrolls up to the passage and briefly highlights the sentence with the answer.
    private func showSentence(_ sentence: Int, proxy: ScrollViewProxy) {
        SoundEffects.play(.select)
        withAnimation(.smooth(duration: 0.5)) { proxy.scrollTo(passageID, anchor: .top) }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.4))
            flashedSentence = sentence
            try? await Task.sleep(for: .seconds(1.8))
            if flashedSentence == sentence { flashedSentence = nil }
        }
    }

    // MARK: - Small views

    private func chip(_ text: String, filled: Bool) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(filled ? Color.primary.opacity(0.08) : Color.clear, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(filled ? 0 : 0.2), lineWidth: 1))
    }

    private func togglePill(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
            SoundEffects.play(isOn.wrappedValue ? .toggleOn : .toggleOff)
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(isOn.wrappedValue ? Color(.systemBackground) : Color.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isOn.wrappedValue ? Color.primary : Color.clear, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn.wrappedValue)
    }
}

/// The card that slides up when a word is tapped.
struct WordLookupSheet: View {
    let token: ReadingToken
    let entry: WordEntry

    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var learned: LearnedStore

    private var bookmark: BookmarkedWord? {
        guard let item = entry.item else { return nil }
        return BookmarkedWord(level: entry.level ?? "N5", item: item)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                if let type = entry.type { chip(type) }
                if let level = entry.level { chip(level) }
                if let item = entry.item, learned.isLearned("vocab-\(item.id)") {
                    Label("Learned", systemImage: "checkmark")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.green)
                }
                Spacer()
            }

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.written)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundColor(.primary)
                    if entry.reading != entry.written {
                        Text(entry.reading)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                Button {
                    Speaker.speak(entry.reading)
                } label: {
                    Image(systemName: "speaker.wave.2")
                        .foregroundStyle(Color.secondary)
                        .frame(width: 36, height: 36)
                        .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                }
                .buttonStyle(.plain)

                if let bookmark {
                    let saved = bookmarks.isBookmarked(bookmark)
                    Button {
                        withAnimation(.snappy(duration: 0.25)) { bookmarks.toggle(bookmark) }
                        SoundEffects.play(bookmarks.isBookmarked(bookmark) ? .bookmark : .unbookmark)
                    } label: {
                        Image("icon-bookmark")
                            .renderingMode(.template)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 16, height: 16)
                            .foregroundStyle(saved ? Color.primary : Color.secondary)
                            .frame(width: 36, height: 36)
                            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                            .popOnChange(saved)
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(entry.meaning)
                .font(.title3)
                .foregroundColor(.primary)

            if token.lookup != nil, token.text != entry.written {
                Text("In the text: \(token.text)（\(token.spoken)）")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .padding(.top, 8)
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.08), in: Capsule())
    }
}
