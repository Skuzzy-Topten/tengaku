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
    }
}
