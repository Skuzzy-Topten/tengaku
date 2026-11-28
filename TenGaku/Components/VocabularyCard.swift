import SwiftUI

struct VocabularyCard: View {
    let item: VocabularyItem
    let level: String
    var showsLevelDifficulty: Bool = false

    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var learned: LearnedStore

    private var word: BookmarkedWord {
        BookmarkedWord(level: level, item: item)
    }

    private var isBookmarked: Bool {
        bookmarks.isBookmarked(word)
    }

    private var learnedID: String {
        "vocab-\(item.id)"
    }

    private var isLearned: Bool {
        learned.isLearned(learnedID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    filledChip(item.type)
                    if showsLevelDifficulty {
                        borderChip(level)
                        borderChip(item.tier.capitalized)
                    }
                }

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        Speaker.speak(item.hiragana)
                    } label: {
                        Image("icon-voice")
                            .renderingMode(.template)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 16, height: 16)
                            .foregroundStyle(Color.secondary)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Circle()
                                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.snappy(duration: 0.25)) {
                            bookmarks.toggle(word)
                        }
                    } label: {
                        Image("icon-bookmark")
                            .renderingMode(.template)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 16, height: 16)
                            .foregroundStyle(isBookmarked ? Color.primary : Color.secondary)
                            .scaleEffect(isBookmarked ? 1.15 : 1.0)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Circle()
                                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                            )
                            .contentShape(Circle())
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

            Text(item.kanji ?? item.hiragana)
                .font(.title2.weight(.semibold))
                .foregroundColor(.primary)

            if item.kanji != nil {
                Text(item.hiragana)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Text(item.romaji)
                .font(.footnote)
                .italic()
                .foregroundColor(.secondary)

            Text(item.english)
                .font(.body)
                .foregroundColor(.primary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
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
    VocabularyCard(
        item: VocabularyItem(
            kanji: "食べる",
            hiragana: "たべる",
            romaji: "taberu",
            english: "to eat",
            type: "verb",
            tier: "basic"
        ),
        level: "N5"
    )
    .environmentObject(BookmarkStore())
    .environmentObject(LearnedStore())
    .padding()
}
