import SwiftUI

struct KanjiCard: View {
    let item: KanjiItem
    let level: String
    var showsLevel: Bool = false

    @EnvironmentObject private var bookmarks: KanjiBookmarkStore
    @EnvironmentObject private var learned: LearnedStore

    private var character: BookmarkedKanji {
        BookmarkedKanji(level: level, item: item)
    }

    private var isBookmarked: Bool {
        bookmarks.isBookmarked(character)
    }

    private var learnedID: String {
        "kanji-\(item.id)"
    }

    private var isLearned: Bool {
        learned.isLearned(learnedID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    filledChip("\(item.strokes) strokes")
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
                            bookmarks.toggle(character)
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

            HStack(alignment: .top, spacing: 14) {
                Text(item.kanji)
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundColor(.primary)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.meaning.joined(separator: ", "))
                        .font(.body)
                        .foregroundColor(.primary)

                    if !item.onyomi.isEmpty {
                        readingLine(label: "On", values: item.onyomi)
                    }
                    if !item.kunyomi.isEmpty {
                        readingLine(label: "Kun", values: item.kunyomi)
                    }
                }

                Spacer()
            }

            if let example = item.examples.first {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(example.word) · \(example.hiragana)")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                    Text(example.english)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func readingLine(label: String, values: [String]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
            Text(values.joined(separator: "、"))
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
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
    KanjiCard(
        item: KanjiItem(
            kanji: "日",
            meaning: ["day", "sun"],
            onyomi: ["ニチ", "ジツ"],
            kunyomi: ["ひ", "か"],
            strokes: 4,
            examples: [
                KanjiExample(word: "今日", hiragana: "きょう", romaji: "kyou", english: "today")
            ]
        ),
        level: "N5"
    )
    .environmentObject(KanjiBookmarkStore())
    .environmentObject(LearnedStore())
    .padding()
}
