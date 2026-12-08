import SwiftUI

/// Vector rendering of the Antigravity stylized 'A' arc icon shown in the header.
struct AntigravityLogoView: View {
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.06), radius: 5, x: 0, y: 2)

            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let strokeW = w * 0.145

                // Stylized inverted-V / gravity-arc path
                var arcPath = Path()
                arcPath.move(to: CGPoint(x: w * 0.24, y: h * 0.77))
                arcPath.addCurve(
                    to: CGPoint(x: w * 0.50, y: h * 0.23),
                    control1: CGPoint(x: w * 0.34, y: h * 0.52),
                    control2: CGPoint(x: w * 0.43, y: h * 0.23)
                )
                arcPath.addCurve(
                    to: CGPoint(x: w * 0.76, y: h * 0.77),
                    control1: CGPoint(x: w * 0.57, y: h * 0.23),
                    control2: CGPoint(x: w * 0.66, y: h * 0.52)
                )

                // Soft crossbar wave inside the arc
                var innerArc = Path()
                innerArc.move(to: CGPoint(x: w * 0.33, y: h * 0.62))
                innerArc.addQuadCurve(
                    to: CGPoint(x: w * 0.67, y: h * 0.62),
                    control: CGPoint(x: w * 0.50, y: h * 0.49)
                )

                let gradient = Gradient(stops: [
                    .init(color: Color(red: 0.259, green: 0.522, blue: 0.957), location: 0.00), // Blue
                    .init(color: Color(red: 0.204, green: 0.659, blue: 0.325), location: 0.34), // Green
                    .init(color: Color(red: 0.984, green: 0.737, blue: 0.020), location: 0.66), // Yellow
                    .init(color: Color(red: 0.918, green: 0.263, blue: 0.208), location: 1.00)  // Red
                ])

                let shading = GraphicsContext.Shading.linearGradient(
                    gradient,
                    startPoint: CGPoint(x: w * 0.20, y: h * 0.80),
                    endPoint: CGPoint(x: w * 0.80, y: h * 0.25)
                )

                context.stroke(
                    arcPath,
                    with: shading,
                    style: StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round)
                )
                context.stroke(
                    innerArc,
                    with: .color(Color(red: 0.259, green: 0.522, blue: 0.957).opacity(0.85)),
                    style: StrokeStyle(lineWidth: strokeW * 0.68, lineCap: .round)
                )
            }
            .padding(size * 0.10)
        }
        .frame(width: size, height: size)
    }
}
