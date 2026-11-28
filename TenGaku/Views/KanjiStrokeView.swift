import SwiftUI

/// Animated stroke-order diagram for a single kanji, driven by KanjiVG data.
///
/// Strokes are drawn sequentially with a moving start dot, mimicking the
/// stroke-order animation in dictionary apps. Renders nothing if no SVG is
/// bundled for the character.
struct KanjiStrokeView: View {
    let kanji: Character

    private let strokes: [KanjiStrokeData]

    @State private var progress: Double = 0
    @State private var isPlaying = false

    private let perStroke: Double = 0.6
    private let tick: Double = 1.0 / 60.0

    init?(kanji: Character) {
        guard let strokes = KanjiVGLoader.strokes(for: kanji), !strokes.isEmpty else {
            return nil
        }
        self.kanji = kanji
        self.strokes = strokes
    }

    private var strokeCount: Int { strokes.count }

    var body: some View {
        VStack(spacing: 12) {
            diagram
                .frame(width: 200, height: 200)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                .overlay(alignment: .bottomTrailing) {
                    Text("\(strokeCount) strokes")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(6)
                }

            Button {
                replay()
            } label: {
                HStack(spacing: 8) {
                    Image("icon-play")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 12, height: 12)
                    Text(isPlaying ? "Playing…" : "Replay")
                }
                .font(.footnote.weight(.medium))
                .foregroundColor(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .overlay(Capsule().stroke(Color.primary.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(isPlaying)
        }
        .frame(maxWidth: .infinity)
        // Ticks only while playing; SwiftUI cancels the loop when playback
        // stops or the screen goes away.
        .task(id: isPlaying) {
            while isPlaying && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(tick))
                advance()
            }
        }
        .onAppear { replay() }
    }

    private var diagram: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                // Faint guide of the full character underneath.
                ForEach(strokes.indices, id: \.self) { i in
                    KanjiStrokeShape(path: strokes[i].path)
                        .stroke(
                            Color.primary.opacity(0.12),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                        )
                }

                // Drawn strokes, revealed sequentially.
                ForEach(strokes.indices, id: \.self) { i in
                    KanjiStrokeShape(path: strokes[i].path)
                        .trim(from: 0, to: trim(for: i))
                        .stroke(
                            Color.primary,
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                        )
                }

                // Start dot on the stroke currently being drawn.
                if let active = activeStroke {
                    let s = side / KanjiVGLoader.canvas
                    Circle()
                        .fill(Color.red)
                        .frame(width: 7, height: 7)
                        .position(
                            x: strokes[active].start.x * s,
                            y: strokes[active].start.y * s
                        )
                }
            }
            .frame(width: side, height: side)
        }
    }

    private func trim(for index: Int) -> CGFloat {
        CGFloat(min(max(progress - Double(index), 0), 1))
    }

    private var activeStroke: Int? {
        guard isPlaying else { return nil }
        let i = Int(progress)
        return i < strokeCount ? i : nil
    }

    private func advance() {
        guard isPlaying else { return }
        progress += tick / perStroke
        if progress >= Double(strokeCount) {
            progress = Double(strokeCount)
            isPlaying = false
        }
    }

    private func replay() {
        progress = 0
        isPlaying = true
    }
}

/// Wraps a KanjiVG path (in 109×109 space) as a Shape, scaling to fit its rect.
struct KanjiStrokeShape: Shape {
    let path: Path

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / KanjiVGLoader.canvas
        return path.applying(CGAffineTransform(scaleX: scale, y: scale))
    }
}
