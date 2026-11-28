import SwiftUI

/// Japanese text with readings shown above each kanji run, e.g. 音楽 with
/// おんがく above it. Readings come from lining the text up against its
/// all-hiragana version; if they can't be lined up, the plain text is shown
/// with the hiragana underneath instead.
struct FuriganaText: View {
    let text: String
    let reading: String
    var font: Font = .subheadline
    var rubyFont: Font = .caption2

    @AppStorage("showFurigana") private var showFurigana = true

    var body: some View {
        if let segments = Furigana.segments(text: text, reading: reading) {
            FlowLayout {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    VStack(spacing: 0) {
                        // Reserves the reading's line height (but not its width)
                        // so lines don't jump when furigana is toggled.
                        Text(" ")
                            .font(rubyFont)
                            .hidden()
                        Text(segment.base)
                            .font(font)
                            .foregroundColor(.primary)
                            .fixedSize()
                    }
                    // The reading is limited to its kanji's width and shrinks to
                    // fit, so べんきょう over 勉強 doesn't push the sentence apart.
                    .overlay(alignment: .top) {
                        if showFurigana, let ruby = segment.ruby {
                            Text(ruby)
                                .font(rubyFont)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                        }
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(text)
                    .font(font)
                    .foregroundColor(.primary)
                if showFurigana && text != reading {
                    Text(reading)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

/// Lines up mixed kanji/kana text with its reading.
nonisolated enum Furigana {
    struct Segment {
        let base: String
        /// Reading for a kanji run; nil for kana and punctuation.
        let ruby: String?
    }

    /// Splits `text` into display segments. Kanji runs get their reading; kana
    /// and punctuation are split per character so lines can wrap anywhere.
    /// Returns nil when the text and reading don't line up.
    static func segments(text: String, reading: String) -> [Segment]? {
        let runs = splitRuns(Array(text.filter { !$0.isWhitespace }))
        let target = Array(reading.filter { !$0.isWhitespace }).map(toHiragana)
        guard runs.contains(where: \.isKanji) else { return nil }
        guard let readings = match(runs, 0, target, 0) else { return nil }

        var result: [Segment] = []
        var next = 0
        for run in runs {
            if run.isKanji {
                result.append(Segment(base: String(run.chars), ruby: readings[next]))
                next += 1
            } else {
                result += run.chars.map { Segment(base: String($0), ruby: nil) }
            }
        }
        return result
    }

    private struct Run {
        var chars: [Character]
        let isKanji: Bool
    }

    private static func splitRuns(_ chars: [Character]) -> [Run] {
        var runs: [Run] = []
        for char in chars {
            let kanji = isKanji(char)
            if let last = runs.last, last.isKanji == kanji {
                runs[runs.count - 1].chars.append(char)
            } else {
                runs.append(Run(chars: [char], isKanji: kanji))
            }
        }
        return runs
    }

    /// Kana and punctuation must match the reading exactly; each kanji run takes
    /// one or more reading characters. Tries short readings first and backtracks.
    private static func match(_ runs: [Run], _ r: Int, _ target: [Character], _ p: Int) -> [String]? {
        if r == runs.count { return p == target.count ? [] : nil }
        let run = runs[r]

        if !run.isKanji {
            let literal = run.chars.map(toHiragana)
            guard p + literal.count <= target.count,
                  Array(target[p..<p + literal.count]) == literal else { return nil }
            return match(runs, r + 1, target, p + literal.count)
        }

        let remaining = target.count - p
        guard remaining > 0 else { return nil }
        for length in 1...remaining {
            if let rest = match(runs, r + 1, target, p + length) {
                return [String(target[p..<p + length])] + rest
            }
        }
        return nil
    }

    private static func isKanji(_ char: Character) -> Bool {
        guard let value = char.unicodeScalars.first?.value else { return false }
        return (0x4E00...0x9FFF).contains(value)   // CJK ideographs
            || (0x3400...0x4DBF).contains(value)   // extension A
            || value == 0x3005                     // 々 repeat mark
            || value == 0x30F6                     // ヶ as in 一ヶ月
    }

    /// Katakana → hiragana, so katakana words match a hiragana reading.
    private static func toHiragana(_ char: Character) -> Character {
        guard let scalar = char.unicodeScalars.first,
              char.unicodeScalars.count == 1,
              (0x30A1...0x30F6).contains(scalar.value),
              scalar.value != 0x30F6,
              let shifted = Unicode.Scalar(scalar.value - 0x60) else { return char }
        return Character(shifted)
    }
}

/// Places children left to right, wrapping onto new lines, bottom-aligned
/// within each line so text baselines stay level.
struct FlowLayout: Layout {
    var spacing: CGFloat = 0
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = lines.map(\.width).max() ?? 0
        let height = lines.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in line.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + line.height - size.height),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct Line {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width maxWidth: CGFloat, subviews: Subviews) -> [Line] {
        var lines: [Line] = []
        var line = Line()

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = line.indices.isEmpty ? size.width : line.width + spacing + size.width
            if needed > maxWidth && !line.indices.isEmpty {
                lines.append(line)
                line = Line()
            }
            line.width = line.indices.isEmpty ? size.width : line.width + spacing + size.width
            line.height = max(line.height, size.height)
            line.indices.append(index)
        }
        if !line.indices.isEmpty { lines.append(line) }
        return lines
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 16) {
        FuriganaText(text: "音楽を聞きながら勉強します。", reading: "おんがくをききながらべんきょうします。")
        FuriganaText(text: "日本へ行ったことがあります。", reading: "にほんへいったことがあります。")
        FuriganaText(text: "コーヒーを飲みます。", reading: "こーひーをのみます。")
    }
    .padding()
}
