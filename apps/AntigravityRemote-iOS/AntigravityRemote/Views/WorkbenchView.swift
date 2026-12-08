import SwiftUI

struct WorkbenchView: View {
    @EnvironmentObject var store: AntigravityStore
    @State private var showDeviceSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                headerBar
                desktopStatusCard
                segmentedControl
                filterBar

                switch store.workbenchSection {
                case .overview:
                    overviewContent
                case .models:
                    modelsContent
                case .quota:
                    quotaDetailContent
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 195) // Space for floating composer + floating tab bar
        }
        .refreshable {
            await store.refreshAll()
        }
        .sheet(isPresented: $showDeviceSheet) {
            deviceInfoSheet
        }
    }

    // MARK: - Top Header

    private var headerBar: some View {
        HStack(spacing: 10) {
            AntigravityLogoMark(size: 32)

            Text("Antigravity")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                Button {
                    showDeviceSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(store.snapshot.device.isOnline ? AppTheme.statusGreen : AppTheme.dangerRed)
                            .frame(width: 7, height: 7)
                        Text(store.snapshot.device.name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(AppTheme.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: 130, alignment: .leading)
                    }
                }

                Button {
                    Task { await store.refreshAll() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                        .rotationEffect(.degrees(store.isLoading ? 360 : 0))
                        .animation(
                            store.isLoading ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default,
                            value: store.isLoading
                        )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.88))
                    .overlay(Capsule().stroke(Color.black.opacity(0.05), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
            )
        }
    }

    // MARK: - Desktop Connection Status Card

    private var desktopStatusCard: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(hex: "EEF3FE"))
                .frame(width: 42, height: 42)
                .overlay(
                    Image(systemName: "laptopcomputer")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(AppTheme.primaryBlue)
                )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.snapshot.device.isOnline ? AppTheme.statusGreen : AppTheme.dangerRed)
                        .frame(width: 8, height: 8)
                    Text(store.snapshot.device.isOnline ? "桌面端在线" : "桌面端离线")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                }

                Text(store.snapshot.device.connectionLabel)
                    .font(.system(size: 12.5))
                    .foregroundColor(AppTheme.textSecondary)
            }

            Spacer()

            HStack(spacing: 5) {
                Circle()
                    .fill(AppTheme.statusGreen)
                    .frame(width: 7, height: 7)
                Text("\(store.snapshot.device.activeTaskCount) 进行中")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(AppTheme.statusGreenText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(AppTheme.statusGreenBg)
            .clipShape(Capsule())
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .softCard(cornerRadius: 20)
    }

    // MARK: - Segmented Control

    private var segmentedControl: some View {
        HStack(spacing: 0) {
            ForEach(WorkbenchSection.allCases) { section in
                let selected = store.workbenchSection == section
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        store.workbenchSection = section
                    }
                } label: {
                    Text(section.rawValue)
                        .font(.system(size: 14, weight: selected ? .semibold : .medium))
                        .foregroundColor(selected ? .white : AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(selected ? AppTheme.primaryBlue : Color.clear)
                        )
                }
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.035), radius: 8, x: 0, y: 3)
        )
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Time Range Group
                HStack(spacing: 2) {
                    ForEach(TimeRangeFilter.allCases) { item in
                        let selected = store.timeRange == item
                        Button {
                            store.timeRange = item
                            Task { await store.refreshAll() }
                        } label: {
                            Text(item.rawValue)
                                .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                                .foregroundColor(selected ? AppTheme.primaryBlue : AppTheme.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(selected ? AppTheme.pillSelectedFill : Color.clear)
                                )
                        }
                    }
                }
                .padding(3)
                .background(Capsule().fill(Color.white))

                // Project Picker
                Menu {
                    ForEach(store.snapshot.projects, id: \.self) { proj in
                        Button {
                            store.selectedProject = proj
                            Task { await store.refreshAll() }
                        } label: {
                            if proj == store.selectedProject {
                                Label(proj, systemImage: "checkmark")
                            } else {
                                Text(proj)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 12))
                        Text(store.selectedProject)
                            .font(.system(size: 12.5, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(AppTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white))
                }

                // Archived Toggle
                Button {
                    store.includeArchived.toggle()
                    Task { await store.refreshAll() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "archivebox")
                            .font(.system(size: 11.5))
                        Text("含归档")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundColor(store.includeArchived ? AppTheme.primaryBlue : AppTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(store.includeArchived ? AppTheme.pillSelectedFill : Color.white)
                    )
                }
            }
        }
    }

    // MARK: - Overview Section

    private var overviewContent: some View {
        VStack(spacing: 14) {
            quotaPoolCard
            ActivityHeatmapView(cells: store.snapshot.heatmap)
            tokenFunFactCard
            kpiGrid
        }
    }

    private var quotaPoolCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 7) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                    Text("模型配额池")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                }

                Spacer()

                Button {
                    withAnimation { store.workbenchSection = .quota }
                } label: {
                    HStack(spacing: 3) {
                        Text("查看详情")
                            .font(.system(size: 13, weight: .medium))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(AppTheme.primaryBlue)
                }
            }

            HStack(spacing: 10) {
                ForEach(store.snapshot.quotaPools) { pool in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(pool.providerName)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(AppTheme.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(pool.statusLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(AppTheme.statusGreenText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(AppTheme.statusGreenBg)
                                .clipShape(Capsule())
                        }

                        HStack(spacing: 10) {
                            quotaMiniBar(label: "5h", percent: pool.fiveHourPercent)
                            quotaMiniBar(label: "周", percent: pool.weeklyPercent)
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AppTheme.subCardBackground)
                    )
                }
            }
        }
        .padding(16)
        .softCard(cornerRadius: 22)
    }

    private func quotaMiniBar(label: String, percent: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label)
                    .font(.system(size: 11.5))
                    .foregroundColor(AppTheme.textSecondary)
                Spacer()
                Text("\(percent)%")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(AppTheme.primaryBlue)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(hex: "E3E8F4"))
                    Capsule()
                        .fill(AppTheme.primaryBlue)
                        .frame(width: geo.size.width * CGFloat(min(100, max(0, percent))) / 100.0)
                }
            }
            .frame(height: 5)
        }
    }

    private var tokenFunFactCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 20))
                .foregroundColor(AppTheme.primaryBlue)

            Text("你的 Token 用量相当于 \(store.snapshot.harryPotterBooksEquivalent.formatted()) 本《哈利·波特与魔法石》。")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(AppTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .softCard(cornerRadius: 20)
    }

    private var kpiGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            kpiCard(
                icon: "bubble.left.and.bubble.right",
                title: "会话数",
                value: "\(store.snapshot.sessionCount)",
                subtitle: "含多轮代理对话"
            )
            kpiCard(
                icon: "arrow.triangle.2.circlepath",
                title: "模型调用",
                value: store.snapshot.modelCallCount.formatted(),
                subtitle: "平均命中缓存 \(store.snapshot.cacheHitRate)%"
            )
            kpiCard(
                icon: "cpu",
                title: "总 Token",
                value: store.snapshot.formattedTotalTokens,
                subtitle: "主代理 \(store.snapshot.mainAgentSharePercent)%"
            )
            kpiCard(
                icon: "calendar",
                title: "活跃天数",
                value: "\(store.snapshot.activeDays) 天",
                subtitle: "近期连续在线"
            )
        }
    }

    private func kpiCard(icon: String, title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppTheme.primaryBlue)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppTheme.textSecondary)
            }

            Text(value)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundColor(AppTheme.textPrimary)

            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(AppTheme.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .softCard(cornerRadius: 20)
    }

    // MARK: - Models Tab Content

    private var modelsContent: some View {
        VStack(spacing: 12) {
            ForEach(store.snapshot.modelStats) { item in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.modelName)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppTheme.textPrimary)
                            Text(item.provider)
                                .font(.system(size: 12))
                                .foregroundColor(AppTheme.textSecondary)
                        }
                        Spacer()
                        Text("\(item.calls) 次调用")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(AppTheme.primaryBlue)
                    }

                    HStack(spacing: 16) {
                        Label(String(format: "%.1fM Tokens", Double(item.totalTokens) / 1_000_000.0), systemImage: "sum")
                        Label("缓存 \(item.cacheHitRate)%", systemImage: "bolt.fill")
                        Label(String(format: "%.1fs", item.avgLatencySec), systemImage: "timer")
                    }
                    .font(.system(size: 12))
                    .foregroundColor(AppTheme.textSecondary)
                }
                .padding(16)
                .softCard(cornerRadius: 20)
            }
        }
    }

    // MARK: - Quota Detail Tab Content

    private var quotaDetailContent: some View {
        VStack(spacing: 12) {
            ForEach(store.snapshot.quotaPools) { pool in
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(pool.providerName)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(AppTheme.textPrimary)
                        Spacer()
                        Text(pool.statusLabel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppTheme.statusGreenText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(AppTheme.statusGreenBg)
                            .clipShape(Capsule())
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("5 小时滚动窗口")
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                                Text("\(pool.fiveHourPercent)% 可用")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(AppTheme.primaryBlue)
                            }
                            ProgressView(value: Double(pool.fiveHourPercent), total: 100)
                                .tint(AppTheme.primaryBlue)
                            Text(pool.fiveHourResetText)
                                .font(.system(size: 11.5))
                                .foregroundColor(AppTheme.textTertiary)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("本周配额池")
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                                Text("\(pool.weeklyPercent)% 可用")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(AppTheme.primaryBlue)
                            }
                            ProgressView(value: Double(pool.weeklyPercent), total: 100)
                                .tint(AppTheme.primaryBlue)
                            Text(pool.weeklyResetText)
                                .font(.system(size: 11.5))
                                .foregroundColor(AppTheme.textTertiary)
                        }
                    }
                }
                .padding(18)
                .softCard(cornerRadius: 22)
            }
        }
    }

    // MARK: - Device Sheet

    private var deviceInfoSheet: some View {
        NavigationStack {
            List {
                Section("当前连接的桌面端") {
                    LabeledContent("设备名称", value: store.snapshot.device.name)
                    LabeledContent("状态", value: store.snapshot.device.isOnline ? "在线" : "离线")
                    LabeledContent("链路类型", value: store.snapshot.device.connectionLabel)
                    LabeledContent("服务器地址", value: store.config.useDemoMode ? "演示模式" : store.config.baseURL)
                }

                Section {
                    Button("前往远程连接设置") {
                        showDeviceSheet = false
                        store.selectedTab = .settings
                    }
                }
            }
            .navigationTitle("桌面端节点")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showDeviceSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
