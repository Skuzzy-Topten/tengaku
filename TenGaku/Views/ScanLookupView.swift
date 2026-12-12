import SwiftUI
import VisionKit

/// Point the camera at Japanese text (a menu, a sign, a label), tap a line,
/// and it's split into words you can look up one by one. Everything runs on the phone.
struct ScanLookupView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var line: String?
    @State private var segments: [TextSegment] = []
    @State private var selected: TextSegment?
    @State private var entries: [DictionaryEntry] = []
    @State private var openEntry: DictionaryEntry?
    @State private var paused = false

    private let dictionary = JapaneseDictionary.shared

    private var scannerAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                if scannerAvailable {
                    LiveTextScanner(paused: paused) { text in
                        pick(text)
                    }
                    .ignoresSafeArea()
                } else {
                    unavailable
                }

                if line == nil && scannerAvailable {
                    hint
                }

                if line != nil {
                    resultPanel
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.3), value: line)
            .animation(.snappy(duration: 0.25), value: selected)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
                ToolbarItem(placement: .principal) {
                    Text("Scan Japanese")
                        .font(.headline)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationDestination(item: $openEntry) { entry in
                DictionaryEntryView(entry: entry)
            }
        }
    }

    // MARK: - Panel

    private var hint: some View {
        Text("Point at Japanese text, then tap a highlighted line")
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: Capsule())
            .padding(.bottom, 40)
    }

    private var resultPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Tap a word")
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    line = nil
                    selected = nil
                    paused = false
                } label: {
                    Label("Scan again", systemImage: "camera.viewfinder")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(segments) { segment in
                        segmentChip(segment)
                    }
                }
            }

            if let selected {
                if entries.isEmpty {
                    Text("No dictionary entry for “\(selected.text)”.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(entries.prefix(4)) { entry in
                                Button {
                                    openEntry = entry
                                } label: {
                                    DictionaryRow(entry: entry)
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                    }
                    .frame(maxHeight: 260)
                }
            }

            DictionaryCredit()
        }
        .padding()
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.2), radius: 20, y: -4)
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
    }

    private func segmentChip(_ segment: TextSegment) -> some View {
        let isSelected = selected == segment
        let canLook = segment.term != nil
        return Button {
            choose(segment)
        } label: {
            Text(segment.text)
                .font(.title3.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color(.systemBackground) : (canLook ? Color.primary : Color.secondary))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? Color.primary : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(canLook && !isSelected ? 0.25 : 0), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!canLook)
    }

    private var unavailable: some View {
        VStack(spacing: 12) {
            Image(systemName: "camera.metering.unknown")
                .font(.largeTitle)
                .foregroundStyle(Color.secondary)
            Text("Camera scanning isn't available")
                .font(.headline)
            Text("It needs an iPhone with a camera and camera access for TenGaku (Settings → TenGaku → Camera). It doesn't work in the Simulator.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Flow

    private func pick(_ text: String) {
        let cleaned = text.replacingOccurrences(of: "\n", with: "")
        let parts = dictionary.segments(cleaned)
        guard parts.contains(where: { $0.term != nil }) else { return }
        SoundEffects.play(.select)
        paused = true
        line = cleaned
        segments = parts
        // Start on the first word that's in the dictionary.
        if let first = parts.first(where: { $0.term != nil }) { choose(first) }
    }

    private func choose(_ segment: TextSegment) {
        guard let term = segment.term else { return }
        selected = segment
        entries = dictionary.lookup(term)
        SoundEffects.play(.tap)
    }
}

/// VisionKit's live text scanner, set up for Japanese. Tapping a highlighted line returns its text.
struct LiveTextScanner: UIViewControllerRepresentable {
    var paused: Bool
    var onTap: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text(languages: ["ja", "en"])],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onTap = onTap
        if paused {
            if scanner.isScanning { scanner.stopScanning() }
        } else if !scanner.isScanning {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onTap: (String) -> Void

        init(onTap: @escaping (String) -> Void) {
            self.onTap = onTap
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .text(let text) = item {
                onTap(text.transcript)
            }
        }
    }
}
