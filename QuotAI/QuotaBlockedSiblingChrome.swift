import SwiftUI
import QuotAICore

/// G2e blocked-sibling chrome: grey used + yellow leftover, hazard rails/text spanning the bar.
enum QuotaBlockedSiblingPalette {
    static let tapeYellow = Color(red: 0xf0 / 255, green: 0xc4 / 255, blue: 0x00 / 255)
    static let tapeBlocked = Color(red: 0xff / 255, green: 0xcc / 255, blue: 0x33 / 255)
    static let tapeInk = Color(red: 0x14 / 255, green: 0x14 / 255, blue: 0x14 / 255)
    static let usedGrey = Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
}

enum QuotaBlockedSiblingCopy {
    /// Marquee legend, e.g. `WEEKLY BLOCKED — WAITS ON 5-HOUR RESET`.
    static func tapeMessage(windowTitle: String, blockerTitle: String) -> String {
        "\(windowTitle.uppercased()) BLOCKED — WAITS ON \(blockerTitle.uppercased()) RESET"
    }
}

/// Cards usage bar when a sibling Codex window is exhausted (G2e).
struct QuotaBlockedSiblingUsageBar: View {
    var title: String
    var percentUsed: Double?
    var blockerTitle: String
    var elapsedFraction: Double? = nil
    var corridorThresholds: PaceAlertThresholds? = nil

    @AppStorage("showCorridorBorderLines") private var showBorderLines = false
    @AppStorage("corridorMarkerStyle") private var markerStyle = ""
    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsed = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var usedDisplay: Int? {
        percentUsed.map(ProviderCardPresentation.displayedUsed)
    }

    private var fillFraction: CGFloat {
        guard let percentUsed else { return 0 }
        return CGFloat(ProviderCardPresentation.usageFillFraction(percentUsed))
    }

