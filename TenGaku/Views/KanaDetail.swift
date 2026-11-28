import SwiftUI

/// One kana with its sound, stroke order, and writing practice. Combinations
/// like きゃ show each character separately, since they're written as two.
struct KanaDetailView: View {
    let character: KanaCharacter

    private var parts: [Character] { Array(character.kana) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                hero

                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    if let strokeView = KanjiStrokeView(kanji: part) {
                        strokeSection(part, strokeView: strokeView)
                    }
                }

                if !parts.contains(where: { KanjiVGLoader.strokes(for: $0) != nil }) {
                    Text("Stroke order isn't available for this character yet.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle(character.kana)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { Speaker.speak(character.kana) }
    }

    private var hero: some View {
        VStack(spacing: 8) {
            Text(character.kana)
                .font(.system(size: 110, weight: .medium))
                .foregroundColor(.primary)

            Text(character.romaji)
                .font(.title3)
                .foregroundColor(.secondary)

            Button {
                Speaker.speak(character.kana)
            } label: {
                HStack(spacing: 6) {
                    Image("icon-voice")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 14, height: 14)
                    Text("Listen")
                        .font(.subheadline.weight(.medium))
                }
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    private func strokeSection(_ part: Character, strokeView: KanjiStrokeView) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(parts.count > 1 ? "Stroke order · \(String(part))" : "Stroke order")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            strokeView
                .frame(maxWidth: .infinity)

            NavigationLink {
                KanjiWritingView(kanji: part, learnedPrefix: "kana")
            } label: {
                Text(parts.count > 1 ? "Practice writing \(String(part))" : "Practice writing")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.primary, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }
}

#Preview {
    NavigationStack {
        KanaDetailView(character: KanaCharacter(kana: "あ", romaji: "a"))
            .environmentObject(LearnedStore())
    }
}
