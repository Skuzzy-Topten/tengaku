import SwiftUI

/// "Learned in N5 · 120 of 545" with a bar, shown in the filter card of the
/// Vocabulary, Grammar and Kanji tabs. Updates live as items are marked learned.
struct LevelProgressRow: View {
    let level: String
    let learned: Int
    let total: Int

    private var fraction: Double { total > 0 ? Double(learned) / Double(total) : 0 }
    private var done: Bool { total > 0 && learned >= total }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Learned in \(level)")
                    .font(.body)
                    .foregroundColor(.primary)
                Spacer()
                if done {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                }
                Text("\(learned) of \(total)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(.secondary)
                    .contentTransition(.numericText(value: Double(learned)))
                Text("\(Int((fraction * 100).rounded()))%")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundColor(.primary)
                    .frame(minWidth: 40, alignment: .trailing)
                    .contentTransition(.numericText(value: fraction))
            }
            GrowingProgressBar(fraction: fraction)
        }
        .animation(.snappy(duration: 0.3), value: learned)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Learned in \(level): \(learned) of \(total)")
    }
}
