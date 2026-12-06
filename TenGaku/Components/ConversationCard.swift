import SwiftUI

struct ConversationCard: View {
    let item: ConversationItem
    let level: String
    /// What's needed to open this conversation, or nil when it's unlocked.
    var lockHint: String? = nil

    @EnvironmentObject private var learned: LearnedStore

    private var isLocked: Bool { lockHint != nil }

    private var learnedID: String {
        "conversation-\(item.id)"
    }

    private var isLearned: Bool {
        learned.isLearned(learnedID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                filledChip(item.situation)

                Spacer()

                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                        .frame(width: 32, height: 32)
                        .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Button {
                        withAnimation(.snappy(duration: 0.25)) {
                            learned.toggle(learnedID)
                            SoundEffects.play(learned.isLearned(learnedID) ? .learned : .tap)
                        }
                    } label: {
                        LearnedCheckIcon(isLearned: isLearned)
                    }
                    .buttonStyle(.plain)
                    .transition(.scale.combined(with: .opacity))
                }
            }

            Group {
                Text(item.title)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.primary)

                if let titleJapanese = item.titleJapanese {
                    Text(titleJapanese)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if let first = item.lines.first {
                    Text("“\(first.kanji)”")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        // Keep the dialogue a surprise until it opens.
                        .blur(radius: isLocked ? 4 : 0)
                }
            }
            .opacity(isLocked ? 0.5 : 1)

            if let lockHint {
                HStack(spacing: 6) {
                    Image(systemName: "lock")
                    Text(lockHint)
                }
                .font(.caption.weight(.medium))
                .foregroundColor(.primary)
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.and.bubble.right")
                    Text("\(item.lines.count) lines · \(item.speakers.joined(separator: " & "))")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .animation(.bouncy(duration: 0.45), value: isLocked)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(isLocked ? 0.12 : 0.2), style: StrokeStyle(lineWidth: 1, dash: isLocked ? [4, 3] : []))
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
}
