import AppKit

// Draws the Dayline app icon: the sun travelling across its arc above the horizon line.
// The geometry matches DaylineMark.swift and landing/assets/favicon.svg.

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
// Draw in a top-left coordinate space. Shadow offsets stay in the unflipped base space.
context.translateBy(x: 0, y: CGFloat(size))
context.scaleBy(x: 1, y: -1)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255, alpha: alpha
    )
}

func gradient(_ stops: [(UInt32, CGFloat, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: stops.map { color($0.0, $0.1) } as CFArray, locations: stops.map(\.2))!
}

let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let silhouette = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
let horizon: CGFloat = 614
let center = CGPoint(x: 512, y: horizon)
let radius: CGFloat = 192
let stroke: CGFloat = 44
let sunDegrees = 115.0
let sunRadius: CGFloat = 56

func point(_ degrees: Double) -> CGPoint {
    let angle = degrees * .pi / 180
    return CGPoint(x: center.x - radius * cos(angle), y: center.y - radius * sin(angle))
}

func arc(_ from: Double, _ to: Double) -> CGPath {
    let path = CGMutablePath()
    let steps = 160
    for step in 0...steps {
        let p = point(from + (to - from) * Double(step) / Double(steps))
        if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    return path
}

func strokeShape(_ path: CGPath, width: CGFloat = stroke) -> CGPath {
    path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
}

let sun = point(sunDegrees)

// Tile and drop shadow
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.38))
context.addPath(silhouette)
context.setFillColor(color(0x0a1f21))
context.fillPath()
context.restoreGState()

context.saveGState()
context.addPath(silhouette)
context.clip()

// Sky
context.drawLinearGradient(
    gradient([(0x081a22, 1, 0), (0x123a40, 1, 0.5), (0x36605a, 1, 1)]),
    start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: horizon), options: [.drawsBeforeStartLocation]
)
context.saveGState()
context.clip(to: CGRect(x: 100, y: 100, width: 824, height: horizon - 100))
context.drawRadialGradient(
    gradient([(0x70e0c7, 0.16, 0), (0x70e0c7, 0, 1)]),
    startCenter: CGPoint(x: 230, y: 170), startRadius: 0,
    endCenter: CGPoint(x: 230, y: 170), endRadius: 520, options: []
)
context.drawRadialGradient(
    gradient([(0xffc9a6, 0.92, 0), (0xf4a98d, 0.4, 0.38), (0xe89a8c, 0.1, 0.72), (0xe89a8c, 0, 1)]),
    startCenter: CGPoint(x: sun.x - 24, y: horizon), startRadius: 0,
    endCenter: CGPoint(x: sun.x - 24, y: horizon), endRadius: 520, options: []
)
context.restoreGState()

// Sea
context.drawLinearGradient(
    gradient([(0x0c2e2b, 1, 0), (0x051413, 1, 1)]),
    start: CGPoint(x: 512, y: horizon), end: CGPoint(x: 512, y: 924), options: [.drawsAfterEndLocation]
)
context.saveGState()
context.clip(to: CGRect(x: 100, y: horizon, width: 824, height: 924 - horizon))
context.drawRadialGradient(
    gradient([(0xf4b39c, 0.3, 0), (0xf4b39c, 0, 1)]),
    startCenter: CGPoint(x: sun.x - 24, y: horizon), startRadius: 0,
    endCenter: CGPoint(x: sun.x - 24, y: horizon), endRadius: 300, options: []
)
for index in 0..<4 {
    let i = CGFloat(index)
    let width = 176 - i * 38
    let glint = CGRect(x: sun.x - 12 - width / 2, y: horizon + 54 + i * 44, width: width, height: 11)
    context.addPath(CGPath(roundedRect: glint, cornerWidth: 5.5, cornerHeight: 5.5, transform: nil))
    context.setFillColor(color(0xffcfb0, 0.62 - i * 0.14))
    context.fillPath()
}
context.restoreGState()

// Faint full-width horizon
context.setFillColor(color(0x9ff0dc, 0.22))
context.fill(CGRect(x: 100, y: horizon - 1.5, width: 824, height: 3))

// Remaining arc of the day
context.addPath(strokeShape(arc(sunDegrees, 180)))
context.setFillColor(color(0xffffff, 0.17))
context.fillPath()

// Horizon line
let line = CGMutablePath()
line.move(to: CGPoint(x: 268.8, y: horizon))
line.addLine(to: CGPoint(x: 755.2, y: horizon))
context.saveGState()
context.setShadow(offset: .zero, blur: 36, color: color(0x70e0c7, 0.65))
context.addPath(strokeShape(line))
context.setFillColor(color(0x70e0c7))
context.fillPath()
context.restoreGState()
context.saveGState()
context.addPath(strokeShape(line))
context.clip()
context.drawLinearGradient(
    gradient([(0x5fd3b9, 1, 0), (0xb6f5e1, 1, 0.5), (0x5fd3b9, 1, 1)]),
    start: CGPoint(x: 268, y: horizon), end: CGPoint(x: 756, y: horizon), options: []
)
context.restoreGState()

// Elapsed arc: mint at sunrise, warming toward the sun
let elapsed = strokeShape(arc(0, sunDegrees))
context.saveGState()
context.setShadow(offset: .zero, blur: 30, color: color(0x70e0c7, 0.5))
context.addPath(elapsed)
context.setFillColor(color(0x8fe8cf))
context.fillPath()
context.restoreGState()
context.saveGState()
context.addPath(elapsed)
context.clip()
context.drawLinearGradient(
    gradient([(0x70e0c7, 1, 0), (0xc9eed6, 1, 0.55), (0xf6bea2, 1, 1)]),
    start: point(0), end: CGPoint(x: sun.x + 30, y: sun.y), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)
context.restoreGState()

// Sun
context.drawRadialGradient(
    gradient([(0xffd6b8, 0.75, 0), (0xf4b39c, 0.25, 0.45), (0xf4b39c, 0, 1)]),
    startCenter: sun, startRadius: 0, endCenter: sun, endRadius: sunRadius * 3.4, options: []
)
context.saveGState()
context.addEllipse(in: CGRect(x: sun.x - sunRadius, y: sun.y - sunRadius, width: sunRadius * 2, height: sunRadius * 2))
context.clip()
context.drawRadialGradient(
    gradient([(0xfffaf3, 1, 0), (0xfbd9bf, 1, 0.55), (0xf2a585, 1, 1)]),
    startCenter: CGPoint(x: sun.x - 16, y: sun.y - 18), startRadius: 0,
    endCenter: sun, endRadius: sunRadius, options: [.drawsAfterEndLocation]
)
context.restoreGState()

// Glass sheen and rim
context.drawLinearGradient(
    gradient([(0xffffff, 0.08, 0), (0xffffff, 0, 1)]),
    start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 470), options: []
)
context.addPath(silhouette)
context.setStrokeColor(color(0xffffff, 0.16))
context.setLineWidth(4)
context.strokePath()
context.restoreGState()

let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
