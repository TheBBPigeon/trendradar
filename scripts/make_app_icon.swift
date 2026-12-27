import Foundation
import CoreGraphics
import ImageIO

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r, g, b, a])!
}

let rect = CGRect(x: 0, y: 0, width: size, height: size)

// Deep green-black gradient.
let background = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.024, 0.075, 0.052), color(0.039, 0.129, 0.093), color(0.075, 0.208, 0.157)] as CFArray,
    locations: [0, 0.55, 1]
)!
context.drawLinearGradient(background, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size, y: size), options: [])

// Lime glow in the upper right.
let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.84, 1.0, 0.42, 0.24), color(0.84, 1.0, 0.42, 0.0)] as CFArray,
    locations: [0, 1]
)!
context.drawRadialGradient(
    glow,
    startCenter: CGPoint(x: 760, y: 740), startRadius: 20,
    endCenter: CGPoint(x: 760, y: 740), endRadius: 540,
    options: []
)

let center = CGPoint(x: 512, y: 512)

// Concentric radar rings.
for (index, radius) in [360.0, 252.0, 144.0].enumerated() {
    let alpha: CGFloat = index == 0 ? 0.55 : 0.38
    context.setStrokeColor(color(0.86, 1.0, 0.47, alpha))
    context.setLineWidth(index == 0 ? 17 : 12)
    context.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
}

// Crosshair.
context.setStrokeColor(color(0.86, 1.0, 0.47, 0.16))
context.setLineWidth(7)
context.move(to: CGPoint(x: center.x - 360, y: center.y))
context.addLine(to: CGPoint(x: center.x + 360, y: center.y))
context.move(to: CGPoint(x: center.x, y: center.y - 360))
context.addLine(to: CGPoint(x: center.x, y: center.y + 360))
context.strokePath()

// Sweep wedge toward the upper right.
let wedge = CGMutablePath()
wedge.move(to: center)
wedge.addArc(center: center, radius: 360, startAngle: CGFloat(25) * .pi / 180, endAngle: CGFloat(56) * .pi / 180, clockwise: false)
wedge.closeSubpath()
context.addPath(wedge)
context.setFillColor(color(0.86, 1.0, 0.47, 0.22))
context.fillPath()

// Sweep line.
context.setStrokeColor(color(0.86, 1.0, 0.47, 1.0))
context.setLineWidth(20)
context.setLineCap(.round)
context.move(to: center)
context.addLine(to: CGPoint(x: center.x + 318, y: center.y + 191))
context.strokePath()

// Signal dots.
context.setFillColor(color(0.86, 1.0, 0.47, 1.0))
context.fillEllipse(in: CGRect(x: center.x + 222 - 25, y: center.y + 265 - 25, width: 50, height: 50))
context.fillEllipse(in: CGRect(x: center.x - 21, y: center.y - 21, width: 42, height: 42))

// Subtle top-left corner highlight.
let foreground = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(1, 1, 1, 0.10), color(1, 1, 1, 0.0)] as CFArray,
    locations: [0, 1]
)!
context.drawRadialGradient(foreground, startCenter: CGPoint(x: 0, y: size), startRadius: 0,
                           endCenter: CGPoint(x: 0, y: size), endRadius: 520, options: [])

guard let image = context.makeImage() else { exit(1) }
let outputURL = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "AppIcon.png")
guard let destination = CGImageDestinationCreateWithURL(outputURL as CFURL, "public.png" as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { exit(1) }
print("wrote \(outputURL.path) (\(size)x\(size))")
