import SwiftUI

struct KanjiBookmarkView: View {
    @EnvironmentObject private var bookmarks: KanjiBookmarkStore
    @State private var showRemoveConfirm = false

    var body: some View {
        Group {
            if bookmarks.characters.isEmpty {
                Text("No bookmarked kanji yet.\nTap the bookmark on any kanji to save it here.")
                    .multilineTextAlignment(.center)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(bookmarks.characters) { character in
                            NavigationLink {
                                KanjiDetailView(item: character.item, level: character.level)
                            } label: {
                                KanjiCard(
                                    item: character.item,
                                    level: character.level,
                                    showsLevel: true
                                )
                            }
                            .buttonStyle(.plain)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .padding()
                    .padding(.bottom, 150)
                    .animation(.snappy(duration: 0.25), value: bookmarks.characters.map(\.id))
                }
                .scrollEdgeEffectHidden(true, for: .bottom)
                .overlay(alignment: .bottom) {
                    removeAllButton
                        .padding(.bottom, 90)
                }
            }
        }
        .navigationTitle("Bookmarks")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var removeAllButton: some View {
        Button(role: .destructive) {
            showRemoveConfirm = true
        } label: {
            Text("Remove All")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.red)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: Capsule())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showRemoveConfirm) {
            VStack(spacing: 12) {
                Text("Remove all bookmarks?")
                    .font(.subheadline.weight(.medium))

                Button(role: .destructive) {
                    withAnimation(.snappy(duration: 0.25)) {
                        bookmarks.removeAll()
                    }
                    showRemoveConfirm = false
                } label: {
                    Text("Remove All")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }

                Button {
                    showRemoveConfirm = false
                } label: {
                    Text("Cancel")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            }
            .padding()
            .frame(width: 220)
            .presentationCompactAdaptation(.popover)
        }
    }
}

#Preview {
    NavigationStack {
        KanjiBookmarkView()
            .environmentObject(KanjiBookmarkStore())
    }
}
