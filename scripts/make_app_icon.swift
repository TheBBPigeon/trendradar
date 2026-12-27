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

let brandPink: [CGFloat] = [0.984, 0.447, 0.600]
let brandBlue: [CGFloat] = [0.0, 0.682, 0.925]

func brandGradient(alpha: CGFloat) -> CGGradient {
    CGGradient(
        colorsSpace: colorSpace,
        colors: [
            color(brandPink[0], brandPink[1], brandPink[2], alpha),
            color(brandBlue[0], brandBlue[1], brandBlue[2], alpha),
        ] as CFArray,
        locations: [0, 1]
    )!
}

func fillWithBrand(_ path: CGPath, alpha: CGFloat) {
    context.saveGState()
    context.beginPath()
    context.addPath(path)
    context.clip()
    context.drawLinearGradient(
        brandGradient(alpha: alpha),
        start: CGPoint(x: 120, y: 940),
        end: CGPoint(x: 900, y: 100),
        options: []
    )
    context.restoreGState()
    context.beginPath()
}

func strokeWithBrand(_ path: CGPath, lineWidth: CGFloat, alpha: CGFloat) {
    context.saveGState()
    context.beginPath()
    context.addPath(path)
    context.setLineWidth(lineWidth)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.replacePathWithStrokedPath()
    context.clip()
    context.drawLinearGradient(
        brandGradient(alpha: alpha),
        start: CGPoint(x: 120, y: 940),
        end: CGPoint(x: 900, y: 100),
        options: []
    )
    context.restoreGState()
    context.beginPath()
}

// Deep blue-black gradient with a pink-to-blue night glow.
let background = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.027, 0.035, 0.071), color(0.055, 0.071, 0.129), color(0.125, 0.059, 0.133)] as CFArray,
    locations: [0, 0.56, 1]
)!
context.drawLinearGradient(background, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size, y: size), options: [])

let pinkGlow = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.984, 0.447, 0.600, 0.30), color(0.984, 0.447, 0.600, 0.0)] as CFArray,
    locations: [0, 1]
)!
context.drawRadialGradient(
    pinkGlow,
    startCenter: CGPoint(x: 770, y: 790), startRadius: 20,
    endCenter: CGPoint(x: 770, y: 790), endRadius: 540,
    options: [.drawsBeforeStartLocation]
)

let blueGlow = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.0, 0.682, 0.925, 0.24), color(0.0, 0.682, 0.925, 0.0)] as CFArray,
    locations: [0, 1]
)!
context.drawRadialGradient(
    blueGlow,
    startCenter: CGPoint(x: 210, y: 250), startRadius: 20,
    endCenter: CGPoint(x: 210, y: 250), endRadius: 520,
    options: [.drawsBeforeStartLocation]
)

let center = CGPoint(x: 512, y: 512)

// Concentric radar rings.
for (index, radius) in [360.0, 252.0, 144.0].enumerated() {
    let alpha: CGFloat = index == 0 ? 0.62 : 0.40
    let ring = CGPath(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), transform: nil)
    strokeWithBrand(ring, lineWidth: index == 0 ? 17 : 12, alpha: alpha)
}

// Crosshair.
let crosshair = CGMutablePath()
crosshair.move(to: CGPoint(x: center.x - 360, y: center.y))
crosshair.addLine(to: CGPoint(x: center.x + 360, y: center.y))
crosshair.move(to: CGPoint(x: center.x, y: center.y - 360))
crosshair.addLine(to: CGPoint(x: center.x, y: center.y + 360))
strokeWithBrand(crosshair, lineWidth: 7, alpha: 0.16)

// Sweep wedge toward the upper right.
let wedge = CGMutablePath()
wedge.move(to: center)
wedge.addArc(center: center, radius: 360, startAngle: CGFloat(25) * .pi / 180, endAngle: CGFloat(56) * .pi / 180, clockwise: false)
wedge.closeSubpath()
fillWithBrand(wedge, alpha: 0.20)

// Sweep line.
let sweep = CGMutablePath()
sweep.move(to: center)
sweep.addLine(to: CGPoint(x: center.x + 318, y: center.y + 191))
strokeWithBrand(sweep, lineWidth: 20, alpha: 1)

// Signal dots.
context.setFillColor(color(brandPink[0], brandPink[1], brandPink[2]))
context.fillEllipse(in: CGRect(x: center.x + 222 - 25, y: center.y + 265 - 25, width: 50, height: 50))
context.setFillColor(color(brandBlue[0], brandBlue[1], brandBlue[2]))
context.fillEllipse(in: CGRect(x: center.x - 21, y: center.y - 21, width: 42, height: 42))

// Subtle top-left corner highlight.
let foreground = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(1, 1, 1, 0.08), color(1, 1, 1, 0.0)] as CFArray,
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
