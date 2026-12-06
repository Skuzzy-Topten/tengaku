import SwiftUI

/// Hiragana and katakana charts. Tap a cell for its sound, stroke order, and
/// writing practice; Study drills the current section.
struct KanaView: View {
    @AppStorage("selectedKanaScript") private var script: KanaData.Script = .hiragana
    @State private var section: KanaData.Section = .basic
    @State private var showRomaji = true

    private var rows: [[KanaCharacter?]] { KanaData.rows(script, section) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Script", selection: $script) {
                    ForEach(KanaData.Script.allCases) { script in
                        Text(script.rawValue).tag(script)
                    }
                }
                .pickerStyle(.segmented)
                .selectSound(on: script)

                Picker("Section", selection: $section) {
                    ForEach(KanaData.Section.allCases) { section in
                        Text(section.rawValue).tag(section)
                    }
                }
                .pickerStyle(.segmented)
                .selectSound(on: section)

                NavigationLink {
                    QuizView { QuizBuilder.makeKanaQuiz(from: KanaData.characters(script, section)) }
                } label: {
                    HStack(spacing: 8) {
                        Image("icon-play")
                            .renderingMode(.template)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 14, height: 14)
                        Text("Study \(script.rawValue.lowercased()) · \(section.rawValue.lowercased())")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.pressable)
                .tapSound(.press)

                HStack {
                    Text("Tap a character for sound and strokes")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Spacer()
                    Toggle("Romaji", isOn: $showRomaji)
                        .toggleSound(showRomaji)
                        .font(.footnote)
                        .fixedSize()
                        .tint(.primary)
                }

                chart
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("Kana")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var chart: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: section.columns)

        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(rows.joined().enumerated()), id: \.offset) { _, cell in
                if let cell {
                    kanaCell(cell)
                } else {
                    Color.clear.frame(height: 64)
                }
            }
        }
    }

    private func kanaCell(_ character: KanaCharacter) -> some View {
        NavigationLink {
            KanaDetailView(character: character)
        } label: {
            VStack(spacing: 2) {
                Text(character.kana)
                    .font(.system(size: section == .combo ? 26 : 30, weight: .medium))
                    .foregroundColor(.primary)
                if showRomaji {
                    Text(character.romaji)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(0.15), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

#Preview {
    NavigationStack {
        KanaView()
            .environmentObject(LearnedStore())
            .environmentObject(ReviewStore())
    }
}
