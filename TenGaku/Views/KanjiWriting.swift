import SwiftUI

/// Progress through one writing attempt, owned by whichever screen shows the pad.
struct WritingProgress {
    /// Strokes drawn correctly so far.
    var completed = 0
    /// Misses on the current stroke; resets when a stroke is accepted.
    var misses = 0
    /// Misses across the whole attempt.
    var totalMisses = 0
    /// Strokes where the hint had to be shown.
    var hintsUsed = 0
}

/// Trace-to-learn writing practice. The user draws each stroke in order;
/// a stroke is accepted when its shape, position, and direction roughly match
/// the KanjiVG stroke. After two misses on the same stroke, a hint is shown.
struct KanjiWritingView: View {
    let kanji: Character
    /// Prefix for the learned-item id, so kana practice doesn't count toward kanji goals.
    let learnedPrefix: String

    @EnvironmentObject private var learned: LearnedStore

    private let strokes: [KanjiStrokeData]

    @State private var progress = WritingProgress()
    @State private var showGuide = true

    init?(kanji: Character, learnedPrefix: String = "kanji") {
        guard let strokes = KanjiVGLoader.strokes(for: kanji), !strokes.isEmpty else {
            return nil
        }
        self.kanji = kanji
        self.learnedPrefix = learnedPrefix
        self.strokes = strokes
    }

    private var isFinished: Bool { progress.completed >= strokes.count }
    private var learnedID: String { "\(learnedPrefix)-\(String(kanji))" }

