import SwiftUI

struct BottomNavbar: View {
    @Binding var selectedTab: Int

    @Namespace private var tabHighlight

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case 0:
                    HomeView()
                case 1:
                    VocabularyView()
                case 2:
                    GrammarView()
                case 3:
                    KanjiView()
                default:
                    ConversationView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 8) {
                tabButton(index: 0, imageName: "icon-bottom-navbar-home", title: "Home")
                tabButton(index: 1, imageName: "icon-bottom-navbar-vocabulary", title: "Vocabulary", iconWidth: 36)
                tabButton(index: 2, imageName: "icon-bottom-navbar-grammar", title: "Grammar", iconWidth: 36)
                tabButton(index: 3, imageName: "icon-bottom-navbar-kanji", title: "Kanji", iconWidth: 36)
                tabButton(index: 4, imageName: "icon-bottom-navbar-conversation", title: "Conversation", iconWidth: 36, fallbackSymbol: "bubble.left.and.bubble.right")
            }
            // Only the navbar animates; pages swap instantly like a system tab bar.
            .animation(.bouncy(duration: 0.4), value: selectedTab)
            .padding(6)
            .glassEffect(.regular, in: Capsule())
            .padding(.bottom, 12)
        }
        .tint(.primary)
        .sensoryFeedback(.selection, trigger: selectedTab)
    }

    private func tabButton(index: Int, imageName: String, title: String, iconWidth: CGFloat = 22, fallbackSymbol: String? = nil) -> some View {
        let isSelected = selectedTab == index
        let color: Color = isSelected ? .primary : .secondary

        return Button {
            if selectedTab != index { SoundEffects.play(.select) }
            selectedTab = index
        } label: {
            tabIcon(imageName, fallbackSymbol: fallbackSymbol)
                .frame(width: iconWidth, height: 22)
                .foregroundStyle(color)
                .popOnChange(isSelected, haptics: false)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background {
                    // One highlight that slides between tabs.
                    if isSelected {
                        Capsule()
                            .fill(Color.primary.opacity(0.1))
                            .matchedGeometryEffect(id: "highlight", in: tabHighlight)
                    }
                }
                .contentShape(Capsule())
                .overlay(alignment: .top) {
                    if isSelected {
                        Text(title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color(.label)))
                            .offset(y: -36)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
        }
        .buttonStyle(.plain)
        .tint(.primary)
    }

    /// Uses the asset when it exists, otherwise an SF Symbol so the tab is never blank.
    @ViewBuilder
    private func tabIcon(_ imageName: String, fallbackSymbol: String?) -> some View {
        if let fallbackSymbol, UIImage(named: imageName) == nil {
            Image(systemName: fallbackSymbol)
                .font(.system(size: 18, weight: .regular))
        } else {
            Image(imageName)
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }
}
