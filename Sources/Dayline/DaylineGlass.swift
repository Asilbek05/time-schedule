import AppKit
import SwiftUI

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
                colors: [daylineAccent.opacity(colorScheme == .dark ? 0.075 : 0.09), .clear],
                startPoint: .topLeading, endPoint: .bottomTrailing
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
        background(.thinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(.white.opacity(0.13), lineWidth: 1)
                    .allowsHitTesting(false)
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
                .overlay { Capsule().strokeBorder(.primary.opacity(0.1), lineWidth: 1).allowsHitTesting(false) }
        }
    }
}
