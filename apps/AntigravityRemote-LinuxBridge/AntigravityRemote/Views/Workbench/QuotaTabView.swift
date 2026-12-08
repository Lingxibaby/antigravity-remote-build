import SwiftUI

struct QuotaTabView: View {
    @Bindable var store: AppStore

    var body: some View {
        VStack(spacing: 14) {
            ForEach(store.dashboard.quotaPools) { pool in
                detailedQuotaCard(pool)
            }

            // Data source & diagnostic card
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("配额同步诊断", systemImage: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                    Spacer()
                    Button {
                        Task { await store.refreshAll() }
                    } label: {
                        Label("立即同步", systemImage: "arrow.clockwise")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(AGTheme.activeBlueText)
                    }
                    .buttonStyle(.plain)
                }

                diagnosticRow(label: "套餐计划", value: store.dashboard.quotaDetails.planName)
                diagnosticRow(label: "采集来源", value: store.dashboard.quotaDetails.source)
                diagnosticRow(label: "Linux 主机", value: "\(store.dashboard.host.hostname) · \(store.dashboard.host.agyVersion)")
                diagnosticRow(label: "上次更新", value: AGFormatters.formatRelativeTimeCN(store.dashboard.quotaDetails.lastUpdatedAt))

                if !store.dashboard.quotaDetails.rawNote.isEmpty {
                    Text(store.dashboard.quotaDetails.rawNote)
                        .font(.system(size: 12))
                        .foregroundStyle(AGTheme.secondaryText)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AGTheme.nestedCardBackground)
                        )
                }
            }
            .agCard(cornerRadius: 22, padding: 16)
        }
    }

    private func detailedQuotaCard(_ pool: QuotaPool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pool.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                    Text(pool.id == "gemini" ? "Gemini 4 Neon / Carbon / Flash 系列" : "Claude 5.5 / GPT-OSS 协同额度")
                        .font(.system(size: 12.5))
                        .foregroundStyle(AGTheme.secondaryText)
                }
                Spacer()
                Text(pool.statusLabel)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(pool.status == "abundant" ? AGTheme.mintPillText : AGTheme.warningAmber)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(pool.status == "abundant" ? AGTheme.mintPillFill : AGTheme.warningFill)
                    )
            }

            quotaDetailBar(
                title: "5 小时滚动窗口",
                percent: pool.fiveHourRemainingPercent,
                countdown: AGFormatters.formatCountdownCN(pool.fiveHourResetInSeconds)
            )

            quotaDetailBar(
                title: "每周总额度窗口",
                percent: pool.weeklyRemainingPercent,
                countdown: AGFormatters.formatCountdownCN(pool.weeklyResetInSeconds)
            )
        }
        .agCard(cornerRadius: 22, padding: 16)
    }

    private func quotaDetailBar(title: String, percent: Int, countdown: String) -> some View {
        let clamped = max(0, min(100, percent))
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(AGTheme.primaryText)
                Spacer()
                Text("剩余 \(clamped)%")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AGTheme.activeBlueText)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AGTheme.progressTrack)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [AGTheme.primaryBlue, Color(red: 0.25, green: 0.62, blue: 0.96)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(clamped > 0 ? 6 : 0, geo.size.width * CGFloat(clamped) / 100.0))
                }
            }
            .frame(height: 8)

            HStack {
                Image(systemName: "clock")
                    .font(.system(size: 11))
                Text(countdown)
                    .font(.system(size: 12))
            }
            .foregroundStyle(AGTheme.secondaryText)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(AGTheme.nestedCardBackground)
        )
    }

    private func diagnosticRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(AGTheme.secondaryText)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AGTheme.primaryText)
                .lineLimit(1)
        }
    }
}
