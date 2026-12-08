import SwiftUI

enum AppTheme {
    // Background & Surfaces
    static let pageBackground = LinearGradient(
        colors: [
            Color(hex: "F1F4FA"),
            Color(hex: "F6F7FB"),
            Color(hex: "EEF2F9")
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    static let cardBackground = Color.white
    static let subCardBackground = Color(hex: "F7F8FC")
    static let pillBackground = Color.white
    static let pillSelectedFill = Color(hex: "E9F0FF")

    // Brand & Accent
    static let primaryBlue = Color(hex: "4B7BF5")
    static let primaryBlueLight = Color(hex: "6C95FF")
    static let statusGreen = Color(hex: "34C759")
    static let statusGreenText = Color(hex: "229A5C")
    static let statusGreenBg = Color(hex: "E8F8EE")
    static let warningOrange = Color(hex: "F59E0B")
    static let warningOrangeBg = Color(hex: "FEF3C7")
    static let dangerRed = Color(hex: "EF4444")
    static let dangerRedBg = Color(hex: "FEE2E2")

    // Text
    static let textPrimary = Color(hex: "181B24")
    static let textSecondary = Color(hex: "7E869A")
    static let textTertiary = Color(hex: "A3AAB9")

    // Heatmap 5-level blue palette
    static let heatmapLevels: [Color] = [
        Color(hex: "F0F2F6"), // 0: empty
        Color(hex: "CBE0FF"), // 1: low
        Color(hex: "94BEFF"), // 2: medium-low
        Color(hex: "5E96F7"), // 3: medium-high
        Color(hex: "3478F6")  // 4: high
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (255, 255, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

struct SoftCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppTheme.cardBackground)
                    .shadow(color: Color(hex: "1A2440").opacity(0.045), radius: 14, x: 0, y: 6)
            )
    }
}

extension View {
    func softCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(SoftCardModifier(cornerRadius: cornerRadius))
    }
}

struct AntigravityLogoMark: View {
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)

            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                var path = Path()
                path.move(to: CGPoint(x: w * 0.24, y: h * 0.78))
                path.addQuadCurve(
                    to: CGPoint(x: w * 0.50, y: h * 0.22),
                    control: CGPoint(x: w * 0.36, y: h * 0.34)
                )
                path.addQuadCurve(
                    to: CGPoint(x: w * 0.76, y: h * 0.78),
                    control: CGPoint(x: w * 0.64, y: h * 0.34)
                )

                let gradient = Gradient(colors: [
                    Color(hex: "4285F4"),
                    Color(hex: "7B61FF"),
                    Color(hex: "34A853"),
                    Color(hex: "4B7BF5")
                ])
                context.stroke(
                    path,
                    with: .linearGradient(
                        gradient,
                        startPoint: CGPoint(x: w * 0.2, y: h * 0.8),
                        endPoint: CGPoint(x: w * 0.8, y: h * 0.2)
                    ),
                    style: StrokeStyle(lineWidth: w * 0.14, lineCap: .round, lineJoin: .round)
                )

                var bridge = Path()
                bridge.move(to: CGPoint(x: w * 0.34, y: h * 0.60))
                bridge.addQuadCurve(
                    to: CGPoint(x: w * 0.66, y: h * 0.60),
                    control: CGPoint(x: w * 0.50, y: h * 0.50)
                )
                context.stroke(
                    bridge,
                    with: .color(Color(hex: "4B7BF5").opacity(0.65)),
                    style: StrokeStyle(lineWidth: w * 0.08, lineCap: .round)
                )
            }
            .padding(size * 0.14)
        }
        .frame(width: size, height: size)
    }
}
