import SwiftUI

struct FloatingTabBar: View {
    @Bindable var store: AppStore
    @Namespace private var tabNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(RootTab.allCases) { tab in
                let isSelected = store.selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        store.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.iconName)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(isSelected ? AGTheme.activeBlueText : AGTheme.primaryText)

                            if tab == .sessions && store.activeTaskCount > 0 {
                                Circle()
                                    .fill(AGTheme.onlineGreen)
                                    .frame(width: 7, height: 7)
                                    .offset(x: 5, y: -2)
                            }
                        }
                        Text(tab.rawValue)
                            .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? AGTheme.activeBlueText : AGTheme.primaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.black.opacity(0.055))
                                .matchedGeometryEffect(id: "activeFloatingTab", in: tabNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(width: 282)
        .agLiquidGlass(cornerRadius: 32)
    }
}
