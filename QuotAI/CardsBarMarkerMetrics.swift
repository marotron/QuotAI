import CoreGraphics
import SwiftUI

/// Shared geometry for Cards corridor ticks and current-elapsed markers.
enum CardsBarMarkerMetrics {
    /// Stroke width of the colored (or gray elapsed) mark.
    static let lineWidth: CGFloat = 1
    /// How far the mark peeks past the track on each side.
    static let extend: CGFloat = 2
    /// Halo capsule width (line + 1 pt outline each side).
    static let haloWidth: CGFloat = 3
    /// Same dash as the pace-chart Ideal pace diagonal (`even-line`).
    static let idealPaceDash: [CGFloat] = [4, 3]

    /// UserDefaults key — Settings → Display **Current elapsed mark**.
    static let showCurrentElapsedKey = "showCurrentElapsedMark"

    /// Outline behind every vertical mark (corridor + elapsed). White at 50% in light
    /// so it softens on fills; dark elevated surface in dark mode.
    static func halo(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0x1c / 255, green: 0x1c / 255, blue: 0x1e / 255).opacity(0.9)
            : Color.white.opacity(0.5)
    }
}

/// Halo + core mark used by corridor borders and Now ticks.
struct CardsBarMarkChrome: View {
    var fill: Color
    var height: CGFloat
    /// When true, stroke matches Ideal pace (`[4, 3]`) instead of a solid capsule.
    var dashed: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if dashed {
            Canvas { context, size in
                var path = Path()
                let x = size.width / 2
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                let dash = CardsBarMarkerMetrics.idealPaceDash
                context.stroke(
                    path,
                    with: .color(CardsBarMarkerMetrics.halo(for: colorScheme)),
                    style: StrokeStyle(
                        lineWidth: CardsBarMarkerMetrics.haloWidth,
                        lineCap: .round,
                        dash: dash
                    )
                )
                context.stroke(
                    path,
                    with: .color(fill),
                    style: StrokeStyle(
                        lineWidth: CardsBarMarkerMetrics.lineWidth,
                        lineCap: .round,
                        dash: dash
                    )
                )
            }
            .frame(width: CardsBarMarkerMetrics.haloWidth, height: height)
        } else {
            ZStack {
                Capsule()
                    .fill(CardsBarMarkerMetrics.halo(for: colorScheme))
                    .frame(width: CardsBarMarkerMetrics.haloWidth, height: height)
                Capsule()
                    .fill(fill)
                    .frame(width: CardsBarMarkerMetrics.lineWidth, height: height)
            }
        }
    }
}
