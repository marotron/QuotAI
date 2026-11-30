import SwiftUI
import QuotAICore

/// Split-color usage track: white labels over the fill, dark grey over the remainder.
struct QuotaUsageSplitBar: View {
    var title: String
    var percentUsed: Double?
    var status: ProviderCardUsageStatus
    var awaitingRefresh: Bool
    var atLastReading: Bool
    /// When set with Settings → Corridor border lines, draw under/over/100% ticks.
    var elapsedFraction: Double? = nil
    var corridorThresholds: PaceAlertThresholds? = nil

    @AppStorage("washUnusedUsageTrack") private var washUnused = false
    @AppStorage("showCorridorBorderLines") private var showBorderLines = false
    @AppStorage("corridorMarkerStyle") private var markerStyle = ""
    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var usedDisplay: Int? {
        percentUsed.map(ProviderCardPresentation.displayedUsed)
    }

    private var leftDisplay: Int? {
        usedDisplay.map(ProviderCardPresentation.displayedLeft(usedDisplay:))
    }

    private var fillFraction: CGFloat {
        guard let percentUsed else { return 0 }
        return CGFloat(ProviderCardPresentation.usageFillFraction(percentUsed))
    }

    private var fillRGB: UsageBarRGB {
        switch status {
        case .under: return UsageBarRGB(0x0a, 0x84, 0xff)
        case .over: return UsageBarRGB(0xff, 0x9f, 0x0a)
        case .exhausted: return UsageBarRGB(0xff, 0x45, 0x3a)
        case .on: return .onPace
        case .unknown: return UsageBarRGB(0x6e, 0x6e, 0x73)
        }
    }

    private var fillColor: Color { fillRGB.color }

    private var panelRGB: UsageBarRGB {
        colorScheme == .dark
            ? UsageBarRGB(0x2c, 0x2c, 0x2e)
            : UsageBarRGB(0xf7, 0xf7, 0xf8)
    }

    private var neutralTrackColor: Color {
        colorScheme == .dark
            ? Color(red: 0xb8 / 255, green: 0xb8 / 255, blue: 0xbf / 255)
            : Color.primary.opacity(0.12)
    }

    private var trackColor: Color {
        guard washUnused, let mix = ProviderCardPresentation.usageTrackWashMix(for: status) else {
            return neutralTrackColor
        }
        return fillRGB.mixed(with: panelRGB, amount: mix).color
    }

    /// Dark grey track-side labels.
    private var trackLabelColor: Color {
        Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
    }

    private var usedText: String {
        guard let usedDisplay else { return "—" }
        return "\(usedDisplay)% used"
    }

    private var leftText: String {
        guard let leftDisplay else { return "—" }
        return "\(leftDisplay)% left"
    }

    private var accessibilityAmounts: String {
        let reading = atLastReading ? " at last reading" : ""
        if let usedDisplay, let leftDisplay {
            return "\(usedDisplay)% used, \(leftDisplay)% left\(reading)"
        }
        return "unavailable\(reading)"
    }

    private var borderMarks: [ElapsedCorridorBorder] {
        guard (markerStyle == "lines" || markerStyle == "dots" || (markerStyle.isEmpty && showBorderLines)),
              let elapsedFraction,
              let thresholds = corridorThresholds else { return [] }
        return ElapsedCorridorRegions.borders(
            elapsedFraction: elapsedFraction,
            thresholds: thresholds
        )
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let fillWidth = width * fillFraction
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(trackColor)

                // Straight progress edge (same as elapsed segment fills). Outer
                // clip below only rounds the track shell, not the fill frontier.
                fillLayer(width: fillWidth, height: geo.size.height)

                // Keep both rows full-width; mask at the fill edge (narrowing
                // the white row's frame reflows mid-fill labels into a double print).
                labelRow(foreground: trackLabelColor)
                    .mask(
                        HStack(spacing: 0) {
                            Color.clear.frame(width: max(fillWidth, 0))
                            Rectangle().fill(.white)
                        }
                    )

                labelRow(foreground: .white)
                    .mask(
                        HStack(spacing: 0) {
                            Rectangle().fill(.white).frame(width: max(fillWidth, 0))
                            Color.clear
                        }
                    )

            }
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .frame(height: 14)
        // Marks outside GeometryReader so ±extend peek is not clipped.
        .overlay {
            if !borderMarks.isEmpty {
                CorridorBorderMarks(borders: borderMarks, barHeight: 14, dots: markerStyle == "dots")
            }
        }
        .overlay(alignment: .topLeading) {
            if showCurrentElapsed, let elapsedFraction {
                GeometryReader { geo in
                    let x = geo.size.width * CGFloat(min(max(elapsedFraction, 0), 1))
                    CardsBarNowMark(x: x, barHeight: 14, dashed: true)
                }
            }
        }
        .help(helpText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) allowance used")
        .accessibilityValue(accessibilityAmounts)
    }

    private var helpText: String {
        let reading = atLastReading ? " at last reading" : ""
        if let usedDisplay, let leftDisplay {
            return "\(title): \(usedDisplay)% used · \(leftDisplay)% left\(reading)"
        }
        return "\(title): unavailable\(reading)"
    }

    @ViewBuilder
    private func fillLayer(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(fillColor)
            if awaitingRefresh {
                StripeOverlay(base: fillColor, reduceMotion: reduceMotion)
            }
        }
        .frame(width: max(width, 0), height: height)
    }

    private func labelRow(foreground: Color) -> some View {
        // Equal flexible side columns (1fr auto 1fr) so the title sits on the
        // bar midpoint even when "N% used" and "M% left" have different widths.
        // Spacer distribution would center between the side labels instead.
        HStack(spacing: 4) {
            Text(usedText)
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(leftText)
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct UsageBarRGB {
    static let onPace = UsageBarRGB(0x2d, 0xb8, 0x4e)

    var r: Double
    var g: Double
    var b: Double

    init(_ r: Int, _ g: Int, _ b: Int) {
        self.r = Double(r)
        self.g = Double(g)
        self.b = Double(b)
    }

    var color: Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    func mixed(with other: UsageBarRGB, amount: Double) -> UsageBarRGB {
        let t = min(max(amount, 0), 1)
        return UsageBarRGB(
            r: r * t + other.r * (1 - t),
            g: g * t + other.g * (1 - t),
            b: b * t + other.b * (1 - t)
        )
    }

    private init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }
}

/// Diagonal stripes over a filled region (stale / reset-pending).
private struct StripeOverlay: View {
    var base: Color
    var reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? nil : 1.0 / 30.0, paused: reduceMotion)) { context in
            Canvas { ctx, size in
                let _ = base
                let stripe = Color.white.opacity(0.28)
                let cell: CGFloat = 10
                let offset = reduceMotion ? 0 : CGFloat(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)) * cell
                var path = Path()
                var x: CGFloat = -cell * 2 + offset
                while x < size.width + cell * 2 {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + cell / 2, y: 0))
                    path.addLine(to: CGPoint(x: x + cell / 2 - size.height, y: size.height))
                    path.addLine(to: CGPoint(x: x - size.height, y: size.height))
                    path.closeSubpath()
                    x += cell
                }
                ctx.fill(path, with: .color(stripe))
            }
        }
        .allowsHitTesting(false)
    }
}
