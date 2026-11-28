import SwiftUI

struct BottomNavbar: View {
    @Binding var selectedTab: Int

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
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 8) {
                tabButton(index: 0, imageName: "icon-bottom-navbar-home", title: "Home")
                tabButton(index: 1, imageName: "icon-bottom-navbar-vocabulary", title: "Vocabulary", iconWidth: 36)
                tabButton(index: 2, imageName: "icon-bottom-navbar-grammar", title: "Grammar", iconWidth: 36)
                tabButton(index: 3, imageName: "icon-bottom-navbar-kanji", title: "Kanji", iconWidth: 36)
                tabButton(index: 4, imageName: "icon-bottom-navbar-settings", title: "Settings")
            }
            .padding(6)
            .glassEffect(.regular, in: Capsule())
            .padding(.bottom, 12)
        }
        .tint(.primary)
    }

    private func tabButton(index: Int, imageName: String, title: String, iconWidth: CGFloat = 22) -> some View {
        let isSelected = selectedTab == index
        let color: Color = isSelected ? .primary : .secondary

        return Button {
            withAnimation(.snappy(duration: 0.25)) {
                selectedTab = index
            }
        } label: {
            Image(imageName)
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: iconWidth, height: 22)
                .foregroundStyle(color)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(
                    isSelected ? Color.primary.opacity(0.1) : Color.clear,
                    in: Capsule()
                )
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
}
