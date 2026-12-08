import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var store: AntigravityStore

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.pageBackground
                .ignoresSafeArea()

            Group {
                switch store.selectedTab {
                case .workbench:
                    WorkbenchView()
                case .sessions:
                    SessionsView()
                case .settings:
                    SettingsView()
                }
            }

            VStack(spacing: 10) {
                if store.selectedTab == .workbench {
                    FloatingComposerBar()
                        .padding(.horizontal, 14)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                floatingTabBar
                    .padding(.bottom, 4)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private var floatingTabBar: some View {
        HStack(spacing: 6) {
            ForEach(MainTab.allCases) { tab in
                let selected = store.selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        store.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                    }
                    .foregroundColor(selected ? AppTheme.primaryBlue : AppTheme.textPrimary)
                    .frame(width: 82, height: 50)
                    .background(
                        Capsule()
                            .fill(selected ? Color.black.opacity(0.06) : Color.clear)
                    )
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.85), lineWidth: 1)
                )
                .shadow(color: Color(hex: "18223C").opacity(0.10), radius: 18, x: 0, y: 6)
        )
    }
}
