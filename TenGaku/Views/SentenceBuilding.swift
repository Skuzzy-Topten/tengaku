import SwiftUI

/// Hub for sentence building: word order and particle drills.
struct SentenceBuildingView: View {
    @AppStorage("sentenceLevel") private var level = "N5"
    @AppStorage("particleDrillSet") private var particlesRaw = "は,が,を,に,で"

    @State private var wordOrderCount = 0
    @State private var particleCount = 0

    private let levels = ["N5", "N4", "N3", "N2", "N1"]

    private var particles: Set<String> {
        Set(particlesRaw.split(separator: ",").map(String.init))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Level")
                    Spacer()
                    Picker("Level", selection: $level) {
                        ForEach(levels, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .selectSound(on: level)
                }
                .foregroundColor(.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))

                wordOrderCard
                    .riseIn(delay: 0.05)
                particleCard
                    .riseIn(delay: 0.1)
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Sentences")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(level)|\(particlesRaw)") {
            wordOrderCount = SentenceLoader.load(level: level).filter { $0.chunks.count >= 3 }.count
            particleCount = SentenceDrill.particleCount(level: level, particles: particles)
        }
    }

    private var wordOrderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Word order")
                .font(.headline)
            Text("Drag or tap the pieces to build the sentence from its English meaning.")
                .font(.footnote)
                .foregroundColor(.secondary)
            HStack(spacing: 6) {
                ForEach(["私は", "毎朝", "コーヒーを", "飲みます。"], id: \.self) { piece in
                    Text(piece)
                        .font(.footnote)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.25), lineWidth: 1))
                }
            }
            .foregroundColor(.primary)

            startLink(title: wordOrderCount == 0 ? "No sentences for \(level) yet" : "Start · \(min(wordOrderCount, 8)) sentences",
                      enabled: wordOrderCount > 0) {
                WordOrderView(level: level)
            }
        }
        .foregroundColor(.primary)
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    private var particleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Particles")
                .font(.headline)
            Text("Pick the missing particle. Choose which ones to drill:")
                .font(.footnote)
                .foregroundColor(.secondary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(SentenceRules.drillParticles, id: \.self) { particle in
                    let isOn = particles.contains(particle)
                    Button {
                        var next = particles
                        if isOn {
                            guard next.count > 1 else { SoundEffects.play(.locked); return }
                            next.remove(particle)
                        } else {
                            next.insert(particle)
                        }
                        particlesRaw = SentenceRules.drillParticles.filter { next.contains($0) }.joined(separator: ",")
                        SoundEffects.play(isOn ? .toggleOff : .toggleOn)
                    } label: {
                        Text(particle)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(isOn ? Color(.systemBackground) : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(isOn ? Color.primary : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                            .popOnChange(isOn, haptics: false, strength: 0.3)
                    }
                    .buttonStyle(.pressable)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(SentenceRules.drillParticles.filter { particles.contains($0) }, id: \.self) { particle in
                    if let rule = SentenceRules.rules[particle] {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(particle)
                                .font(.subheadline.weight(.bold))
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(rule.use)
                                    .font(.caption)
                                Text(rule.example)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
            .animation(.snappy(duration: 0.25), value: particlesRaw)

            startLink(title: particleCount == 0 ? "No sentences with these particles" : "Start · \(min(particleCount, 10)) questions",
                      enabled: particleCount > 0) {
                QuizView { SentenceDrill.particleQuiz(level: level, particles: particles) }
            }
        }
        .foregroundColor(.primary)
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    private func startLink<Destination: View>(title: String, enabled: Bool, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 8) {
                Image(systemName: "play.fill")
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.primary, in: Capsule())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

/// Build the sentence by dragging or tapping pieces into order.
struct WordOrderView: View {
    let level: String

    @EnvironmentObject private var learned: LearnedStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Namespace private var chipSpace

    @State private var sentences: [PracticeSentence] = []
    @State private var index = 0
    @State private var bank: [PracticeSentence.Chunk] = []
    @State private var placed: [Int] = []
    /// nil until checked.
    @State private var result: Bool?
    @State private var score = 0
    @State private var shakes: CGFloat = 0
    @State private var confettiBurst = 0
    @State private var started = false
    @State private var answerTargeted = false

    private var current: PracticeSentence? { sentences.indices.contains(index) ? sentences[index] : nil }

    private func chunk(_ id: Int) -> PracticeSentence.Chunk? { bank.first { $0.id == id } }

    var body: some View {
        Group {
            if !started {
                Color.clear
            } else if sentences.isEmpty {
                Text("No sentences for \(level) yet.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let sentence = current {
                exercise(sentence)
            } else {
                results
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .overlay {
            if !reduceMotion {
                ConfettiView(burst: confettiBurst)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle("Word order")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !started else { return }
            start()
        }
    }

    // MARK: - Exercise

    private func exercise(_ sentence: PracticeSentence) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                GrowingProgressBar(fraction: Double(index + 1) / Double(sentences.count))
                Text("Sentence \(index + 1) of \(sentences.count)")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.numericText(value: Double(index)))

                VStack(spacing: 6) {
                    Text(sentence.english)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    Text("Put the pieces in order")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                .id(sentence.id)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)))

                answerArea
                bankArea

                if let result {
                    feedback(sentence, correct: result)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                buttons(sentence)
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
    }

    private var answerArea: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(placed, id: \.self) { id in
                if let piece = chunk(id) {
                    chipLabel(piece, state: result.map { $0 ? .right : .wrong } ?? .normal)
                        .matchedGeometryEffect(id: id, in: chipSpace)
                        .onTapGesture { remove(id) }
                        .draggable(String(id)) { chipLabel(piece, state: .normal) }
                        .dropDestination(for: String.self) { items, _ in
                            return move(items, before: id)
                        }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
        .padding(12)
        .overlay {
            if placed.isEmpty {
                Text("Tap or drag pieces here")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(answerTargeted ? Color.primary.opacity(0.06) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(answerTargeted ? 0.5 : 0.25), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        )
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { items, _ in
            return add(items)
        } isTargeted: { answerTargeted = $0 }
        .modifier(ShakeEffect(shakes: shakes))
        .animation(.snappy(duration: 0.3), value: placed)
    }

    private var bankArea: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(bank) { piece in
                if placed.contains(piece.id) {
                    // Keep the gap so the other pieces don't jump around.
                    chipLabel(piece, state: .normal)
                        .hidden()
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        )
                } else {
                    chipLabel(piece, state: .normal)
                        .matchedGeometryEffect(id: piece.id, in: chipSpace)
                        .onTapGesture { add(piece.id) }
                        .draggable(String(piece.id)) { chipLabel(piece, state: .normal) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { items, _ in
            guard let id = items.first.flatMap(Int.init), placed.contains(id) else { return false }
            remove(id)
            return true
        }
        .animation(.snappy(duration: 0.3), value: placed)
    }

    private enum ChipState { case normal, right, wrong }

    private func chipLabel(_ piece: PracticeSentence.Chunk, state: ChipState) -> some View {
        let tint: Color = state == .right ? .green : state == .wrong ? .red : .primary
        return FuriganaText(text: piece.text, reading: piece.reading, font: .body)
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(tint.opacity(state == .normal ? 0.25 : 0.7), lineWidth: state == .normal ? 1 : 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10))
    }

    private func feedback(_ sentence: PracticeSentence, correct: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(correct ? Color.green : Color.red)
                Text(correct ? "Correct!" : "Not quite. The answer is:")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Spacer()
                Button {
                    Speaker.speak(sentence.reading)
                } label: {
                    Image(systemName: "speaker.wave.2")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .frame(width: 30, height: 30)
                        .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            FuriganaText(text: sentence.text, reading: sentence.reading, font: .title3)
            if let also = sentence.also, !also.isEmpty {
                Text("Also correct: " + also.joined(separator: "　"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private func buttons(_ sentence: PracticeSentence) -> some View {
        if result == nil {
            HStack(spacing: 10) {
                Button {
                    withAnimation(.snappy(duration: 0.3)) { placed = [] }
                    SoundEffects.play(.tap)
                } label: {
                    Text("Clear")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .disabled(placed.isEmpty)
                .opacity(placed.isEmpty ? 0.4 : 1)

                let ready = placed.count == bank.count
                Button {
                    check(sentence)
                } label: {
                    Text("Check")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.pressable)
                .disabled(!ready)
                .opacity(ready ? 1 : 0.4)
            }
        } else {
            Button {
                next()
            } label: {
                Text(index + 1 == sentences.count ? "See results" : "Next")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.primary, in: Capsule())
            }
            .buttonStyle(.pressable)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Results

    private var results: some View {
        let perfect = score == sentences.count
        return VStack(spacing: 20) {
            Spacer()
            Image(systemName: perfect ? "star.fill" : "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(perfect ? Color.orange : Color.primary)
                .symbolEffect(.bounce, options: .repeat(.periodic(2, delay: 0.3)), isActive: !reduceMotion)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                CountUpText(value: score, font: .system(size: 44, weight: .bold), delay: 0.3)
                Text(" / \(sentences.count)")
                    .font(.system(size: 44, weight: .bold))
            }
            .foregroundColor(.primary)
            Text(perfect ? "Perfect word order! すごい" : "correct")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer()
            VStack(spacing: 10) {
                Button {
                    withAnimation(.snappy) { start() }
                    SoundEffects.play(.press)
                } label: {
                    Text("Practice again")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.pressable)
                Button("Done") { dismiss() }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)
                    .padding(.vertical, 12)
            }
        }
        .padding()
        .padding(.bottom, 90)
    }

    // MARK: - Actions

    private func start() {
        sentences = SentenceDrill.wordOrderSet(level: level)
        index = 0
        score = 0
        started = true
        loadCurrent()
    }

    private func loadCurrent() {
        placed = []
        result = nil
        shakes = 0
        guard let sentence = current else { bank = []; return }
        let pieces = sentence.chunks
        var shuffled = pieces.shuffled()
        // Don't hand out the pieces already in the right order.
        for _ in 0..<5 where shuffled.map(\.id) == pieces.map(\.id) {
            shuffled = pieces.shuffled()
        }
        bank = shuffled
    }

    private func add(_ id: Int) {
        guard result == nil, !placed.contains(id) else { return }
        withAnimation(.snappy(duration: 0.3)) { placed.append(id) }
        SoundEffects.play(.tap)
    }

    private func remove(_ id: Int) {
        guard result == nil else { return }
        withAnimation(.snappy(duration: 0.3)) { placed.removeAll { $0 == id } }
        SoundEffects.play(.select)
    }

    private func add(_ items: [String]) -> Bool {
        guard result == nil, let id = items.first.flatMap(Int.init) else { return false }
        withAnimation(.snappy(duration: 0.3)) {
            placed.removeAll { $0 == id }
            placed.append(id)
        }
        SoundEffects.play(.tap)
        return true
    }

    private func move(_ items: [String], before target: Int) -> Bool {
        guard result == nil, let id = items.first.flatMap(Int.init), id != target else { return false }
        withAnimation(.snappy(duration: 0.3)) {
            placed.removeAll { $0 == id }
            let position = placed.firstIndex(of: target) ?? placed.count
            placed.insert(id, at: position)
        }
        SoundEffects.play(.select)
        return true
    }

    private func check(_ sentence: PracticeSentence) {
        let built = placed.compactMap { chunk($0)?.text }.joined()
        let correct = sentence.isCorrect(built)
        withAnimation(.snappy(duration: 0.3)) { result = correct }
        if correct {
            score += 1
            learned.markLearned("sentence-\(sentence.id)")
            SoundEffects.play(.correct)
        } else {
            SoundEffects.play(.wrong)
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { Speaker.speak(sentence.reading) }
    }

    private func next() {
        withAnimation(.snappy(duration: 0.4)) {
            index += 1
            loadCurrent()
        }
        if index >= sentences.count {
            if score == sentences.count {
                SoundEffects.play(.celebrate)
                if !reduceMotion { confettiBurst += 1 }
            }
        } else {
            SoundEffects.play(.swish)
        }
    }
}

#Preview {
    NavigationStack {
        SentenceBuildingView()
            .environmentObject(LearnedStore())
            .environmentObject(ReviewStore())
    }
}
