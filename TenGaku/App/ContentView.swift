import SwiftUI

struct ContentView: View {
    @AppStorage("selectedAppearance") private var selectedAppearance: SettingsView.AppearanceMode = .system
    @StateObject private var bookmarks = BookmarkStore()
    @StateObject private var grammarBookmarks = GrammarBookmarkStore()
    @StateObject private var kanjiBookmarks = KanjiBookmarkStore()
    @StateObject private var learned = LearnedStore()
    @StateObject private var reviews = ReviewStore()
    @AppStorage("hasOnboarded") private var hasOnboarded = false
    @State private var selectedTab = 0
    @Environment(\.scenePhase) private var scenePhase

    /// Changes whenever a card is reviewed or added, so the widget can refresh.
    private var reviewSignature: Int {
        reviews.items.values.reduce(reviews.items.count) { $0 + $1.reps }
    }

    private func updateWidget() {
        WidgetBridge.update(learned: learned.learnedDates, reviews: reviews.items)
    }

    var body: some View {
        BottomNavbar(selectedTab: $selectedTab)
            .reviewPrompt()
            .celebrations()
            .tint(.primary)
            .environmentObject(bookmarks)
            .environmentObject(grammarBookmarks)
            .environmentObject(kanjiBookmarks)
            .environmentObject(learned)
            .environmentObject(reviews)
            .preferredColorScheme(selectedAppearance.colorScheme)
            .fullScreenCover(isPresented: Binding(
                get: { !hasOnboarded },
                set: { hasOnboarded = !$0 }
            )) {
                OnboardingView()
                    .preferredColorScheme(selectedAppearance.colorScheme)
            }
            // Keep the Home Screen / Lock Screen widget in step with the app.
            .task { updateWidget() }
            .onChange(of: learned.learnedDates) { updateWidget() }
            .onChange(of: reviewSignature) { updateWidget() }
            .onChange(of: scenePhase) { _, phase in
                // Catches goal or level changes made in Settings.
                if phase == .background { updateWidget() }
            }
    }
}
