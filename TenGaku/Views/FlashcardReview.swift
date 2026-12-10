import SwiftUI

/// One self-rated review card, built from a vocabulary word, kanji or grammar point.
struct Flashcard: Identifiable, Equatable {
    let id: String
    let kind: String
    let front: String
    let reading: String?
    let meaning: String
    let example: String?
    let exampleMeaning: String?
    let speakText: String
}

enum FlashcardBuilder {
    /// Cards for every due id the app has data for, in due order.
    static func make(dueIDs: [String]) -> [Flashcard] {
        var cards: [String: Flashcard] = [:]

        for item in VocabularyLoader.loadAll() {
            let id = "vocab-\(item.id)"
            guard cards[id] == nil else { continue }
            let hasKanji = (item.kanji?.isEmpty == false) && item.kanji != item.hiragana
            cards[id] = Flashcard(
                id: id, kind: "Vocabulary",
                front: hasKanji ? item.kanji! : item.hiragana,
                reading: hasKanji ? "\(item.hiragana) · \(item.romaji)" : item.romaji,
                meaning: item.english,
                example: nil, exampleMeaning: nil,
                speakText: item.hiragana
            )
        }

        for item in KanjiLoader.loadAll() {
            let id = "kanji-\(item.id)"
            guard cards[id] == nil else { continue }
            let readings = [
                item.onyomi.isEmpty ? nil : "On: " + item.onyomi.joined(separator: "、"),
                item.kunyomi.isEmpty ? nil : "Kun: " + item.kunyomi.joined(separator: "、"),
            ].compactMap { $0 }.joined(separator: "   ")
            let example = item.examples.first
            cards[id] = Flashcard(
                id: id, kind: "Kanji",
                front: item.kanji,
                reading: readings.isEmpty ? nil : readings,
                meaning: item.meaning.joined(separator: ", "),
                example: example.map { "\($0.word)（\($0.hiragana)）" },
                exampleMeaning: example?.english,
                speakText: example?.hiragana ?? item.kunyomi.first ?? item.onyomi.first ?? item.kanji
            )
        }

        for item in GrammarLoader.loadAll() {
            let id = "grammar-\(item.id)"
            guard cards[id] == nil else { continue }
            let example = item.examples.first
            cards[id] = Flashcard(
                id: id, kind: "Grammar",
                front: item.pattern,
                reading: item.romaji,
                meaning: item.meaning,
                example: example?.kanji,
                exampleMeaning: example?.english,
                speakText: example?.hiragana ?? item.pattern
            )
        }

        // Conjugation: "書く → て-form" on the front, the answer and rule on the back.
        let conjugationIDs = dueIDs.filter { $0.hasPrefix(ConjugationDrill.idPrefix) }
        if !conjugationIDs.isEmpty {
            let byID = Dictionary(VocabularyLoader.loadAll().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for id in conjugationIDs {
                guard let prompt = ConjugationDrill.prompt(forID: id, in: byID),
                      let solved = ConjugationDrill.solve(prompt) else { continue }
                cards[id] = Flashcard(
                    id: id, kind: "Conjugation",
                    front: prompt.written,
                    reading: "→ \(prompt.form.title) · \(prompt.form.meaning)",
                    meaning: solved.answer.written,
                    example: solved.answer.kana == solved.answer.written ? nil : solved.answer.kana,
                    exampleMeaning: solved.rule,
                    speakText: solved.answer.kana
                )
            }
        }

        return dueIDs.compactMap { cards[$0] }
    }
}

/// Due reviews, as flashcards or a quiz. The choice is remembered.
struct ReviewSessionView: View {
    @EnvironmentObject private var reviews: ReviewStore
    @AppStorage("reviewMode") private var mode = "flashcards"