    var body: some View {
        VStack(spacing: 20) {
            statusText

            KanjiWritingPad(strokes: strokes, progress: $progress, showGuide: showGuide)
                .frame(maxWidth: 340)

            if isFinished {
                finishedActions
            } else {
                Text(progress.misses >= KanjiWritingPad.hintAfter
                     ? "Follow the red stroke from the dot."
                     : "Draw the next stroke in order.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Write \(String(kanji))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showGuide.toggle()
                } label: {
                    Image(systemName: showGuide ? "eye" : "eye.slash")
                }

                Button {
                    reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
            }
        }
    }

    // MARK: - Subviews

    private var statusText: some View {
        VStack(spacing: 4) {
            Text(isFinished ? "Complete" : "Stroke \(progress.completed + 1) of \(strokes.count)")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)

            Text("\(progress.totalMisses) \(progress.totalMisses == 1 ? "mistake" : "mistakes")")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var finishedActions: some View {
        let alreadyLearned = learned.isLearned(learnedID)

        return HStack(spacing: 10) {
            Button {
                reset()
            } label: {
                Text("Again")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay(Capsule().stroke(Color.primary.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    learned.markLearned(learnedID)
                }
            } label: {
                Text(alreadyLearned ? "Learned" : "Mark learned")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.primary.opacity(alreadyLearned ? 0.4 : 1), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(alreadyLearned)
        }
        .frame(maxWidth: 340)
    }

    private func reset() {
        withAnimation(.easeOut(duration: 0.2)) {
            progress = WritingProgress()
        }
    }
}

/// The drawing canvas and stroke matching, shared by writing practice and
/// writing questions in quizzes.
struct KanjiWritingPad: View {
    let strokes: [KanjiStrokeData]
    @Binding var progress: WritingProgress
    /// Shows the whole character faintly underneath as a tracing guide.
    var showGuide = true
    /// Draws every stroke, e.g. to show the answer after giving up.
    var revealed = false

    /// Misses on one stroke before its hint is shown.
    static let hintAfter = 2

    private let targets: [[CGPoint]]

    @State private var currentLine: [CGPoint] = []
    @State private var failedLine: [CGPoint] = []

    /// Points sampled along each stroke for comparison.
    nonisolated private static let sampleCount = 8
    /// Max average distance (in 109-unit KanjiVG space) for a stroke to pass.
    nonisolated private static let tolerance: CGFloat = 14
    /// Max distance allowed at the start and end points.
    nonisolated private static let endpointTolerance: CGFloat = 22

    init(strokes: [KanjiStrokeData], progress: Binding<WritingProgress>, showGuide: Bool = true, revealed: Bool = false) {
        self.strokes = strokes
        self._progress = progress
        self.showGuide = showGuide
        self.revealed = revealed
        self.targets = strokes.map { Self.samples(of: $0) }
    }

    private var isFinished: Bool { revealed || progress.completed >= strokes.count }
    private var showHint: Bool { progress.misses >= Self.hintAfter && !isFinished }
    private var drawnCount: Int { revealed ? strokes.count : min(progress.completed, strokes.count) }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let scale = side / KanjiVGLoader.canvas
            let width = max(side * 0.04, 4)

            ZStack {
                gridLines(side: side)

                if showGuide {
                    ForEach(strokes.indices, id: \.self) { i in
                        KanjiStrokeShape(path: strokes[i].path)
                            .stroke(
                                Color.primary.opacity(0.1),
                                style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                            )
                    }
                }

                ForEach(0..<drawnCount, id: \.self) { i in
                    KanjiStrokeShape(path: strokes[i].path)
                        .stroke(
                            Color.primary,
                            style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                        )
                }

                if showHint {
                    KanjiStrokeShape(path: strokes[progress.completed].path)
                        .stroke(
                            Color.red.opacity(0.4),
                            style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                        )

                    Circle()
                        .fill(Color.red)
                        .frame(width: 10, height: 10)
                        .position(
                            x: strokes[progress.completed].start.x * scale,
                            y: strokes[progress.completed].start.y * scale
                        )
                }

                linePath(failedLine)
                    .stroke(
                        Color.red,
                        style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                    )

                linePath(currentLine)
                    .stroke(
                        Color.primary.opacity(0.7),
                        style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                    )
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !isFinished else { return }
                        currentLine.append(value.location)
                    }
                    .onEnded { _ in
                        evaluate(scale: scale)
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
        // Only buzz when progress moves forward, not when a reset sets it back to 0.
        .sensoryFeedback(.success, trigger: progress.completed) { old, new in new > old }
        .sensoryFeedback(.error, trigger: progress.totalMisses) { old, new in new > old }
    }

    private func gridLines(side: CGFloat) -> some View {
        Path { p in
            p.move(to: CGPoint(x: side / 2, y: 0))
            p.addLine(to: CGPoint(x: side / 2, y: side))
            p.move(to: CGPoint(x: 0, y: side / 2))
            p.addLine(to: CGPoint(x: side, y: side / 2))
        }
        .stroke(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
    }

    private func linePath(_ points: [CGPoint]) -> Path {
        Path { p in
            guard let first = points.first else { return }
            p.move(to: first)
            for point in points.dropFirst() {
                p.addLine(to: point)
            }
        }
    }

    // MARK: - Matching

    private func evaluate(scale: CGFloat) {
        let drawn = currentLine.map { CGPoint(x: $0.x / scale, y: $0.y / scale) }
        currentLine = []
        guard !isFinished, drawn.count > 1, scale > 0 else { return }

        if matches(drawn, target: targets[progress.completed]) {
            withAnimation(.easeOut(duration: 0.15)) {
                progress.completed += 1
            }
            progress.misses = 0
        } else {
            progress.misses += 1
            progress.totalMisses += 1
            if progress.misses == Self.hintAfter {
                progress.hintsUsed += 1
            }
            failedLine = drawn.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.easeOut(duration: 0.25)) { failedLine = [] }
            }
        }
    }

    private func matches(_ drawn: [CGPoint], target: [CGPoint]) -> Bool {
        let user = Self.resample(drawn, count: Self.sampleCount)
        guard user.count == target.count, let uStart = user.first, let uEnd = user.last,
              let tStart = target.first, let tEnd = target.last else { return false }

        // Start and end must line up, which also rejects strokes drawn backwards.
        guard Self.distance(uStart, tStart) < Self.endpointTolerance,
              Self.distance(uEnd, tEnd) < Self.endpointTolerance else { return false }

        let average = zip(user, target).map(Self.distance).reduce(0, +) / CGFloat(user.count)
        return average < Self.tolerance
    }

    // MARK: - Geometry helpers

    /// Evenly spaced points along a KanjiVG stroke.
    nonisolated private static func samples(of stroke: KanjiStrokeData) -> [CGPoint] {
        (0..<sampleCount).map { i in
            let fraction = CGFloat(i) / CGFloat(sampleCount - 1)
            guard fraction > 0 else { return stroke.start }
            return stroke.path.trimmedPath(from: 0, to: fraction).currentPoint ?? stroke.start
        }
    }

    /// Resamples a freehand line into `count` points evenly spaced by length.
    nonisolated private static func resample(_ points: [CGPoint], count: Int) -> [CGPoint] {
        guard let first = points.first else { return [] }
        guard points.count > 1 else { return Array(repeating: first, count: count) }

        var cumulative: [CGFloat] = [0]
        for i in 1..<points.count {
            cumulative.append(cumulative[i - 1] + distance(points[i - 1], points[i]))
        }
        let total = cumulative[cumulative.count - 1]
        guard total > 0 else { return Array(repeating: first, count: count) }

        var result: [CGPoint] = []
        var j = 1
        for k in 0..<count {
            let target = total * CGFloat(k) / CGFloat(count - 1)
            while j < points.count - 1 && cumulative[j] < target { j += 1 }
            let segment = cumulative[j] - cumulative[j - 1]
            let t = segment > 0 ? (target - cumulative[j - 1]) / segment : 0
            let a = points[j - 1], b = points[j]
            result.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
        }
        return result
    }

    nonisolated private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
