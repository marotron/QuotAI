import SwiftUI
import QuotAICore

/// Usage-bar-height strip: gray vertical bars (height = % used) for 5-hour windows
/// inside the current weekly bounds — matches the Cards prototype.
struct CodexWeekSessionsStrip: View {
    var weeklyStart: Date
    var weeklyEnd: Date
    var sessions: [(start: Date, end: Date, usedPercent: Double)]
    var now: Date
    /// Mean 5h→7d share for windows in this week (nil when tracking off / no estimates).
    var averageWeeklyShare: Double? = nil

    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsed = true
    @Environment(\.colorScheme) private var colorScheme

    /// Prototype `--divider` track (#d2d2d7 / #3a3a3c).
    private var track: Color {
        if colorScheme == .dark {
            return Color(red: 58.0 / 255.0, green: 58.0 / 255.0, blue: 60.0 / 255.0)
        }
        return Color(red: 210.0 / 255.0, green: 210.0 / 255.0, blue: 215.0 / 255.0)
    }

    /// Prototype `--secondary` / elapsed `.is-complete` gray (#6e6e73 / #a1a1a6).
    private var markColor: Color {
        if colorScheme == .dark {
            return Color(red: 0xa1 / 255, green: 0xa1 / 255, blue: 0xa6 / 255)
        }
        return Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    /// Dark labels on light tracks; light labels on dark divider tracks.
    private var titleColor: Color {
        if colorScheme == .dark {
            return Color(red: 0xf5 / 255, green: 0xf5 / 255, blue: 0xf7 / 255)
        }
        return Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let span = weeklyEnd.timeIntervalSince(weeklyStart)
            let nowX: CGFloat? = {
                guard showCurrentElapsed, span > 0, now >= weeklyStart, now <= weeklyEnd else { return nil }
                return CGFloat(now.timeIntervalSince(weeklyStart) / span) * width
            }()
            ZStack(alignment: .bottomLeading) {
                Rectangle()
                    .fill(track)
                    .frame(width: width, height: height)
                ForEach(Array(sessions.enumerated()), id: \.offset) { _, session in
                    sessionMark(
                        start: session.start,
                        end: session.end,
                        usedPercent: session.usedPercent,
                        width: width,
                        height: height,
                        span: span
                    )
                }
                Text("5-hour in weekly")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(titleColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
                if let averageWeeklyShare {
                    Text("≈\(Self.formatSharePercent(averageWeeklyShare))%")
                        .font(.system(size: 9, weight: .semibold).monospacedDigit())
                        .foregroundStyle(titleColor)
                        .padding(.trailing, 5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(alignment: .topLeading) {
                if let nowX {
                    CardsBarNowMark(x: nowX, barHeight: height)
                }
            }
        }
        // Same height/radius as labeled usage bars; title sits on the bar midpoint.
        .frame(height: 14)
        .accessibilityLabel(accessibilityTitle)
    }

    private var accessibilityTitle: String {
        if let averageWeeklyShare {
            return "5-hour in weekly, average about \(Self.formatSharePercent(averageWeeklyShare)) percent of 7 day"
        }
        return "5-hour in weekly"
    }

    private static func formatSharePercent(_ value: Double) -> String {
        String(format: "%g", (value * 10).rounded() / 10)
    }

    /// Vertical bar from the track floor; height encodes used % (proto `--window-used`).
    @ViewBuilder
    private func sessionMark(
        start: Date,
        end: Date,
        usedPercent: Double,
        width: CGFloat,
        height: CGFloat,
        span: TimeInterval
    ) -> some View {
        if let mark = markLayout(start: start, end: end, width: width, span: span) {
            let usedFrac = CGFloat(min(max(usedPercent, 0), 100) / 100)
            let barHeight = max(height * usedFrac, usedFrac > 0 ? 1 : 0)
            // ZStack is `.bottomLeading`; height encodes used %.
            Rectangle()
                .fill(markColor)
                .frame(width: mark.width, height: barHeight)
                .offset(x: mark.x)
                .help("5-hour: \(QuotaPercent.display(usedPercent))% used")
        }
    }

    private func markLayout(
        start: Date,
        end: Date,
        width: CGFloat,
        span: TimeInterval
    ) -> (x: CGFloat, width: CGFloat)? {
        guard span > 0 else { return nil }
        let clippedStart = max(start, weeklyStart)
        let clippedEnd = min(end, weeklyEnd)
        guard clippedEnd > clippedStart else { return nil }
        let x = CGFloat(clippedStart.timeIntervalSince(weeklyStart) / span) * width
        let w = CGFloat(clippedEnd.timeIntervalSince(clippedStart) / span) * width
        return (x, max(w, 1))
    }
}

/// Subtle selected text toggle matching header List/Cards chrome.
struct QuotaSubtleToggle: View {
    enum Icon {
        case favourite
        case rankings
    }

    var title: String
    var icon: Icon? = nil
    var isOn: Bool
    var fontSize: CGFloat = 10
    var action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    CursorModelToggleGlyph(icon: icon)
                        .frame(width: 12, height: 12)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.system(size: fontSize, weight: .regular))
            }
            .padding(.horizontal, 6)
            .frame(height: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(
            PanelSubtleToggleStyle(isHovered: isHovered, selected: isOn)
        )
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .onContinuousHover { phase in
            switch phase {
            case .active: isHovered = true
            case .ended: isHovered = false
            }
        }
    }
}

/// Cursor card glyphs, matching the selected 16×16 prototype artwork.
private struct CursorModelToggleGlyph: View {
    var icon: QuotaSubtleToggle.Icon

    var body: some View {
        Canvas { context, size in
            let scale = CGAffineTransform(scaleX: size.width / 16, y: size.height / 16)
            var path = Path()
            switch icon {
            case .favourite:
                path.addLines([
                    CGPoint(x: 8, y: 1.5), CGPoint(x: 10, y: 6),
                    CGPoint(x: 14.8, y: 6.3), CGPoint(x: 11.2, y: 9.4),
                    CGPoint(x: 12.3, y: 14.1), CGPoint(x: 8, y: 11.5),
                    CGPoint(x: 3.7, y: 14.1), CGPoint(x: 4.8, y: 9.4),
                    CGPoint(x: 1.2, y: 6.3), CGPoint(x: 6, y: 6)
                ])
                path.closeSubpath()
                context.fill(path.applying(scale), with: .foreground)
            case .rankings:
                path.move(to: CGPoint(x: 4.5, y: 2.5))
                path.addLine(to: CGPoint(x: 11.5, y: 2.5))
                path.addLine(to: CGPoint(x: 11.5, y: 5.9))
                path.addCurve(to: CGPoint(x: 4.5, y: 5.9),
                              control1: CGPoint(x: 11.5, y: 10.57),
                              control2: CGPoint(x: 4.5, y: 10.57))
                path.closeSubpath()
                path.move(to: CGPoint(x: 4.5, y: 3.6))
                path.addLine(to: CGPoint(x: 2.4, y: 3.6))
                path.addLine(to: CGPoint(x: 2.4, y: 4.5))
                path.addCurve(to: CGPoint(x: 4.9, y: 7.3),
                              control1: CGPoint(x: 2.4, y: 5.94),
                              control2: CGPoint(x: 3.48, y: 7.14))
                path.move(to: CGPoint(x: 11.5, y: 3.6))
                path.addLine(to: CGPoint(x: 13.6, y: 3.6))
                path.addLine(to: CGPoint(x: 13.6, y: 4.5))
                path.addCurve(to: CGPoint(x: 11.1, y: 7.3),
                              control1: CGPoint(x: 13.6, y: 5.94),
                              control2: CGPoint(x: 12.52, y: 7.14))
                path.move(to: CGPoint(x: 8, y: 9.5))
                path.addLine(to: CGPoint(x: 8, y: 12.2))
                path.move(to: CGPoint(x: 5.2, y: 13.5))
                path.addLine(to: CGPoint(x: 10.8, y: 13.5))
                path.move(to: CGPoint(x: 6.1, y: 12.2))
                path.addLine(to: CGPoint(x: 9.9, y: 12.2))
                context.stroke(path.applying(scale), with: .foreground,
                               style: StrokeStyle(lineWidth: size.width / 16, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

/// Icon-only subtle toggle for Codex monthly billing (Segments / Days / Calendar).
struct QuotaSubtleIconToggle: View {
    var title: String
    var glyph: CodexBillingToggleGlyph.Kind
    var isOn: Bool
    var action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            CodexBillingToggleGlyph(kind: glyph)
                .frame(width: 12, height: 12)
                .frame(width: 18, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(
            PanelSubtleToggleStyle(isHovered: isHovered, selected: isOn)
        )
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .onContinuousHover { phase in
            switch phase {
            case .active: isHovered = true
            case .ended: isHovered = false
            }
        }
    }
}

/// Billing header glyphs matching prototype S9 · D2 · C0 (16×16, stroke 1.2).
struct CodexBillingToggleGlyph: View {
    enum Kind {
        case segments
        case days
        case calendar
    }

    var kind: Kind

    var body: some View {
        switch kind {
        case .segments:
            segmentsGlyph
        case .days:
            daysGlyph
        case .calendar:
            calendarGlyph
        }
    }

    private var segmentsGlyph: some View {
        Canvas { context, size in
            let s = size.width / 16
            let style = StrokeStyle(lineWidth: 1.2 * s, lineCap: .round, lineJoin: .round)
            context.stroke(Self.leftSegmentPath.applying(Self.scale(s)), with: .foreground, style: style)
            context.stroke(Self.rightSegmentPath.applying(Self.scale(s)), with: .foreground, style: style)
        }
    }

    private var daysGlyph: some View {
        let s = 12.0 / 16.0
        return ZStack {
            RoundedRectangle(cornerRadius: 2.5 * s, style: .continuous)
                .stroke(style: StrokeStyle(lineWidth: 1.2 * s, lineCap: .round, lineJoin: .round))
                .padding(1.5 * s)
            Text("31")
                .font(.system(size: 8.5 * s, weight: .semibold))
                .offset(y: 0.6 * s)
        }
    }

    private var calendarGlyph: some View {
        Canvas { context, size in
            let s = size.width / 16
            let style = StrokeStyle(lineWidth: 1.2 * s, lineCap: .round, lineJoin: .round)
            let t = Self.scale(s)

            var page = Path(
                roundedRect: CGRect(x: 1.5, y: 1.9, width: 13, height: 11.8),
                cornerRadius: 1.8
            )
            page = page.applying(t)
            context.stroke(page, with: .foreground, style: style)

            var header = Path()
            header.move(to: CGPoint(x: 1.5, y: 5.4))
            header.addLine(to: CGPoint(x: 14.5, y: 5.4))
            context.stroke(header.applying(t), with: .foreground, style: style)

            var rings = Path()
            rings.move(to: CGPoint(x: 5.05, y: 1.1))
            rings.addLine(to: CGPoint(x: 5.05, y: 3.3))
            rings.move(to: CGPoint(x: 10.95, y: 1.1))
            rings.addLine(to: CGPoint(x: 10.95, y: 3.3))
            context.stroke(rings.applying(t), with: .foreground, style: style)

            let dots: [CGPoint] = [
                CGPoint(x: 4.76, y: 8.38), CGPoint(x: 8, y: 8.38), CGPoint(x: 11.24, y: 8.38),
                CGPoint(x: 4.76, y: 11.15), CGPoint(x: 8, y: 11.15), CGPoint(x: 11.24, y: 11.15),
            ]
            for center in dots {
                let scaled = center.applying(t)
                let r = 0.82 * s
                let circle = Path(ellipseIn: CGRect(x: scaled.x - r, y: scaled.y - r, width: r * 2, height: r * 2))
                context.fill(circle, with: .foreground)
            }
        }
    }

    private static func scale(_ s: CGFloat) -> CGAffineTransform {
        CGAffineTransform(scaleX: s, y: s)
    }

    /// S9 left open cell (outer left edge omitted).
    private static var leftSegmentPath: Path {
        var path = Path()
        path.move(to: CGPoint(x: 1.5, y: 3.5))
        path.addLine(to: CGPoint(x: 4.1, y: 3.5))
        path.addArc(
            center: CGPoint(x: 4.1, y: 5.3),
            radius: 1.8,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: 5.9, y: 10.7))
        path.addArc(
            center: CGPoint(x: 4.1, y: 10.7),
            radius: 1.8,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: 1.5, y: 12.5))
        return path
    }

    /// S9 right open cell (outer right edge omitted).
    private static var rightSegmentPath: Path {
        var path = Path()
        path.move(to: CGPoint(x: 14.5, y: 3.5))
        path.addLine(to: CGPoint(x: 11.9, y: 3.5))
        path.addArc(
            center: CGPoint(x: 11.9, y: 5.3),
            radius: 1.8,
            startAngle: .degrees(-90),
            endAngle: .degrees(-180),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: 10.1, y: 10.7))
        path.addArc(
            center: CGPoint(x: 11.9, y: 10.7),
            radius: 1.8,
            startAngle: .degrees(-180),
            endAngle: .degrees(-270),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: 14.5, y: 12.5))
        return path
    }
}

private struct PanelSubtleToggleStyle: ButtonStyle {
    var isHovered: Bool
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        let highlighted = configuration.isPressed || isHovered
        let fill: Color = highlighted
            ? Color(red: 0x0a / 255, green: 0x82 / 255, blue: 1)
            : (selected ? Color.primary.opacity(0.08) : Color.clear)
        return configuration.label
            .foregroundStyle(highlighted ? Color.white : Color.primary.opacity(0.75))
            .background {
                PanelChrome.fill(fill, minimum: PanelChrome.headerButtonRadius)
            }
    }
}
