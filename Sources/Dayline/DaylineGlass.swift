import AppKit
import SwiftUI

let daylineAccent = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(srgbRed: 0.44, green: 0.88, blue: 0.78, alpha: 1)
        : NSColor(srgbRed: 0.06, green: 0.39, blue: 0.34, alpha: 1)
})

/// The sunrise color of the Dayline mark. Used for the current-time marker.
let daylineDawn = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(srgbRed: 0.96, green: 0.70, blue: 0.61, alpha: 1)
        : NSColor(srgbRed: 0.82, green: 0.40, blue: 0.27, alpha: 1)
})

struct PlannerBackdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                WindowBlur()
            }

            LinearGradient(
                colors: [daylineAccent.opacity(colorScheme == .dark ? 0.08 : 0.07), .clear],
                startPoint: .topLeading, endPoint: .center
            )
            RadialGradient(
                colors: [daylineDawn.opacity(colorScheme == .dark ? 0.1 : 0.06), .clear],
                center: .topTrailing, startRadius: 0, endRadius: 260
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct WindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = TranslucentEffect()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    private final class TranslucentEffect: NSVisualEffectView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window {
                window.isOpaque = false
                window.backgroundColor = .clear
            }
        }
    }
}

extension View {
    func glassControl(tint: Color? = nil) -> some View {
        modifier(GlassControl(tint: tint))
    }

    func glassPanel(cornerRadius: CGFloat = 15) -> some View {
        background(.thinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.13), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }

    /// A grouped section like System Settings, with an uppercase caption above it.
    func sectionCaption(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            self
        }
    }
}

private struct GlassControl: ViewModifier {
    let tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            content.glassEffect(.regular.tint(tint).interactive(), in: Capsule())
        } else {
            content
                .background(.regularMaterial, in: Capsule())
                .background(tint ?? .clear, in: Capsule())
                .overlay { Capsule().strokeBorder(.primary.opacity(0.1), lineWidth: 1).allowsHitTesting(false) }
        }
    }
}

/// A small rounded tile holding an SF Symbol, tinted with a color.
struct IconTile: View {
    let symbol: String
    var color: Color = daylineAccent
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.48, weight: .medium))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension TaskStatus {
    var symbol: String {
        switch self {
        case .todo: "circle"
        case .inProgress: "circle.lefthalf.filled"
        case .done: "checkmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .todo: .secondary
        case .inProgress: Color(nsColor: .systemBlue)
        case .done: daylineAccent
        }
    }
}

extension BlockCategory {
    var color: Color {
        switch self {
        case .work: daylineAccent
        case .study: Color(nsColor: .systemBlue)
        case .personal: Color(nsColor: .systemPurple)
        case .breakTime: Color(nsColor: .systemOrange)
        }
    }

    var symbol: String {
        switch self {
        case .work: "briefcase.fill"
        case .study: "book.fill"
        case .personal: "person.fill"
        case .breakTime: "cup.and.saucer.fill"
        }
    }
}

/// "45 min", "1 h", "2 h 15 min".
func durationText(_ interval: TimeInterval) -> String {
    let minutes = max(1, Int((interval / 60).rounded(.up)))
    let hours = minutes / 60
    let rest = minutes % 60
    if hours == 0 { return "\(rest) min" }
    return rest == 0 ? "\(hours) h" : "\(hours) h \(rest) min"
}
