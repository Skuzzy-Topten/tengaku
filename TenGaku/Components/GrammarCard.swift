import SwiftUI

struct GrammarCard: View {
    let item: GrammarItem
    let level: String
    var showsLevel: Bool = false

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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    filledChip(item.category)
                    if showsLevel {
                        borderChip(level)
                    }
                }

                Spacer()

                HStack(spacing: 8) {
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
                            .background(
                                isLearned ? Color.primary : Color.clear,
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(item.pattern)
                .font(.title3.weight(.semibold))
                .foregroundColor(.primary)

            Text(item.romaji)
                .font(.footnote)
                .italic()
                .foregroundColor(.secondary)

            Text(item.meaning)
                .font(.body)
                .foregroundColor(.primary)

            Text(item.structure)
                .font(.caption)
                .foregroundColor(.secondary)

            Text(item.explanation)
                .font(.subheadline)
                .foregroundColor(.primary)

            if let example = item.examples.first {
                VStack(alignment: .leading, spacing: 2) {
                    Text(example.kanji)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                    Text(example.english)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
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
            .overlay(
                Circle()
                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
            )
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
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
            )
    }
}

#Preview {
    GrammarCard(
        item: GrammarItem(
            pattern: "〜は〜です",
            romaji: "~ wa ~ desu",
            meaning: "A is B (topic-comment statement)",
            structure: "Noun + は + Noun + です",
            category: "sentence pattern",
            explanation: "The basic Japanese sentence. は marks the topic and です is the polite copula.",
            examples: [
                GrammarExample(
                    kanji: "私は学生です。",
                    hiragana: "わたしはがくせいです。",
                    romaji: "Watashi wa gakusei desu.",
                    english: "I am a student."
                )
            ]
        ),
        level: "N5"
    )
    .environmentObject(GrammarBookmarkStore())
    .environmentObject(LearnedStore())
    .padding()
}
