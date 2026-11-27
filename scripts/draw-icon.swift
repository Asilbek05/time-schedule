import AppKit

let size = 1024
let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
let tile = CGRect(x: 106, y: 106, width: 812, height: 812)
let silhouette = CGPath(roundedRect: tile, cornerWidth: 192, cornerHeight: 192, transform: nil)

context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -22), blur: 40, color: NSColor.black.withAlphaComponent(0.4).cgColor)
context.addPath(silhouette)
context.setFillColor(red: 0.23, green: 0.56, blue: 0.47, alpha: 1)
context.fillPath()
context.restoreGState()

context.saveGState()
context.addPath(silhouette)
context.clip()
let gradient = CGGradient(
    colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
    colors: [
        CGColor(red: 0.75, green: 0.96, blue: 0.88, alpha: 1),
        CGColor(red: 0.35, green: 0.72, blue: 0.60, alpha: 1)
    ] as CFArray, locations: [0, 1]
)!
context.drawLinearGradient(gradient, start: CGPoint(x: 200, y: 900), end: CGPoint(x: 830, y: 140), options: [])
context.restoreGState()

context.setStrokeColor(red: 0.05, green: 0.15, blue: 0.18, alpha: 1)
context.setLineWidth(42)
context.strokeEllipse(in: CGRect(x: 303, y: 303, width: 418, height: 418))
context.setLineWidth(44)
context.setLineCap(.round)
context.setLineJoin(.round)
context.move(to: CGPoint(x: 512, y: 624))
context.addLine(to: CGPoint(x: 512, y: 512))
context.addLine(to: CGPoint(x: 592, y: 461))
context.strokePath()

let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