    var body: some View {
        VStack(spacing: 0) {
            Picker("Review style", selection: $mode) {
                Text("Flashcards").tag("flashcards")
                Text("Quiz").tag("quiz")
            }
            .pickerStyle(.segmented)
            .selectSound(on: mode)
            .padding(.horizontal)
            .padding(.top, 8)

            if mode == "quiz" {
                QuizView {
                    (QuizBuilder.makeReviewQuiz(
                        dueIDs: reviews.dueIDs,
                        vocabulary: VocabularyLoader.loadAll(),
                        kanji: KanjiLoader.loadAll(),
                        grammar: GrammarLoader.loadAll()
                    ) + ConjugationDrill.reviewQuestions(dueIDs: reviews.dueIDs)).shuffled()
                }
                .id("quiz")
            } else {
                FlashcardReviewView()
                    .id("flashcards")
            }
        }
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FlashcardReviewView: View {
    @EnvironmentObject private var reviews: ReviewStore
    @EnvironmentObject private var learned: LearnedStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var queue: [Flashcard] = []
    @State private var started = false
    @State private var revealed = false
    @State private var reviewedCount = 0
    @State private var tally: [ReviewRating: Int] = [:]
    @State private var dragX: CGFloat = 0
    @State private var confettiBurst = 0
    /// Cards rated Again come back at the end, at most this many times each.
    @State private var repeats: [String: Int] = [:]

    private var current: Flashcard? { queue.first }

    var body: some View {
        VStack(spacing: 20) {
            if !started {
                Spacer()
            } else if let card = current {
                header
                cardView(card)
                Spacer(minLength: 0)
                if revealed {
                    ratingButtons(card)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    Text("Think of the answer, then tap the card")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding(.bottom, 8)
                }
            } else {
                doneView
            }
        }
        .padding()
        .padding(.bottom, 90)
        .animation(.snappy(duration: 0.3), value: revealed)
        .overlay {
            if !reduceMotion {
                ConfettiView(burst: confettiBurst)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            guard !started else { return }
            queue = FlashcardBuilder.make(dueIDs: reviews.dueIDs)
            started = true
        }
    }

    // MARK: - Header

    private var header: some View {
        let total = reviewedCount + queue.count
        return VStack(spacing: 8) {
            GrowingProgressBar(fraction: total == 0 ? 0 : Double(reviewedCount) / Double(total))
            HStack {
                Text("\(queue.count) left")
                    .contentTransition(.numericText(value: Double(queue.count)))
                Spacer()
                Text("\(reviewedCount) reviewed")
                    .contentTransition(.numericText(value: Double(reviewedCount)))
            }
            .font(.footnote)
            .foregroundColor(.secondary)
            .monospacedDigit()
        }
    }

    // MARK: - Card

    private func cardView(_ card: Flashcard) -> some View {
        ZStack {
            face { frontContent(card) }
                .opacity(revealed ? 0 : 1)
            face { backContent(card) }
                .opacity(revealed ? 1 : 0)
                // Pre-flip the back so it reads correctly once the card turns.
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .rotation3DEffect(.degrees(revealed ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.25), value: revealed)
        .offset(x: dragX)
        .rotationEffect(.degrees(Double(dragX) / 25))
        .overlay(alignment: .top) { swipeHint }
        .id(card.id + "-\(reviewedCount)")
        .transition(.asymmetric(
            insertion: .scale(scale: 0.92).combined(with: .opacity),
            removal: .move(edge: dragX < 0 ? .leading : .trailing).combined(with: .opacity)
        ))
        .contentShape(Rectangle())
        .onTapGesture {
            guard !revealed else { return }
            SoundEffects.play(.swish)
            revealed = true
            Speaker.speak(card.speakText)
        }
        .gesture(
            // After flipping: swipe right for Good, left for Again.
            DragGesture(minimumDistance: 20)
                .onChanged { value in
                    guard revealed else { return }
                    dragX = value.translation.width
                }
                .onEnded { value in
                    guard revealed else { return }
                    if value.translation.width > 110 {
                        rate(card, .good)
                    } else if value.translation.width < -110 {
                        rate(card, .again)
                    } else {
                        withAnimation(.bouncy) { dragX = 0 }
                    }
                }
        )
        .sensoryFeedback(.impact(weight: .light), trigger: revealed) { _, new in new }
    }

    @ViewBuilder
    private var swipeHint: some View {
        if abs(dragX) > 30 {
            Text(dragX > 0 ? "Good" : "Again")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(.systemBackground))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(dragX > 0 ? Color.green : Color.red, in: Capsule())
                .opacity(min(Double(abs(dragX) - 30) / 60, 1))
                .padding(.top, 14)
        }
    }

    private func face<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 14, content: content)
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 320)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
            )
    }

