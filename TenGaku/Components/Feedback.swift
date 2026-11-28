import StoreKit
import SwiftUI
import UIKit

/// Builds the support email, prefilled with the item and device details so a
/// report can be matched to the exact word, grammar point, or kanji.
enum Feedback {
    static let email = "tengakuapp@gmail.com"

    static func mailURL(subject: String, details: String = "") -> URL? {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let device = "\(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)"
        let body = (details.isEmpty ? "" : details + "\n\n")
            + "What's wrong:\n\n\n"
            + "—\nTenGaku \(version) · \(device)"

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body),
        ]
        return components.url
    }
}

/// A quiet link at the bottom of a detail screen for reporting a data mistake.
struct ReportMistakeButton: View {
    let item: String
    let level: String
    let kind: String

    @Environment(\.openURL) private var openURL
    @State private var showingNoMail = false

    var body: some View {
        Button {
            guard let url = Feedback.mailURL(
                subject: "TenGaku mistake: \(item) (\(level) \(kind))",
                details: "Item: \(item)\nLevel: \(level)\nSection: \(kind)"
            ) else { return }
            openURL(url) { accepted in
                if !accepted { showingNoMail = true }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.bubble")
                Text("Report a mistake")
            }
            .font(.footnote)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .alert("No mail app found", isPresented: $showingNoMail) {
            Button("Copy email") { UIPasteboard.general.string = Feedback.email }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Send your report to \(Feedback.email).")
        }
    }
}

/// Asks for an App Store rating once the learner reaches a few milestones.
/// The system decides whether the prompt actually shows, and limits how often.
struct ReviewPrompt: ViewModifier {
    @EnvironmentObject private var learned: LearnedStore
    @Environment(\.requestReview) private var requestReview
    @AppStorage("lastReviewMilestone") private var lastMilestone = 0

    private let milestones = [25, 150, 500]

    func body(content: Content) -> some View {
        content.onChange(of: learned.totalLearned) { _, total in
            guard let milestone = milestones.last(where: { total >= $0 }),
                  milestone > lastMilestone else { return }
            lastMilestone = milestone
            Task {
                // Let the check-mark animation finish first.
                try? await Task.sleep(for: .seconds(1.5))
                requestReview()
            }
        }
    }
}

extension View {
    func reviewPrompt() -> some View { modifier(ReviewPrompt()) }
}
