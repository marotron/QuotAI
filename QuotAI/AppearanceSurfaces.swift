import AppKit
import SwiftUI

enum AppearancePreferences {
    static let reduceTransparencyKey = "reduceTransparency"
}

/// Keep the existing system window appearance unless the user opts into solid surfaces.
struct QuotAIWindowSurface: ViewModifier {
    @AppStorage(AppearancePreferences.reduceTransparencyKey) private var reduceTransparency = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            // No greedy frame: an infinity max size poisons the ideal window
            // size of fixed-frame scenes (Settings, quota chart) into a saved
            // oversized window frame. The solid background still fills.
            content
                .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
        } else {
            content
        }
    }
}

struct QuotAIMenuSurface: ViewModifier {
    var cornerRadius: CGFloat
    @AppStorage(AppearancePreferences.reduceTransparencyKey) private var reduceTransparency = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    func body(content: Content) -> some View {
        content.background {
            if reduceTransparency {
                shape.fill(Color(nsColor: .windowBackgroundColor))
            } else {
                shape.fill(.ultraThinMaterial)
            }
        }
    }
}

/// Shared chart and dial tip chrome, including the legacy glass and material styles.
struct QuotAITipSurface: ViewModifier {
    var usesGlass = false
    @AppStorage(AppearancePreferences.reduceTransparencyKey) private var reduceTransparency = false
    private let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            bordered(content, background: AnyShapeStyle(Color(nsColor: .windowBackgroundColor)))
        } else if usesGlass {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                content.glassEffect(.clear, in: shape)
            } else {
                bordered(content, background: AnyShapeStyle(.regularMaterial.opacity(0.75)))
            }
            #else
            bordered(content, background: AnyShapeStyle(.regularMaterial.opacity(0.75)))
            #endif
        } else {
            bordered(content, background: AnyShapeStyle(.regularMaterial))
        }
    }

    private func bordered(_ content: Content, background: AnyShapeStyle) -> some View {
        content
            .background(
                shape.fill(background)
                    .shadow(color: .black.opacity(usesGlass ? 0.15 : 0), radius: 8, y: 4)
            )
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}
