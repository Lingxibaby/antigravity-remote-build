import SwiftUI

struct WorkbenchView: View {
    @Bindable var store: AppStore
    @Namespace private var subTabNamespace

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                // 1. Desktop / Linux Host Online Status Card
                hostStatusCard

                // Error alert banner if disconnected
                if let errorText = store.connectionError {
                    disconnectedBanner(errorText)
                }

                // 2. Main Segmented Control: 总览 | 模型 | 配额
                segmentedControl

                // 3. Filter Bar: 全部/30天/7天 | 全部项目 | 含归档
                if store.workbenchSubTab != .quota {
                    filterBar
                }

                // 4. Sub-tab Content
                switch store.workbenchSubTab {
                case .overview:
                    OverviewTabView(store: store)
                case .models:
                    ModelsTabView(store: store)
                case .quota:
                    QuotaTabView(store: store)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 196) // Clear floating composer + floating tab bar
        }
        .refreshable {
            await store.refreshAll()
        }
    }

    // MARK: - Host Status Card

    private var hostStatusCard: some View {
        HStack(spacing: 12) {
            // Soft blue square icon matching reference UI
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(store.isConnected ? AGTheme.softBlueFill : AGTheme.dangerFill)
                    .frame(width: 44, height: 44)
                Image(systemName: store.dashboard.host.platform == "linux" ? "laptopcomputer" : "laptopcomputer")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(store.isConnected ? AGTheme.primaryBlue : AGTheme.dangerRed)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.isConnected ? AGTheme.onlineGreen : AGTheme.dangerRed)
                        .frame(width: 8, height: 8)
                    Text(store.isConnected ? "桌面端在线" : "远程端离线")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                }
                Text(store.connectionSubtitleCN)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AGTheme.secondaryText)
            }

            Spacer(minLength: 6)

            // Right pill badge: "1 进行中" or "空闲中"
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                    store.selectedTab = .sessions
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.activeTaskCount > 0 ? AGTheme.onlineGreen : AGTheme.tertiaryText)
                        .frame(width: 7, height: 7)
                    Text(store.activeTaskCount > 0 ? "\(store.activeTaskCount) 进行中" : "空闲")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(store.activeTaskCount > 0 ? AGTheme.mintPillText : AGTheme.secondaryText)
                        .monospacedDigit()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(store.activeTaskCount > 0 ? AGTheme.mintPillFill : AGTheme.nestedCardBackground)
                )
            }
            .buttonStyle(.plain)
        }
        .agCard(cornerRadius: 22, padding: 14)
    }

    private func disconnectedBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AGTheme.dangerRed)
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(AGTheme.primaryText)
                .lineLimit(2)
            Spacer()
            Button("重试") {
                Task { await store.connectToActiveHost() }
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(AGTheme.activeBlueText)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AGTheme.dangerFill)
        )
    }

    // MARK: - Segmented Control

    private var segmentedControl: some View {
        HStack(spacing: 4) {
            ForEach(WorkbenchSubTab.allCases) { tab in
                let selected = store.workbenchSubTab == tab
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                        store.workbenchSubTab = tab
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 15, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? .white : AGTheme.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9.5)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(AGTheme.primaryBlue)
                                    .shadow(color: AGTheme.primaryBlue.opacity(0.28), radius: 6, x: 0, y: 3)
                                    .matchedGeometryEffect(id: "workbenchSubTabPill", in: subTabNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.03), radius: 8, x: 0, y: 2)
        )
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Time range segmented pill: 全部 | 30 天 | 7 天
                HStack(spacing: 2) {
                    ForEach(TimeRangeFilter.allCases) { range in
                        let isSelected = store.timeRange == range
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                store.timeRange = range
                            }
                            Task { await store.refreshAll() }
                        } label: {
                            Text(range.title)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? AGTheme.activeBlueText : AGTheme.secondaryText)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? AGTheme.softBlueFill : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    Capsule()
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.025), radius: 5, x: 0, y: 1)
                )

                // Project dropdown menu: 全部项目
                Menu {
                    ForEach(store.dashboard.projects) { project in
                        Button {
                            store.selectedProjectId = project.id
                            Task { await store.refreshAll() }
                        } label: {
                            HStack {
                                Text(project.name)
                                if store.selectedProjectId == project.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(AGTheme.primaryText)
                        Text(store.activeProjectName)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AGTheme.primaryText)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(AGTheme.secondaryText)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(Color.white)
                            .shadow(color: Color.black.opacity(0.025), radius: 5, x: 0, y: 1)
                    )
                }

                // Include archived toggle pill: 含归档
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.includeArchived.toggle()
                    }
                    Task { await store.refreshAll() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("含归档")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(store.includeArchived ? AGTheme.secondaryText : AGTheme.tertiaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(store.includeArchived ? Color.white : Color.white.opacity(0.65))
                            .shadow(color: Color.black.opacity(0.025), radius: 5, x: 0, y: 1)
                    )
                    .overlay(
                        Capsule()
                            .stroke(store.includeArchived ? Color.clear : AGTheme.subtleBorder, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 1)
        }
    }
}
