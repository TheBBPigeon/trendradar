import SwiftUI

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

enum RadarTheme {
    static let background = Color(hex: 0x06110D)
    static let backgroundDeep = Color(hex: 0x030906)
    static let surface = Color(hex: 0x0F2019)
    static let surfaceHigh = Color(hex: 0x152C22)
    static let line = Color.white.opacity(0.085)
    static let text = Color(hex: 0xF3F8EF)
    static let secondary = Color(hex: 0xA4B6AA)
    static let muted = Color(hex: 0x718579)
    static let accent = Color(hex: 0xD5FF6A)
    static let accentInk = Color(hex: 0x0B160F)
    static let teal = Color(hex: 0x76E7D4)
    static let orange = Color(hex: 0xFFB55E)
    static let red = Color(hex: 0xFF8179)
    static let green = Color(hex: 0xB2F58A)
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [RadarTheme.backgroundDeep, RadarTheme.background, Color(hex: 0x0B2118)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(
                    RadialGradient(
                        colors: [RadarTheme.accent.opacity(0.14), RadarTheme.accent.opacity(0.0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 190
                    )
                )
                .frame(width: 380, height: 380)
                .offset(x: 152, y: -330)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [RadarTheme.teal.opacity(0.08), RadarTheme.teal.opacity(0.0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 160
                    )
                )
                .frame(width: 320, height: 320)
                .offset(x: -180, y: 320)
        }
        .ignoresSafeArea()
    }
}

struct RadarMark: View {
    var size: CGFloat = 44
    var tint: Color = RadarTheme.accent
    var lineWidth: CGFloat = 1.2

    var body: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let maxRadius = min(canvasSize.width, canvasSize.height) / 2 - 2

            for factor in [1.0, 0.68, 0.36] {
                let radius = maxRadius * factor
                let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(tint.opacity(0.32 + 0.2 * (1 - factor))), lineWidth: lineWidth)
            }

            var cross = Path()
            cross.move(to: CGPoint(x: center.x - maxRadius, y: center.y))
            cross.addLine(to: CGPoint(x: center.x + maxRadius, y: center.y))
            cross.move(to: CGPoint(x: center.x, y: center.y - maxRadius))
            cross.addLine(to: CGPoint(x: center.x, y: center.y + maxRadius))
            context.stroke(cross, with: .color(tint.opacity(0.18)), lineWidth: 0.8)

            var sweep = Path()
            sweep.move(to: center)
            sweep.addLine(to: CGPoint(x: center.x + maxRadius * 0.92, y: center.y - maxRadius * 0.48))
            context.stroke(sweep, with: .color(tint.opacity(0.9)), lineWidth: 1.8)

            var wedge = Path()
            wedge.move(to: center)
            wedge.addArc(center: center, radius: maxRadius * 0.86,
                         startAngle: .degrees(-27.5), endAngle: .degrees(0),
                         clockwise: false)
            wedge.closeSubpath()
            context.fill(wedge, with: .color(tint.opacity(0.16)))

            let dot = CGRect(x: center.x + maxRadius * 0.50 - 3, y: center.y - maxRadius * 0.62 - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: dot), with: .color(tint))
            context.fill(Path(ellipseIn: CGRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5)), with: .color(tint))
        }
        .frame(width: size, height: size)
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct RadarCardModifier: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = 22
    var fill: Color = RadarTheme.surface.opacity(0.93)

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .stroke(RadarTheme.line, lineWidth: 1)
                    )
            )
    }
}

extension View {
    func radarCard(padding: CGFloat = 16, radius: CGFloat = 22, fill: Color = RadarTheme.surface.opacity(0.93)) -> some View {
        modifier(RadarCardModifier(padding: padding, radius: radius, fill: fill))
    }
}

extension Date {
    var radarDateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM月dd日 HH:mm"
        return formatter.string(from: self)
    }

    var radarShortDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: self)
    }
}

extension Int {
    var radarCompact: String {
        let value = Double(self)
        if value >= 100_000_000 { return String(format: "%.1f亿", value / 100_000_000) }
        if value >= 10_000 { return String(format: "%.1f万", value / 10_000) }
        return "\(self)"
    }
}

extension Double {
    var radarScoreText: String {
        String(format: "%.0f", self.rounded())
    }

    var radarPercentText: String {
        String(format: "%.0f%%", self * 100)
    }
}
