import SwiftUI

struct VocabularyDetailView: View {
    let item: VocabularyItem
    let level: String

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
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroSection
                detailSection
                ReportMistakeButton(item: item.kanji.map { "\($0)（\(item.hiragana)）" } ?? item.hiragana, level: level, kind: "Vocabulary")
            }
            .padding()
            .padding(.bottom, 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle(item.kanji ?? item.hiragana)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heroSection: some View {
        VStack(spacing: 10) {
            Text(item.kanji ?? item.hiragana)
                .font(.system(size: 56, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            if item.kanji != nil {
                Text(item.hiragana)
                    .font(.title3)
                    .foregroundColor(.secondary)
            }

            Text(item.romaji)
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                filledChip(item.type)
                borderChip(level)
                borderChip(item.tier.capitalized)
            }

            actionRow
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                Speaker.speak(item.hiragana)
            } label: {
                circleIcon("icon-voice", tint: .secondary)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    bookmarks.toggle(word)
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

    private var detailSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Meaning")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text(item.english)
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
        VocabularyDetailView(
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
    }
}
