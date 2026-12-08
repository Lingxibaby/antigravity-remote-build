import SwiftUI

struct ModelsTabView: View {
    @Bindable var store: AppStore

    private var maxTokens: Int {
        max(1, store.dashboard.models.map(\.tokens).max() ?? 1)
    }

    var body: some View {
        VStack(spacing: 14) {
            // Summary Header Card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("模型调用分布", systemImage: "cpu.fill")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(AGTheme.primaryText)
                    Spacer()
                    Text("共 \(store.dashboard.models.count) 个模型")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AGTheme.secondaryText)
                }

                HStack(spacing: 12) {
                    miniStat(
                        label: "输入 Token",
                        value: AGFormatters.formatTokenCountCN(store.dashboard.metrics.inputTokens)
                    )
                    miniStat(
                        label: "输出 Token",
                        value: AGFormatters.formatTokenCountCN(store.dashboard.metrics.outputTokens)
                    )
                    miniStat(
                        label: "缓存命中",
                        value: "\(store.dashboard.metrics.cacheHitRatePercent)%"
                    )
                }
            }
            .agCard(cornerRadius: 22, padding: 16)

            // Per-model breakdown cards
            ForEach(store.dashboard.models) { model in
                modelRowCard(model)
            }
        }
    }

    private func miniStat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(AGTheme.secondaryText)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(AGTheme.primaryText)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AGTheme.nestedCardBackground)
        )
    }

    private func modelRowCard(_ model: ModelStat) -> some View {
        let ratio = CGFloat(model.tokens) / CGFloat(maxTokens)
        let isDefaultSelected = store.selectedModelId == model.id

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(model.displayName)
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(AGTheme.primaryText)
                        if isDefaultSelected {
                            Text("当前默认")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(AGTheme.activeBlueText)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(AGTheme.softBlueFill, in: Capsule())
                        }
                    }
                    Text(model.provider == "gemini" ? "Gemini 配额池" : "Claude / GPT 配额池")
                        .font(.system(size: 12))
                        .foregroundStyle(AGTheme.secondaryText)
                }

                Spacer()

                Button {
                    store.selectedModelId = model.id
                    store.showToast("已切换默认模型为 \(model.displayName)")
                } label: {
                    Text(isDefaultSelected ? "已选用" : "设为默认")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isDefaultSelected ? AGTheme.mintPillText : AGTheme.activeBlueText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(isDefaultSelected ? AGTheme.mintPillFill : AGTheme.softBlueFill)
                        )
                }
                .buttonStyle(.plain)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AGTheme.progressTrack)
                    Capsule()
                        .fill(model.provider == "gemini" ? AGTheme.primaryBlue : Color(red: 0.48, green: 0.42, blue: 0.94))
                        .frame(width: max(model.tokens > 0 ? 6 : 0, geo.size.width * ratio))
                }
            }
            .frame(height: 6)

            HStack(spacing: 14) {
                Label("\(AGFormatters.formatGroupedInt(model.calls)) 次调用", systemImage: "arrow.triangle.2.circlepath")
                Label(AGFormatters.formatTokenCountCN(model.tokens), systemImage: "sparkles")
                Spacer()
                if model.cacheHitRatePercent > 0 {
                    Text("缓存 \(model.cacheHitRatePercent)%")
                        .foregroundStyle(AGTheme.mintPillText)
                        .fontWeight(.semibold)
                }
                if model.avgLatencyMs > 0 {
                    Text(String(format: "%.2fs", Double(model.avgLatencyMs) / 1000.0))
                        .foregroundStyle(AGTheme.secondaryText)
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(AGTheme.secondaryText)
            .monospacedDigit()
        }
        .agCard(cornerRadius: 20, padding: 15)
    }
}
