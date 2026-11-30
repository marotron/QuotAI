import SwiftUI
import QuotAICore

/// Colored markers at the under-, over-, and exhausted quota thresholds.
struct CorridorBorderMarks: View {
    var borders: [ElapsedCorridorBorder]
    var barHeight: CGFloat
    var extend: CGFloat = CardsBarMarkerMetrics.extend
    var dots = false

    // Fit within the 4 pt between stacked usage bars, with 0.5 pt clearance on each side.
    private let dotDiameter: CGFloat = 3
    private let dotClearance: CGFloat = 0.5

    var body: some View {
        GeometryReader { geo in
            let height = barHeight + extend * 2
            ForEach(Array(borders.enumerated()), id: \.offset) { _, border in
                let x = geo.size.width * CGFloat(min(max(border.usedFraction, 0), 1))
                if dots {
                    Circle()
                        .fill(color(for: border.kind))
                        .frame(width: dotDiameter, height: dotDiameter)
                        .offset(
                            x: min(max(x - dotDiameter / 2, 0), max(geo.size.width - dotDiameter, 0)),
                            y: -(dotDiameter + dotClearance)
                        )
                } else {
                    CardsBarMarkChrome(fill: color(for: border.kind), height: height)
                        .offset(x: x - CardsBarMarkerMetrics.haloWidth / 2, y: -extend)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func color(for kind: PaceAlertKind) -> Color {
        switch kind {
        case .under: return Color(red: 0x0a / 255, green: 0x84 / 255, blue: 1)
        case .over: return Color(red: 1, green: 0x9f / 255, blue: 0x0a / 255)
        case .exhausted: return Color(red: 1, green: 0x45 / 255, blue: 0x3a / 255)
        case .quiet: return Color(red: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255)
        }
    }
}
