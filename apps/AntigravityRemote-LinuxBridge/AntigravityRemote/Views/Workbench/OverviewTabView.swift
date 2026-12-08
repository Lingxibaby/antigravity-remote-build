import SwiftUI

struct OverviewTabView: View {
    @Bindable var store: AppStore
    @State private var selectedHeatmapDay: HeatmapDay? = nil

    var body: some View {
        VStack(spacing: 14) {
            // Card 1: 模型配额池
            quotaPoolCard

            // Card 2: 近 26 周活动热力图
            heatmapCard

            // Card 3: Token Fun Fact Banner
            tokenFunFactCard

            // Card 4: 2x2 KPI Grid
            kpiGrid
        }
    }

    // MARK: - 1. Model Quota Pool Card

    private var quotaPoolCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 7) {
                    Image(systemName: "gauge.with.dots.needle.33percent")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AGTheme.primaryText)
                    Text("模型配额池")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        store.workbenchSubTab = .quota
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("查看详情")
                            .font(.system(size: 13.5, weight: .medium))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(AGTheme.activeBlueText)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                ForEach(store.dashboard.quotaPools) { pool in
                    quotaSubCard(pool)
                }
            }
        }
        .agCard(cornerRadius: 22, padding: 16)
    }

    private func quotaSubCard(_ pool: QuotaPool) -> some View {
        let badgeColors: (bg: Color, fg: Color) = {
            switch pool.status {
            case "abundant": return (AGTheme.mintPillFill, AGTheme.mintPillText)
            case "moderate": return (AGTheme.warningFill, AGTheme.warningAmber)
            case "low": return (AGTheme.dangerFill, AGTheme.dangerRed)
            default: return (Color.black.opacity(0.06), AGTheme.secondaryText)
            }
        }()

        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center) {
                Text(pool.title)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(AGTheme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Text(pool.statusLabel)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(badgeColors.fg)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(badgeColors.bg))
            }

            HStack(spacing: 8) {
                quotaWindowProgress(label: "5h", percent: pool.fiveHourRemainingPercent)
                quotaWindowProgress(label: "周", percent: pool.weeklyRemainingPercent)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AGTheme.nestedCardBackground)
        )
    }

    private func quotaWindowProgress(label: String, percent: Int) -> some View {
        let clamped = max(0, min(100, percent))
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 2) {
                Text(label)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(AGTheme.secondaryText)
                Spacer(minLength: 2)
                Text("\(clamped)%")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(AGTheme.activeBlueText)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AGTheme.progressTrack)
                    Capsule()
                        .fill(AGTheme.primaryBlue)
                        .frame(width: max(clamped > 0 ? 4 : 0, geo.size.width * CGFloat(clamped) / 100.0))
                        .animation(.easeOut(duration: 0.45), value: clamped)
                }
            }
            .frame(height: 5.5)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 2. 26-Week Activity Heatmap Card

    private var heatmapCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 7) {
                    Image(systemName: "square.grid.3x3.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AGTheme.primaryText)
                    Text("近 26 周活动热力图")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                }
                Spacer()
                HStack(spacing: 3) {
                    Text("少")
                        .font(.system(size: 11))
                        .foregroundStyle(AGTheme.tertiaryText)
                    ForEach(0..<6, id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(AGTheme.heatmapColor(level: level))
                            .frame(width: 8.5, height: 8.5)
                    }
                    Text("多")
                        .font(.system(size: 11))
                        .foregroundStyle(AGTheme.tertiaryText)
                }
            }

            // 26 columns x 7 rows responsive grid
            HeatmapGridView(
                days: store.dashboard.heatmap,
                selectedDay: $selectedHeatmapDay
            )

            if let day = selectedHeatmapDay {
                HStack(spacing: 8) {
                    Circle()
                        .fill(AGTheme.heatmapColor(level: max(1, day.level)))
                        .frame(width: 8, height: 8)
                    Text(day.date)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AGTheme.primaryText)
                        .monospacedDigit()
                    Text("· \(day.count) 次活动")
                        .font(.system(size: 12))
                        .foregroundStyle(AGTheme.secondaryText)
                    if day.tokens > 0 {
                        Text("· \(AGFormatters.formatTokenCountCN(day.tokens)) Tokens")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AGTheme.activeBlueText)
                    }
                    Spacer()
                    Button {
                        selectedHeatmapDay = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(AGTheme.tertiaryText)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AGTheme.nestedCardBackground)
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .agCard(cornerRadius: 22, padding: 16)
    }

    // MARK: - 3. Fun Token Equivalent Banner

    private var tokenFunFactCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(AGTheme.primaryBlue)
                .frame(width: 28)

            Text(store.dashboard.tokenFunFact.summaryText)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(AGTheme.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .agCard(cornerRadius: 20, padding: 15)
    }

    // MARK: - 4. 2x2 KPI Metric Cards

    private var kpiGrid: some View {
        let m = store.dashboard.metrics
        let avgCalls = m.sessionCount > 0 ? m.modelCalls / m.sessionCount : 0

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            kpiCard(
                icon: "bubble.left.and.bubble.right",
                title: "会话数",
                value: AGFormatters.formatGroupedInt(m.sessionCount),
                subtitle: store.includeArchived ? "含归档历史会话" : "仅活跃会话"
            )
            kpiCard(
                icon: "arrow.triangle.2.circlepath",
                title: "模型调用",
                value: AGFormatters.formatGroupedInt(m.modelCalls),
                subtitle: "平均 \(avgCalls) 次/会话"
            )
            kpiCard(
                icon: "sparkles",
                title: "总 Token",
                value: AGFormatters.formatTokenCountCN(m.totalTokens),
                subtitle: "主代理 \(m.primaryAgentSharePercent)%"
            )
            kpiCard(
                icon: "calendar",
                title: "活跃天数",
                value: "\(m.activeDays) 天",
                subtitle: "缓存命中 \(m.cacheHitRatePercent)%"
            )
        }
    }

    private func kpiCard(icon: String, title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(AGTheme.primaryBlue)
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(AGTheme.secondaryText)
            }

            Text(value)
                .font(.system(size: 27, weight: .bold, design: .rounded))
                .foregroundStyle(AGTheme.primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Text(subtitle)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AGTheme.tertiaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .agCard(cornerRadius: 20, padding: 15)
    }
}