    @ViewBuilder
    private func frontContent(_ card: Flashcard) -> some View {
        kindChip(card.kind)
        Spacer(minLength: 0)
        Text(card.front)
            .font(.system(size: card.front.count <= 2 ? 72 : 40, weight: .semibold))
            .foregroundColor(.primary)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.5)
        if card.kind == "Conjugation", let target = card.reading {
            // The front has to say which form to produce.
            Text(target)
                .font(.headline)
                .foregroundColor(.primary)
        }
        Spacer(minLength: 0)
        Text("Tap to show")
            .font(.caption)
            .foregroundColor(.secondary)
    }

    @ViewBuilder
    private func backContent(_ card: Flashcard) -> some View {
        kindChip(card.kind)

        Text(card.front)
            .font(.system(size: card.front.count <= 2 ? 52 : 30, weight: .semibold))
            .foregroundColor(.primary)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.5)

        if let reading = card.reading {
            Text(reading)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }

        Text(card.meaning)
            .font(.title3.weight(.medium))
            .foregroundColor(.primary)
            .multilineTextAlignment(.center)

        if let example = card.example {
            VStack(spacing: 2) {
                Text(example)
                    .font(.footnote)
                    .foregroundColor(.primary)
                if let meaning = card.exampleMeaning {
                    Text(meaning)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.top, 4)
        }

        Button {
            Speaker.speak(card.speakText)
        } label: {
            Image(systemName: "speaker.wave.2")
                .font(.footnote)
                .foregroundStyle(Color.secondary)
                .frame(width: 32, height: 32)
                .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func kindChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.08), in: Capsule())
    }

    // MARK: - Rating

    private func ratingButtons(_ card: Flashcard) -> some View {
        let next = reviews.preview(card.id)
        return HStack(spacing: 8) {
            ForEach(ReviewRating.allCases) { rating in
                Button {
                    rate(card, rating)
                } label: {
                    VStack(spacing: 3) {
                        Text(rating.title)
                            .font(.subheadline.weight(.semibold))
                        Text(next[rating].map { Self.shortInterval($0) } ?? "")
                            .font(.caption2)
                            .opacity(0.7)
                    }
                    .foregroundStyle(rating == .good ? Color(.systemBackground) : Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(rating == .good ? Color.primary : Color.clear, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(tint(rating).opacity(rating == .good ? 0 : 0.5), lineWidth: 1)
                    )
                }
                .buttonStyle(.pressable)
            }
        }
    }

    private func tint(_ rating: ReviewRating) -> Color {
        switch rating {
        case .again: return .red
        case .hard: return .orange
        case .good: return .primary
        case .easy: return .green
        }
    }

    private func rate(_ card: Flashcard, _ rating: ReviewRating) {
        reviews.review(card.id, rating: rating)
        if rating != .again && !card.id.hasPrefix(ConjugationDrill.idPrefix) {
            learned.markLearned(card.id)
        }
        tally[rating, default: 0] += 1

        switch rating {
        case .again: SoundEffects.play(.wrong)
        case .hard: SoundEffects.play(.tap)
        case .good: SoundEffects.play(.correct)
        case .easy: SoundEffects.play(.learned)
        }

        withAnimation(.snappy(duration: 0.35)) {
            var rest = Array(queue.dropFirst())
            if rating == .again, repeats[card.id, default: 0] < 3 {
                repeats[card.id, default: 0] += 1
                rest.append(card)
            } else {
                reviewedCount += 1
            }
            queue = rest
            revealed = false
        }
        dragX = 0

        if queue.isEmpty {
            SoundEffects.play(.celebrate)
            if !reduceMotion { confettiBurst += 1 }
        }
    }

    // MARK: - Done

    private var doneView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: reviewedCount == 0 ? "checkmark.circle" : "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.primary)
                .symbolEffect(.bounce, value: reviewedCount)

            Text(reviewedCount == 0 ? "Nothing to review" : "Reviews done")
                .font(.title2.weight(.bold))
                .foregroundColor(.primary)

            if reviewedCount == 0 {
                Text("You're all caught up. Study new items and they'll come back here when they're due.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                HStack(spacing: 10) {
                    ForEach(ReviewRating.allCases) { rating in
                        VStack(spacing: 4) {
                            CountUpText(value: tally[rating, default: 0], font: .title3.weight(.bold), delay: 0.2)
                                .foregroundStyle(tint(rating))
                            Text(rating.title)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    }
                }
                .riseIn(delay: 0.2)
            }
            Spacer()
        }
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    /// "10m", "3d", "2mo", "1.5y".
    nonisolated static func shortInterval(_ date: Date) -> String {
        let seconds = date.timeIntervalSinceNow
        if seconds < 3_600 { return "\(max(Int(seconds / 60), 1))m" }
        if seconds < 86_400 { return "\(Int(seconds / 3_600))h" }
        let days = Int((seconds / 86_400).rounded())
        if days < 31 { return "\(days)d" }
        if days < 365 { return "\(Int((Double(days) / 30).rounded()))mo" }
        let years = Double(days) / 365
        return years < 10 ? String(format: "%.1fy", years) : "\(Int(years))y"
    }
}

#Preview {
    NavigationStack {
        ReviewSessionView()
            .environmentObject(ReviewStore())
            .environmentObject(LearnedStore())
    }
}
