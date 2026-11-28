import SwiftUI

struct GrammarDetailView: View {
    let item: GrammarItem
    let level: String

    @EnvironmentObject private var bookmarks: GrammarBookmarkStore
    @EnvironmentObject private var learned: LearnedStore

    private var point: BookmarkedGrammar {
        BookmarkedGrammar(level: level, item: item)
    }

    private var isBookmarked: Bool {
        bookmarks.isBookmarked(point)
    }

    private var learnedID: String {
        "grammar-\(item.id)"
    }

    private var isLearned: Bool {
        learned.isLearned(learnedID)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroSection
                structureSection
                explanationSection

                if !item.examples.isEmpty {
                    examplesSection
                }

                ReportMistakeButton(item: item.pattern, level: level, kind: "Grammar")
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle(item.pattern)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heroSection: some View {
        VStack(spacing: 10) {
            Text(item.pattern)
                .font(.system(size: 32, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            Text(item.romaji)
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)

            Text(item.meaning)
                .font(.title3)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                filledChip(item.category)
                borderChip(level)
            }

            actionRow
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            if let example = item.examples.first {
                Button {
                    Speaker.speak(example.hiragana)
                } label: {
                    circleIcon("icon-voice", tint: .secondary)
                }
                .buttonStyle(.plain)
            }

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    bookmarks.toggle(point)
                }
            } label: {
                circleIcon("icon-bookmark", tint: isBookmarked ? .primary : .secondary)
                    .scaleEffect(isBookmarked ? 1.15 : 1.0)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    learned.toggle(learnedID)
                }
            } label: {
                Image("icon-check")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                    .foregroundStyle(isLearned ? Color(.systemBackground) : Color.secondary)
                    .frame(width: 32, height: 32)
                    .background(isLearned ? Color.primary : Color.clear, in: Circle())
                    .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var structureSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Structure")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text(item.structure)
                .font(.body)
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var explanationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Explanation")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text(item.explanation)
                .font(.body)
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var examplesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Examples")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            ForEach(Array(item.examples.enumerated()), id: \.offset) { _, example in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        FuriganaText(text: example.kanji, reading: example.hiragana)
                        Text(example.english)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button {
                        Speaker.speak(example.hiragana)
                    } label: {
                        circleIcon("icon-voice", tint: .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func circleIcon(_ name: String, tint: Color) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 16, height: 16)
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
            .contentShape(Circle())
    }

    private func filledChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.08), in: Capsule())
    }

    private func borderChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .overlay(Capsule().stroke(Color.primary.opacity(0.2), lineWidth: 1))
    }
}

#Preview {
    NavigationStack {
        GrammarDetailView(
            item: GrammarItem(
                pattern: "〜たことがある",
                romaji: "~ ta koto ga aru",
                meaning: "have done before (past experience)",
                structure: "Verb (plain past) + ことがある",
                category: "experience",
                explanation: "Expresses that you have had the experience of doing something at least once.",
                examples: [
                    GrammarExample(
                        kanji: "日本へ行ったことがあります。",
                        hiragana: "にほんへいったことがあります。",
                        romaji: "Nihon e itta koto ga arimasu.",
                        english: "I have been to Japan."
                    )
                ]
            ),
            level: "N4"
        )
        .environmentObject(GrammarBookmarkStore())
        .environmentObject(LearnedStore())
    }
}