struct HeatmapGridView: View {
    let days: [HeatmapDay]
    @Binding var selectedDay: HeatmapDay?

    private let columnsCount = 26
    private let rowsCount = 7
    private let spacing: CGFloat = 3.0

    var body: some View {
        GeometryReader { geo in
            let totalHSpacing = spacing * CGFloat(columnsCount - 1)
            let cellSize = max(6, floor((geo.size.width - totalHSpacing) / CGFloat(columnsCount)))
            let padded = normalizedDays()

            HStack(spacing: spacing) {
                ForEach(0..<columnsCount, id: \.self) { col in
                    VStack(spacing: spacing) {
                        ForEach(0..<rowsCount, id: \.self) { row in
                            let index = col * rowsCount + row
                            let day = padded[index]
                            let isSelected = selectedDay?.date == day.date

                            RoundedRectangle(cornerRadius: 2.8, style: .continuous)
                                .fill(AGTheme.heatmapColor(level: day.level))
                                .frame(width: cellSize, height: cellSize)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 2.8, style: .continuous)
                                        .stroke(isSelected ? AGTheme.primaryText : Color.clear, lineWidth: 1.2)
                                )
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        selectedDay = (selectedDay?.date == day.date) ? nil : day
                                    }
                                }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(height: 98)
    }

    private func normalizedDays() -> [HeatmapDay] {
        let needed = columnsCount * rowsCount
        if days.count >= needed {
            return Array(days.suffix(needed))
        }
        let padCount = needed - days.count
        let padding = (0..<padCount).map { i in
            HeatmapDay(date: "pad-\(i)", count: 0, tokens: 0, level: 0)
        }
        return padding + days
    }
}
