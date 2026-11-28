import SwiftUI

struct KanjiDetailView: View {
    let item: KanjiItem
    let level: String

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
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroSection

                if let character = item.kanji.first,
                   let strokeView = KanjiStrokeView(kanji: character) {
                    strokeOrderSection(strokeView)
                }

                infoSection

                if !item.examples.isEmpty {
                    examplesSection
                }

                ReportMistakeButton(item: item.kanji, level: level, kind: "Kanji")
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle(item.kanji)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heroSection: some View {
        VStack(spacing: 12) {
            Text(item.kanji)
                .font(.system(size: 120, weight: .semibold))
                .foregroundColor(.primary)

            Text(item.meaning.joined(separator: ", "))
                .font(.title3)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                filledChip("\(item.strokes) strokes")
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
                    .background(isLearned ? Color.primary : Color.clear, in: Circle())
                    .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func strokeOrderSection(_ strokeView: KanjiStrokeView) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stroke order")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            strokeView

            if let character = item.kanji.first {
                NavigationLink {
                    KanjiWritingView(kanji: character)
                } label: {
                    Text("Practice writing")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Readings")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            if !item.onyomi.isEmpty {
                readingLine(label: "On", values: item.onyomi)
            }
            if !item.kunyomi.isEmpty {
                readingLine(label: "Kun", values: item.kunyomi)
            }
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
                        FuriganaText(text: example.word, reading: example.hiragana)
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

    private func readingLine(label: String, values: [String]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .frame(width: 28, alignment: .leading)
            Text(values.joined(separator: "、"))
                .font(.body)
                .foregroundColor(.primary)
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
        KanjiDetailView(
            item: KanjiItem(
                kanji: "日",
                meaning: ["day", "sun"],
                onyomi: ["ニチ", "ジツ"],
                kunyomi: ["ひ", "か"],
                strokes: 4,
                examples: [
                    KanjiExample(word: "今日", hiragana: "きょう", romaji: "kyou", english: "today"),
                    KanjiExample(word: "日本", hiragana: "にほん", romaji: "nihon", english: "Japan")
                ]
            ),
            level: "N5"
        )
        .environmentObject(KanjiBookmarkStore())
        .environmentObject(LearnedStore())
    }
}
