import SwiftUI
import QuotAICore

/// Segmented elapsed track (4 pt). Optional blink on the in-progress fill (off by default).
/// Optional corridor coloring paints under/over used-% bands at the window’s current elapsed
/// (bar left = 0% used, right = 100% used). Elapsed fill still clips by time.
/// Corridor border ticks stay on usage bars only, not on this track.
struct QuotaElapsedSegmentBar: View {
    var elapsedFraction: Double
    var segmentCount: Int
    var awaitingReset: Bool
    /// When set with Settings → Color elapsed by corridor, paint under/over used-% bands.
    var corridorThresholds: PaceAlertThresholds? = nil

    @AppStorage("blinkIncompleteElapsedSegments") private var blinkIncomplete = false
    @AppStorage("colorElapsedByCorridor") private var colorByCorridor = false
    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var track: Color {
        colorScheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color.primary.opacity(0.12)
    }

    /// Completed fill — prototype `--secondary` (#6e6e73 / #a1a1a6), darker than tertiary track text.
    private var fill: Color {
        colorScheme == .dark
            ? Color(red: 0xa1 / 255, green: 0xa1 / 255, blue: 0xa6 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    private var blinkActive: Bool {
        blinkIncomplete && !reduceMotion && !awaitingReset
    }

    private var filledRegionsActive: Bool {
        colorByCorridor && corridorThresholds != nil
    }

    private var corridorRuns: [ElapsedCorridorRegionRun] {
        guard filledRegionsActive, let thresholds = corridorThresholds else { return [] }
        return ElapsedCorridorRegions.runs(
            elapsedFraction: elapsedFraction,
            thresholds: thresholds
        )
    }

    var body: some View {
        let count = max(segmentCount, 1)
        TimelineView(.periodic(from: .now, by: blinkActive ? 1.0 : 3600)) { context in
            let blinkOn = inProgressBlinkOn(at: context.date)
            HStack(spacing: 3) {
                ForEach(0..<count, id: \.self) { index in
                    segment(index: index, count: count, blinkOn: blinkOn)
                }
            }
        }
        .frame(height: 4)
        .overlay(alignment: .topLeading) {
            if showCurrentElapsed {
                GeometryReader { geo in
                    let x = geo.size.width * CGFloat(min(max(elapsedFraction, 0), 1))
                    CardsBarNowMark(x: x, barHeight: 4)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// Abrupt on/off every 1 s (2 s period) when blink is enabled.
    private func inProgressBlinkOn(at date: Date) -> Bool {
        guard blinkActive else { return true }
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.0)
        return phase < 1.0
    }

    @ViewBuilder
    private func segment(index: Int, count: Int, blinkOn: Bool) -> some View {
        let fraction = awaitingReset
            ? 1.0
            : ProviderCardPresentation.segmentFill(
                elapsedFraction: elapsedFraction,
                segmentIndex: index,
                segmentCount: count
            )
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                if filledRegionsActive {
                    corridorSegment(
                        index: index,
                        count: count,
                        fillFraction: fraction,
                        blinkOn: blinkOn
                    )
                } else {
                    Rectangle()
                        .fill(track)
                    if fraction >= 1 {
                        Rectangle()
                            .fill(fill)
                            .overlay {
                                if awaitingReset {
                                    StripeOverlayLite()
                                }
                            }
                    } else if fraction > 0, blinkOn {
                        Rectangle()
                            .fill(fill)
                            .frame(width: max(geo.size.width * fraction, 0))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 4)
    }

    private func corridorSegment(
        index: Int,
        count: Int,
        fillFraction: Double,
        blinkOn: Bool
    ) -> some View {
        let start = Double(index) / Double(count)
        let end = Double(index + 1) / Double(count)
        let stops = ElapsedCorridorRegions.gradientStops(
            segmentStart: start,
            segmentEnd: end,
            runs: corridorRuns
        )
        let washStops = gradientStops(from: stops, saturated: false)
        let fillStops = gradientStops(from: stops, saturated: true)
        return ZStack(alignment: .leading) {
            LinearGradient(stops: washStops, startPoint: .leading, endPoint: .trailing)
            if fillFraction >= 1 || (fillFraction > 0 && blinkOn) {
                GeometryReader { geo in
                    let full = geo.size.width
                    let width = max(full * CGFloat(min(max(fillFraction, 0), 1)), 0)
                    LinearGradient(stops: fillStops, startPoint: .leading, endPoint: .trailing)
                        .frame(width: full, height: geo.size.height)
                        .mask(alignment: .leading) {
                            Rectangle().frame(width: width, height: geo.size.height)
                        }
                        .overlay {
                            if awaitingReset, fillFraction >= 1 {
                                StripeOverlayLite()
                                    .frame(width: width, alignment: .leading)
                            }
                        }
                }
            }
        }
    }

    private func gradientStops(
        from stops: [ElapsedCorridorGradientStop],
        saturated: Bool
    ) -> [Gradient.Stop] {
        stops.map { stop in
            Gradient.Stop(
                color: corridorColor(stop.kind, saturated: saturated),
                location: CGFloat(stop.location)
            )
        }
    }

    private func corridorColor(_ kind: PaceAlertKind, saturated: Bool) -> Color {
        let under = RGB(0x0a, 0x84, 0xff)
        let over = RGB(0xff, 0x9f, 0x0a)
        let exhausted = RGB(0xff, 0x45, 0x3a)
        let quietFill = colorScheme == .dark
            ? RGB(0xa1, 0xa1, 0xa6)
            : RGB(0x6e, 0x6e, 0x73)
        let trackRGB = resolvedTrackRGB()

        let solid: RGB = {
            switch kind {
            case .under: return under
            case .over: return over
            case .exhausted: return exhausted
            case .quiet: return quietFill
            }
        }()

        if saturated {
            return solid.color
        }
        if kind == .quiet {
            return track
        }
        let mix = ElapsedCorridorRegions.washMix
        return solid.mixed(with: trackRGB, amount: mix).color
    }

    private func resolvedTrackRGB() -> RGB {
        if colorScheme == .dark {
            return RGB(0x3a, 0x3a, 0x3c)
        }
        // Light track ≈ primary @ 12% over white panel.
        return RGB(255 * 0.88, 255 * 0.88, 255 * 0.88)
    }
}

private struct RGB {
    var r: Double
    var g: Double
    var b: Double

    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    init(_ r: Int, _ g: Int, _ b: Int) {
        self.r = Double(r)
        self.g = Double(g)
        self.b = Double(b)
    }

    var color: Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    /// `color-mix(in srgb, self amount, other)` with amount in 0…1.
    func mixed(with other: RGB, amount: Double) -> RGB {
        let t = min(max(amount, 0), 1)
        return RGB(
            r * t + other.r * (1 - t),
            g * t + other.g * (1 - t),
            b * t + other.b * (1 - t)
        )
    }
}

private struct StripeOverlayLite: View {
    var body: some View {
        Canvas { ctx, size in
            let stripe = Color.white.opacity(0.25)
            let cell: CGFloat = 8
            var path = Path()
            var x: CGFloat = -cell
            while x < size.width + cell {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + cell / 2, y: 0))
                path.addLine(to: CGPoint(x: x + cell / 2 - size.height, y: size.height))
                path.addLine(to: CGPoint(x: x - size.height, y: size.height))
                path.closeSubpath()
                x += cell
            }
            ctx.fill(path, with: .color(stripe))
        }
        .allowsHitTesting(false)
    }
}