    private var message: String {
        QuotaBlockedSiblingCopy.tapeMessage(windowTitle: title, blockerTitle: blockerTitle)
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

    private var accessibilityAmounts: String {
        if let usedDisplay {
            return "\(usedDisplay)% used, blocked until \(blockerTitle) resets"
        }
        return "unavailable, blocked until \(blockerTitle) resets"
    }

    var body: some View {
        GeometryReader { geo in
            let fillW = geo.size.width * fillFraction
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(QuotaBlockedSiblingPalette.tapeBlocked)
                Rectangle()
                    .fill(QuotaBlockedSiblingPalette.usedGrey)
                    .frame(width: max(fillW, 0), height: geo.size.height)

                QuotaHazardTapeView(
                    message: message,
                    staticText: reduceMotion,
                    clearFill: true,
                    usedFraction: Double(fillFraction),
                    reduceMotion: reduceMotion
                )
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .frame(height: 14)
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
        .help("\(title): blocked · waits on \(blockerTitle)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) allowance used")
        .accessibilityValue(accessibilityAmounts)
    }
}

/// Ink-on-yellow timeout badge: soft “Resets in” / “at”, bold countdown + clock.
struct QuotaTimeoutChip: View {
    var countdown: String
    var stamp: String

    var body: some View {
        HStack(spacing: 4) {
            Text("Resets in")
                .font(.system(size: 10, weight: .light))
            Text(countdown)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
            Text("at")
                .font(.system(size: 10, weight: .light))
            Text(stamp)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
        }
        .foregroundStyle(QuotaBlockedSiblingPalette.tapeInk)
        .lineLimit(1)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(
            QuotaBlockedSiblingPalette.tapeYellow,
            in: RoundedRectangle(cornerRadius: 3, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .strokeBorder(Color.black.opacity(0.18), lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Resets in \(countdown) at \(stamp)")
    }
}

// MARK: - Hazard tape

struct QuotaHazardTapeView: View {
    var message: String
    var staticText: Bool
    var clearFill: Bool = false
    /// When clearFill, used-side rails use grey bands (not yellow). 0…1.
    var usedFraction: Double = 0
    var reduceMotion: Bool

    private var yellow: Color { QuotaBlockedSiblingPalette.tapeBlocked }

    var body: some View {
        VStack(spacing: 0) {
            railRow
            legend
            railRow
        }
        .background(clearFill ? Color.clear : yellow)
        .overlay(
            Rectangle()
                .strokeBorder(Color.black.opacity(0.18), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var railRow: some View {
        if clearFill, usedFraction > 0, usedFraction < 1 {
            GeometryReader { geo in
                let usedW = geo.size.width * CGFloat(usedFraction)
                HStack(spacing: 0) {
                    QuotaHazardRailStripe(band: QuotaBlockedSiblingPalette.usedGrey)
                        .frame(width: max(usedW, 0))
                    QuotaHazardRailStripe(band: yellow)
                        .frame(width: max(geo.size.width - usedW, 0))
                }
            }
            .frame(height: 2.5)
        } else {
            QuotaHazardRailStripe(band: yellow)
                .frame(height: 2.5)
        }
    }

    @ViewBuilder
    private var legend: some View {
        let ink = QuotaBlockedSiblingPalette.tapeInk
        let font = Font.system(size: 8, weight: .bold, design: .default).width(.condensed)
        ZStack {
            if !clearFill {
                yellow
            }
            if staticText {
                Text(message)
                    .font(font)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .frame(maxWidth: .infinity)
                    .blendMode(.multiply)
            } else {
                QuotaHazardMarquee(
                    message: message,
                    font: font,
                    ink: ink,
                    reduceMotion: reduceMotion
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct QuotaHazardRailStripe: View {
    var band: Color

    var body: some View {
        Canvas { ctx, size in
            let stripe: CGFloat = 3.5
            let period: CGFloat = 7
            var path = Path()
            var x: CGFloat = -size.height * 2 - period
            while x < size.width + size.height * 2 + period {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + stripe, y: 0))
                path.addLine(to: CGPoint(x: x + stripe - size.height * 1.428, y: size.height))
                path.addLine(to: CGPoint(x: x - size.height * 1.428, y: size.height))
                path.closeSubpath()
                x += period
            }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(band))
            ctx.fill(path, with: .color(QuotaBlockedSiblingPalette.tapeInk))
        }
        .allowsHitTesting(false)
    }
}

private struct QuotaMarqueeUnitWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct QuotaHazardMarquee: View {
    var message: String
    var font: Font
    var ink: Color
    var reduceMotion: Bool

    private var unit: String { "\(message) · " }
    private let pointsPerSecond: CGFloat = 12

    @State private var unitWidth: CGFloat = 0

    var body: some View {
        TimelineView(.animation(
            minimumInterval: reduceMotion ? nil : 1.0 / 60.0,
            paused: reduceMotion || unitWidth <= 0
        )) { context in
            GeometryReader { geo in
                let travel = reduceMotion || unitWidth <= 0
                    ? 0
                    : CGFloat(context.date.timeIntervalSinceReferenceDate) * pointsPerSecond
                let x = unitWidth > 0 ? -travel.truncatingRemainder(dividingBy: unitWidth) : 0
                let copies = unitWidth > 0
                    ? max(2, Int(ceil(geo.size.width / unitWidth)) + 1)
                    : 2
                HStack(spacing: 0) {
                    ForEach(0..<copies, id: \.self) { index in
                        Text(unit)
                            .font(font)
                            .foregroundStyle(ink)
                            .fixedSize()
                            .background(
                                Group {
                                    if index == 0 {
                                        GeometryReader { g in
                                            Color.clear.preference(
                                                key: QuotaMarqueeUnitWidthKey.self,
                                                value: g.size.width
                                            )
                                        }
                                    }
                                }
                            )
                    }
                }
                .offset(x: x)
                .blendMode(.multiply)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                .clipped()
            }
        }
        .onPreferenceChange(QuotaMarqueeUnitWidthKey.self) { width in
            if width > 0, abs(width - unitWidth) > 0.5 {
                unitWidth = width
            }
        }
    }
}
