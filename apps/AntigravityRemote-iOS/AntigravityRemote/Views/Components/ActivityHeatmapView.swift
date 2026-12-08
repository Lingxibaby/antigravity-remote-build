import SwiftUI

struct ActivityHeatmapView: View {
    let cells: [HeatmapCell]
    @State private var selectedCell: HeatmapCell?

    private let weeks = 26
    private let days = 7

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "square.grid.3x3.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                    Text("近 26 周活动热力图")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                }

                Spacer()

                HStack(spacing: 4) {
                    Text("少")
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textTertiary)
                    ForEach(0..<5, id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(AppTheme.heatmapLevels[level])
                            .frame(width: 9, height: 9)
                    }
                    Text("多")
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textTertiary)
                }
            }

            GeometryReader { geo in
                let spacing: CGFloat = 3
                let cellSize = max(6, (geo.size.width - spacing * CGFloat(weeks - 1)) / CGFloat(weeks))

                HStack(spacing: spacing) {
                    ForEach(0..<weeks, id: \.self) { w in
                        VStack(spacing: spacing) {
                            ForEach(0..<days, id: \.self) { d in
                                let cell = cellFor(week: w, day: d)
                                let isSelected = selectedCell?.id == cell?.id
                                RoundedRectangle(cornerRadius: 2.8, style: .continuous)
                                    .fill(AppTheme.heatmapLevels[min(4, max(0, cell?.level ?? 0))])
                                    .frame(width: cellSize, height: cellSize)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 2.8, style: .continuous)
                                            .stroke(AppTheme.primaryBlue, lineWidth: isSelected ? 1.5 : 0)
                                    )
                                    .onTapGesture {
                                        withAnimation(.easeInOut(duration: 0.15)) {
                                            selectedCell = (isSelected ? nil : cell)
                                        }
                                    }
                            }
                        }
                    }
                }
            }
            .frame(height: 92)

            if let cell = selectedCell {
                HStack(spacing: 8) {
                    Circle()
                        .fill(AppTheme.heatmapLevels[min(4, max(0, cell.level))])
                        .frame(width: 8, height: 8)
                    Text("\(cell.dateString) · \(cell.sessionCount) 次会话 · \(formatTokens(cell.tokens)) Tokens")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(AppTheme.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.subCardBackground)
                .clipShape(Capsule())
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(18)
        .softCard(cornerRadius: 22)
    }

    private func cellFor(week: Int, day: Int) -> HeatmapCell? {
        cells.first(where: { $0.weekIndex == week && $0.dayOfWeek == day })
    }

    private func formatTokens(_ value: Int) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", Double(value) / 1_000_000.0)
        } else if value >= 1_000 {
            return String(format: "%.1fK", Double(value) / 1_000.0)
        }
        return "\(value)"
    }
}
