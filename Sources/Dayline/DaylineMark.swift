import AppKit
import SwiftUI

/// The Dayline mark: the sun travelling along its arc above the horizon line.
/// Coordinates are fractions of the icon tile and match scripts/draw-icon.swift.
enum DaylineMark {
    static let horizon: CGFloat = 0.6238
    static let lineStart: CGFloat = 0.2049
    static let lineEnd: CGFloat = 0.7951
    static let radius: CGFloat = 0.2330
    static let stroke: CGFloat = 0.0534
    static let sunRadius: CGFloat = 0.068
    static let sunDegrees = 115.0

    /// A point on the sun's arc. 0° is sunrise on the left, 180° is sunset on the right.
    static func point(_ degrees: Double, center: CGPoint, radius: CGFloat) -> CGPoint {
        let angle = degrees * .pi / 180
        return CGPoint(x: center.x - radius * cos(angle), y: center.y - radius * sin(angle))
    }

    static func arc(from: Double, to: Double, center: CGPoint, radius: CGFloat) -> Path {
        Path { path in
            let steps = 48
            for step in 0...steps {
                let p = point(from + (to - from) * Double(step) / Double(steps), center: center, radius: radius)
                if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
    }

    /// Template image for the menu bar, drawn at 18 × 18 points.
    static let menuBarImage: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let center = CGPoint(x: 9, y: 12.6)
            let radius: CGFloat = 6.2
            let sun = point(sunDegrees, center: center, radius: radius)
            context.setLineCap(.round)
            context.setStrokeColor(NSColor.black.cgColor)

            context.setLineWidth(1.7)
            context.move(to: CGPoint(x: 1.6, y: center.y))
            context.addLine(to: CGPoint(x: 16.4, y: center.y))
            context.strokePath()

            context.setLineWidth(1.5)
            context.addPath(arc(from: 0, to: sunDegrees, center: center, radius: radius).cgPath)
            context.strokePath()
            context.setStrokeColor(NSColor.black.withAlphaComponent(0.45).cgColor)
            context.addPath(arc(from: sunDegrees, to: 180, center: center, radius: radius).cgPath)
            context.strokePath()

            // Knock a gap around the sun so it reads as its own shape at small sizes.
            context.setBlendMode(.clear)
            context.fillEllipse(in: CGRect(x: sun.x - 2.8, y: sun.y - 2.8, width: 5.6, height: 5.6))
            context.setBlendMode(.normal)
            context.setFillColor(NSColor.black.cgColor)
            context.fillEllipse(in: CGRect(x: sun.x - 2, y: sun.y - 2, width: 4, height: 4))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Dayline"
        return image
    }()
}

/// The app icon drawn live, used as the logo inside the planner.
struct DaylineLogo: View {
    var size: CGFloat = 32

    private static let mint = Color(red: 0.44, green: 0.88, blue: 0.78)
    private static let mintLight = Color(red: 0.71, green: 0.96, blue: 0.88)
    private static let dawn = Color(red: 0.96, green: 0.70, blue: 0.61)
    private static let sunCore = Color(red: 1.0, green: 0.97, blue: 0.93)

    var body: some View {
        Canvas { context, canvas in
            let s = canvas.width
            let rect = CGRect(origin: .zero, size: canvas)
            let horizon = s * DaylineMark.horizon
            let center = CGPoint(x: s / 2, y: horizon)
            let radius = s * DaylineMark.radius
            let width = max(1.2, s * DaylineMark.stroke)
            let sun = DaylineMark.point(DaylineMark.sunDegrees, center: center, radius: radius)
            let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)

            context.clip(to: Path(roundedRect: rect, cornerRadius: s * 0.225, style: .continuous))
            context.fill(Path(rect), with: .linearGradient(
                Gradient(colors: [Color(red: 0.03, green: 0.10, blue: 0.13), Color(red: 0.21, green: 0.38, blue: 0.35)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)
            ))
            context.fill(Path(CGRect(x: 0, y: horizon, width: s, height: s - horizon)), with: .linearGradient(
                Gradient(colors: [Color(red: 0.05, green: 0.18, blue: 0.17), Color(red: 0.02, green: 0.08, blue: 0.07)]),
                startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: s)
            ))
            context.fill(Path(CGRect(x: 0, y: 0, width: s, height: horizon)), with: .radialGradient(
                Gradient(colors: [Self.dawn.opacity(0.85), Self.dawn.opacity(0.25), .clear]),
                center: CGPoint(x: sun.x - s * 0.03, y: horizon), startRadius: 0, endRadius: s * 0.62
            ))

            context.stroke(
                DaylineMark.arc(from: DaylineMark.sunDegrees, to: 180, center: center, radius: radius),
                with: .color(.white.opacity(0.2)), style: style
            )
            var glow = context
            glow.addFilter(.shadow(color: Self.mint.opacity(0.7), radius: s * 0.035))
            glow.stroke(
                Path { path in
                    path.move(to: CGPoint(x: s * DaylineMark.lineStart, y: horizon))
                    path.addLine(to: CGPoint(x: s * DaylineMark.lineEnd, y: horizon))
                },
                with: .linearGradient(
                    Gradient(colors: [Self.mint, Self.mintLight, Self.mint]),
                    startPoint: CGPoint(x: s * DaylineMark.lineStart, y: 0), endPoint: CGPoint(x: s * DaylineMark.lineEnd, y: 0)
                ),
                style: style
            )
            glow.stroke(
                DaylineMark.arc(from: 0, to: DaylineMark.sunDegrees, center: center, radius: radius),
                with: .linearGradient(
                    Gradient(colors: [Self.mint, Self.mintLight, Self.dawn]),
                    startPoint: DaylineMark.point(0, center: center, radius: radius), endPoint: sun
                ),
                style: style
            )

            let sunRadius = s * DaylineMark.sunRadius
            context.fill(
                Path(ellipseIn: CGRect(x: sun.x - sunRadius * 3, y: sun.y - sunRadius * 3, width: sunRadius * 6, height: sunRadius * 6)),
                with: .radialGradient(Gradient(colors: [Self.dawn.opacity(0.7), .clear]), center: sun, startRadius: 0, endRadius: sunRadius * 3)
            )
            context.fill(
                Path(ellipseIn: CGRect(x: sun.x - sunRadius, y: sun.y - sunRadius, width: sunRadius * 2, height: sunRadius * 2)),
                with: .radialGradient(
                    Gradient(colors: [Self.sunCore, Self.dawn]),
                    center: CGPoint(x: sun.x - sunRadius * 0.3, y: sun.y - sunRadius * 0.35), startRadius: 0, endRadius: sunRadius * 1.1
                )
            )
        }
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
        .accessibilityHidden(true)
    }
}
