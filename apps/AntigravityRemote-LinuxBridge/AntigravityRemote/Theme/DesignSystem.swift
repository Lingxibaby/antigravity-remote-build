import SwiftUI

enum AGTheme {
    // Soft light canvas matching the reference UI
    static let canvasBackground = Color(red: 0.949, green: 0.957, blue: 0.973) // #F2F4F8
    static let cardBackground = Color.white
    static let nestedCardBackground = Color(red: 0.965, green: 0.970, blue: 0.982) // #F6F7FA
    static let pillBackground = Color.white

    // Brand blues
    static let primaryBlue = Color(red: 0.298, green: 0.478, blue: 0.953) // #4C7AF3
    static let activeBlueText = Color(red: 0.235, green: 0.431, blue: 0.945) // #3C6EF1
    static let softBlueFill = Color(red: 0.914, green: 0.941, blue: 0.996) // #E9F0FE
    static let sendDisabledBlue = Color(red: 0.788, green: 0.843, blue: 0.969) // #C9D7F7

    // Status greens
    static let onlineGreen = Color(red: 0.220, green: 0.757, blue: 0.416) // #38C16A
    static let mintPillFill = Color(red: 0.898, green: 0.969, blue: 0.925) // #E5F7EC
    static let mintPillText = Color(red: 0.145, green: 0.624, blue: 0.341) // #259F57

    // Warnings / Errors
    static let warningAmber = Color(red: 0.918, green: 0.580, blue: 0.125)
    static let warningFill = Color(red: 0.996, green: 0.953, blue: 0.878)
    static let dangerRed = Color(red: 0.894, green: 0.278, blue: 0.294)
    static let dangerFill = Color(red: 0.996, green: 0.910, blue: 0.914)

    // Typography inks
    static let primaryText = Color(red: 0.098, green: 0.118, blue: 0.165) // #191E2A
    static let secondaryText = Color(red: 0.455, green: 0.494, blue: 0.569) // #747E91
    static let tertiaryText = Color(red: 0.616, green: 0.651, blue: 0.714) // #9DA6B6

    // Borders & Tracks
    static let subtleBorder = Color.black.opacity(0.05)
    static let progressTrack = Color(red: 0.882, green: 0.898, blue: 0.929) // #E1E5ED

    // Heatmap 6 levels (0 = empty -> 5 = intense blue)
    static func heatmapColor(level: Int) -> Color {
        switch level {
        case 0: return Color(red: 0.929, green: 0.933, blue: 0.945) // #EDEEF1
        case 1: return Color(red: 0.796, green: 0.859, blue: 0.988) // #CBDBFC
        case 2: return Color(red: 0.608, green: 0.737, blue: 0.984) // #9BBCFB
        case 3: return Color(red: 0.431, green: 0.616, blue: 0.973) // #6E9DF8
        case 4: return Color(red: 0.310, green: 0.514, blue: 0.957) // #4F83F4
        default: return Color(red: 0.216, green: 0.580, blue: 0.933) // #3794EE
        }
    }
}

struct AGCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AGTheme.cardBackground)
                    .shadow(color: Color.black.opacity(0.032), radius: 12, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.9), lineWidth: 0.8)
            )
    }
}

struct AGLiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 28

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.76),
                                    Color.white.opacity(0.56)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                Color.white.opacity(0.35),
                                Color.black.opacity(0.06)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )
            )
            .shadow(color: Color.black.opacity(0.085), radius: 22, x: 0, y: 10)
    }
}

extension View {
    func agCard(cornerRadius: CGFloat = 22, padding: CGFloat = 16) -> some View {
        modifier(AGCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func agLiquidGlass(cornerRadius: CGFloat = 28) -> some View {
        modifier(AGLiquidGlassModifier(cornerRadius: cornerRadius))
    }
}

enum AGFormatters {
    static func formatTokenCountCN(_ tokens: Int) -> String {
        let value = Double(tokens)
        if value >= 100_000_000 {
            return String(format: "%.2f 亿", value / 100_000_000.0)
        } else if value >= 10_000 {
            return String(format: "%.1f 万", value / 10_000.0)
        } else {
            return formatGroupedInt(tokens)
        }
    }

    static func formatGroupedInt(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func formatCountdownCN(_ seconds: Int) -> String {
        guard seconds > 0 else { return "即将重置" }
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        if days > 0 {
            return "\(days)天 \(hours)小时后重置"
        } else if hours > 0 {
            return "\(hours)小时 \(minutes)分钟后重置"
        } else {
            return "\(max(1, minutes))分钟后重置"
        }
    }

    static func formatRelativeTimeCN(_ isoString: String) -> String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = parser.date(from: isoString)
        if date == nil {
            parser.formatOptions = [.withInternetDateTime]
            date = parser.date(from: isoString)
        }
        guard let target = date else { return "刚刚" }
        let diff = Int(Date().timeIntervalSince(target))
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(diff / 60) 分钟前" }
        if diff < 86400 { return "\(diff / 3600) 小时前" }
        return "\(diff / 86400) 天前"
    }
}
