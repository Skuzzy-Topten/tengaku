import SwiftUI

/// Setup screen for conjugation drills: level, word type, forms and answer style.
struct ConjugationView: View {
    @AppStorage("conjugationLevel") private var level = "N5"
    @AppStorage("conjugationWords") private var wordsRaw = ConjugationDrill.WordSet.verbs.rawValue
    @AppStorage("conjugationVerbForms") private var verbFormsRaw = "te,nai"
    @AppStorage("conjugationAdjectiveForms") private var adjectiveFormsRaw = "adjNegative,adjPast"
    @AppStorage("conjugationTyped") private var typed = false

    private let levels = ["N5", "N4", "N3", "N2", "N1"]

    private var words: ConjugationDrill.WordSet {
        ConjugationDrill.WordSet(rawValue: wordsRaw) ?? .verbs
    }

    private var verbForms: Set<ConjugationForm> { Self.decode(verbFormsRaw) }
    private var adjectiveForms: Set<ConjugationForm> { Self.decode(adjectiveFormsRaw) }

    private var activeForms: Set<ConjugationForm> {
        switch words {
        case .verbs: return verbForms
        case .adjectives: return adjectiveForms
        case .both: return verbForms.union(adjectiveForms)
        }
    }

    private var availableCount: Int {
        ConjugationDrill.prompts(level: level, words: words, forms: activeForms).count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                settingsCard

                if words != .adjectives {
                    formsSection(title: "Verb forms", forms: ConjugationForm.verbForms, raw: $verbFormsRaw)
                        .riseIn(delay: 0.05)
                }
                if words != .verbs {
                    formsSection(title: "Adjective forms", forms: ConjugationForm.adjectiveForms, raw: $adjectiveFormsRaw)
                        .riseIn(delay: 0.1)
                }

                examplesCard
                    .riseIn(delay: 0.15)

                startButton
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Conjugation")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.snappy(duration: 0.3), value: wordsRaw)
    }

    // MARK: - Settings

    private var settingsCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Level")
                Spacer()
                Picker("Level", selection: $level) {
                    ForEach(levels, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .selectSound(on: level)
            }

            Divider()

            HStack {
                Text("Words")
                Spacer()
                Picker("Words", selection: $wordsRaw) {
                    ForEach(ConjugationDrill.WordSet.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.menu)
                .selectSound(on: wordsRaw)
            }

            Divider()

            HStack {
                Text("Answer")
                Spacer()
                Picker("Answer", selection: $typed) {
                    Text("Choose").tag(false)
                    Text("Type").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                .selectSound(on: typed)
            }
        }
        .font(.body)
        .foregroundColor(.primary)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    private func formsSection(title: String, forms: [ConjugationForm], raw: Binding<String>) -> some View {
        let selected = Self.decode(raw.wrappedValue)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button(selected.count == forms.count ? "Clear" : "All") {
                    let next: Set<ConjugationForm> = selected.count == forms.count ? [forms[0]] : Set(forms)
                    raw.wrappedValue = Self.encode(next)
                    SoundEffects.play(.select)
                }
                .font(.footnote.weight(.medium))
            }
            .foregroundColor(.primary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                ForEach(forms) { form in
                    let isOn = selected.contains(form)
                    Button {
                        var next = selected
                        if isOn {
                            // Keep at least one form selected.
                            guard next.count > 1 else { SoundEffects.play(.locked); return }
                            next.remove(form)
                        } else {
                            next.insert(form)
                        }
                        raw.wrappedValue = Self.encode(next)
                        SoundEffects.play(isOn ? .toggleOff : .toggleOn)
                    } label: {
                        VStack(spacing: 2) {
                            Text(form.title)
                                .font(.footnote.weight(.semibold))
                            Text(form.meaning)
                                .font(.caption2)
                                .opacity(0.7)
                                .lineLimit(1)
                        }
                        .foregroundStyle(isOn ? Color(.systemBackground) : Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(isOn ? Color.primary : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.2), lineWidth: 1))
                        .popOnChange(isOn, haptics: false, strength: 0.3)
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    // MARK: - Examples

    /// A quick cheat sheet for the chosen forms, using one word from each group.
    private var examplesCard: some View {
        let verbSamples: [(String, String, VerbGroup)] = [
            ("書く", "かく", .godan), ("食べる", "たべる", .ichidan), ("する", "する", .suru), ("来る", "くる", .kuru),
        ]
        let adjectiveSamples: [(String, String, AdjectiveKind)] = [
            ("高い", "たかい", .i), ("いい", "いい", .i), ("静か", "しずか", .na),
        ]
        let shownVerbForms = ConjugationForm.verbForms.filter { verbForms.contains($0) }.prefix(4)
        let shownAdjectiveForms = ConjugationForm.adjectiveForms.filter { adjectiveForms.contains($0) }.prefix(4)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Cheat sheet")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            if words != .adjectives {
                ForEach(Array(shownVerbForms)) { form in
                    exampleRow(form.title, verbSamples.compactMap { sample in
                        Conjugator.verb(written: sample.0, kana: sample.1, group: sample.2, form: form).map { "\(sample.0) → \($0.written)" }
                    })
                }
            }
            if words != .verbs {
                ForEach(Array(shownAdjectiveForms)) { form in
                    exampleRow(form.title, adjectiveSamples.compactMap { sample in
                        Conjugator.adjective(written: sample.0, kana: sample.1, kind: sample.2, form: form).map { "\(sample.0) → \($0.written)" }
                    })
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }

    private func exampleRow(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
            Text(items.joined(separator: "　"))
                .font(.footnote)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Start

    private var startButton: some View {
        let count = availableCount
        return NavigationLink {
            QuizView {
                ConjugationDrill.makeQuiz(level: level, words: words, forms: activeForms, typed: typed)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "play.fill")
                Text(count == 0 ? "No words for these settings" : "Start drill")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.primary, in: Capsule())
        }
        .buttonStyle(.pressable)
        .tapSound(.press)
        .disabled(count == 0)
        .opacity(count == 0 ? 0.4 : 1)
    }

    // MARK: - Storage

    static func decode(_ raw: String) -> Set<ConjugationForm> {
        Set(raw.split(separator: ",").compactMap { ConjugationForm(rawValue: String($0)) })
    }

    static func encode(_ forms: Set<ConjugationForm>) -> String {
        ConjugationForm.allCases.filter { forms.contains($0) }.map(\.rawValue).joined(separator: ",")
    }
}

#Preview {
    NavigationStack {
        ConjugationView()
            .environmentObject(LearnedStore())
            .environmentObject(ReviewStore())
    }
}
