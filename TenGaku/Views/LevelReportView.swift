import SwiftUI

// MARK: - Report screen

/// The full Level Completion Report: certificate, what you learned, and sharing.
struct LevelReportView: View {
    let report: LevelReport
    /// True when shown as the pop-up right after finishing the level.
    var isPopup = false

    @Environment(\.dismiss) private var dismiss
    @State private var shareImage: Image?

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                LevelCertificate(report: report)
                    .riseIn(delay: 0)

                learnedSection
                    .riseIn(delay: 0.08)

                practiceSection
                    .riseIn(delay: 0.14)

                buttons
                    .riseIn(delay: 0.2)
            }
            .padding()
            .padding(.bottom, isPopup ? 20 : 90)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .navigationTitle("\(report.level) report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isPopup {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .tapSound(.press)
                }
            }
        }
        .task { renderShareImage() }
    }

    // MARK: Sections

    private var learnedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What you learned")
                .font(.headline)
                .foregroundColor(.primary)
            HStack(spacing: 10) {
                countTile(report.vocabulary, "Words", "語", .blue)
                countTile(report.grammar, "Grammar", "文", .purple)
                countTile(report.kanji, "Kanji", "字", .green)
            }
            Text("Every word, grammar point and kanji in \(report.level): \(report.totalItems) in all.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var practiceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Practice at \(report.level)")
                .font(.headline)
                .foregroundColor(.primary)
            VStack(spacing: 0) {
                practiceRow("Reading passages", "book.fill", .indigo, report.readingsDone, report.readingsTotal)
                Divider().padding(.leading, 46)
                practiceRow("Sentences built", "text.word.spacing", .purple, report.sentencesDone, report.sentencesTotal)
                Divider().padding(.leading, 46)
                practiceRow("Conversations", "bubble.left.and.bubble.right.fill", .orange, report.conversationsDone, report.conversationsTotal)
            }
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.12), lineWidth: 1))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            if let shareImage {
                ShareLink(
                    item: shareImage,
                    preview: SharePreview("TenGaku · \(report.level) complete", image: shareImage)
                ) {
                    Label("Share certificate", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.primary, in: Capsule())
                }
                .buttonStyle(.pressable)
                .simultaneousGesture(TapGesture().onEnded { SoundEffects.play(.press) })
            }

            if isPopup, let next = report.nextLevel {
                Button {
                    dismiss()
                } label: {
                    Text("On to \(next)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .overlay(Capsule().stroke(Color.primary.opacity(0.25), lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .tapSound(.press)
            }

            Text("Saved on the Progress page.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    // MARK: Pieces

    private func countTile(_ value: Int, _ title: String, _ glyph: String, _ tint: Color) -> some View {
        VStack(spacing: 6) {
            Text(glyph)
                .font(.headline)
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 9))
            CountUpText(value: value, font: .title3.weight(.bold))
                .foregroundColor(.primary)
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(tint.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
    }

    private func practiceRow(_ title: String, _ symbol: String, _ tint: Color, _ done: Int, _ total: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(tint)
                .frame(width: 22)
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)
            Spacer()
            if total > 0 {
                Text("\(done) of \(total)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(done >= total ? .green : .secondary)
                if done >= total {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.green)
                }
            } else {
                Text("—").foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    /// Draws the certificate at 3× in light mode for sharing.
    private func renderShareImage() {
        let card = LevelCertificate(report: report, forSharing: true)
            .frame(width: 360)
            .padding(20)
            .background(Color.white)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            shareImage = Image(uiImage: uiImage)
        }
    }
}

// MARK: - Certificate

/// The card at the top of the report, also rendered as the share image.
struct LevelCertificate: View {
    let report: LevelReport
    var forSharing = false

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("TenGaku")
                    .font(.caption.weight(.bold))
                    .tracking(1.5)
                    .textCase(.uppercase)
                Spacer()
                Text("天学")
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(report.tint)

            ZStack {
                Circle()
                    .fill(report.tint.opacity(0.14))
                Circle()
                    .stroke(report.tint.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [4, 5]))
                    .padding(6)
                VStack(spacing: 0) {
                    Text(report.level)
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundColor(.primary)
                    Text("完了")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(report.tint)
                }
            }
            .frame(width: 116, height: 116)

            VStack(spacing: 4) {
                Text("Level complete")
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                Text("Every word, grammar point and kanji in JLPT \(report.level)")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 0) {
                stat(report.vocabulary, "words")
                divider
                stat(report.grammar, "grammar")
                divider
                stat(report.kanji, "kanji")
            }
            .padding(.vertical, 12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))

            Text(report.completed.formatted(date: .long, time: .omitted))
                .font(.caption.weight(.medium))
                .foregroundColor(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [report.tint.opacity(0.16), report.tint.opacity(0.04), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 22)
        )
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(report.tint.opacity(0.3), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundColor(.primary)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(width: 1, height: 28)
    }
}

// MARK: - Progress page section

/// "Level reports" on the Progress page: finished levels, plus how close the current one is.
struct LevelReportsSection: View {
    @EnvironmentObject private var learned: LearnedStore
    @State private var reports: [LevelReport] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Level reports")
                .font(.headline)
                .foregroundColor(.primary)

            if reports.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "rosette")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Text("Learn every word, grammar point and kanji in a level to get its report and certificate.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.12), lineWidth: 1))
            } else {
                ForEach(reports) { report in
                    NavigationLink {
                        LevelReportView(report: report)
                    } label: {
                        row(report)
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)
                }
            }
        }
        .task(id: learned.learnedDates.count) {
            LevelReports.backfill(learned: learned.learnedDates)
            reports = LevelReports.all()
        }
    }

    private func row(_ report: LevelReport) -> some View {
        HStack(spacing: 12) {
            Text(report.level)
                .font(.headline.weight(.heavy))
                .foregroundStyle(report.tint)
                .frame(width: 46, height: 46)
                .background(report.tint.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("\(report.level) complete")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text("\(report.totalItems) items · \(report.completed.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(report.tint.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(report.tint.opacity(0.2), lineWidth: 1))
    }
}

#Preview("Report") {
    NavigationStack {
        LevelReportView(report: .preview, isPopup: true)
    }
}
