import AppKit
import QuotAICore

/// Single-row menu-bar ring dials (22 pt).
enum RingIcon {
    static let imageEdgePadding: CGFloat = 2
    static let dialSpacing: CGFloat = 3
    struct Reading {
        static let quotaRemainingKey = "ringQuotaShowsRemaining"
        static let timeRemainingKey = "ringTimeShowsRemaining"
        static let codexSplitKey = "codexSplitMenuBarRing"
        static let codexExpandIdleKey = "codexSplitExpandIdleWeeklyRing"

        var quotaRemaining = false
        var timeRemaining = false
    }

    struct SplitPeriod {
        var usedPct: Double?
        var elapsedPct: Double?
        var remaining: String?
        var quotaColor: NSColor?
        var blinkOff: Bool
    }

    struct CodexSplit {
        var short: SplitPeriod?
        var weekly: SplitPeriod
    }

    struct Dial {
        var avatar: BarIcon.Avatar
        /// Beside the ring when Show icons is on, and inside when Center is Icon.
        var showAvatar: Bool
        /// One fill, or Models + Other concentric (outer → inner).
        var usedPcts: [Double?]
        /// Pace colors parallel to `usedPcts`; ignored in monochrome.
        var brandColors: [NSColor?]
        /// Center / beside avatar tint; nil → first fill color, else ink.
        var avatarColor: NSColor? = nil
        /// 0–100 period elapsed; nil → no timeline (and no beside elapsed %).
        var elapsedPct: Double?
        /// Nil keeps the elapsed ring continuous.
        var segmentCount: Int? = nil
        var remaining: String?
        /// Which `usedPcts` index drives the beside used % (Models ↔ Other blink).
        var displayedUsedIndex: Int
        /// Parallel to `usedPcts`. Off beat of the bar-style significant-pace blink.
        var blinkOff: [Bool] = []
        var codexSplit: CodexSplit? = nil
    }

    private struct Metrics {
        let height: CGFloat = 22
        let midY: CGFloat = 11
        let avatar: CGFloat = 10
        let ringD: CGFloat = 21
        var ringR: CGFloat { ringD / 2 }
        let gap: CGFloat = 3
        let ringGap: CGFloat = RingIcon.dialSpacing
        let avatarGap: CGFloat = 2
        let metricGap: CGFloat = 2
        let outerR: CGFloat = 9.8
        let timelineStroke: CGFloat = 1.6
        let quotaStroke: CGFloat = 1.6
        let ringGapStroke: CGFloat = 0.8
        var singleStroke: CGFloat { quotaStroke * 2 }
        /// Changes the glyph size in a dual-value stack beside the ring.
        let dualFontSize: CGFloat = 10
        /// Distance from the row midpoint to each dual-stack baseline; lower values close the line gap.
        let dualLineOffset: CGFloat = 4.5
        var dualFont: NSFont { .monospacedDigitSystemFont(ofSize: dualFontSize, weight: .regular) }
        /// Single percent beside the ring (used or elapsed only).
        let singleFont: NSFont = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        let besideRemainingFont: NSFont = .monospacedDigitSystemFont(ofSize: 9, weight: .regular)
        let centerFont: NSFont = .systemFont(ofSize: 8.5, weight: .regular)
        /// Tighten remaining-time glyphs inside the ring.
        let centerKern: CGFloat = -0.9
        /// Beside text at 8pt. Scaled with font size in `tracking(for:font:)`.
        let besideKern: CGFloat = -0.8
    }

    static func image(
        dials: [Dial],
        showAvatarsBeside: Bool,
        showUsedPercent: Bool,
        showElapsedPercent: Bool,
        showRemainingBeside: Bool,
        /// Non-nil → one beside slot blinks elapsed % ↔ time to reset (phase = show remaining).
        alternateShowsRemaining: Bool? = nil,
        ringCenter: RingCenterContent,
        colorMode: IconColorMode,
        reading: Reading = Reading(),
        foreground ink: NSColor
    ) -> NSImage {
        let m = Metrics()
        typealias BesideColumn = (lines: [(text: String, faded: Bool)], alternatives: [String])

        func besideReadings(used: Double?, elapsed: Double?, remaining: String?, window: String? = nil) -> [BesideColumn] {
            var lines: [(text: String, faded: Bool)] = []
            var widthExtras: [String] = []
            func percent(_ value: Double?, remaining: Bool) -> String {
                RingDialSegments.readout(value, showsRemaining: remaining).map(QuotaPercent.format) ?? "—"
            }
            if showUsedPercent {
                lines.append((percent(used, remaining: reading.quotaRemaining), false))
            }
            if let showRem = alternateShowsRemaining {
                let elapsedText = percent(elapsed, remaining: reading.timeRemaining)
                let remText = remaining.flatMap { $0.isEmpty ? nil : $0 } ?? "—"
                lines.append((showRem ? remText : elapsedText, showRem))
                widthExtras = [elapsedText, remText]
            } else {
                if showElapsedPercent {
                    lines.append((percent(elapsed, remaining: reading.timeRemaining), true))
                }
                if showRemainingBeside {
                    lines.append((remaining.flatMap { $0.isEmpty ? nil : $0 } ?? "—", true))
                }
            }
            if let window, !lines.isEmpty {
                lines[0].text = "\(window) \(lines[0].text)"
                if lines.count == 1 { widthExtras = widthExtras.map { "\(window) \($0)" } }
            }
            switch lines.count {
            case 0: return []
            case 1, 2: return [(lines, widthExtras)]
            default: return [(Array(lines.prefix(2)), []), (Array(lines.suffix(1)), [])]
            }
        }

        let besideColumns = dials.map { dial -> [BesideColumn] in
            if let split = dial.codexSplit {
                let shortColumns = split.short.map {
                    besideReadings(used: $0.usedPct, elapsed: $0.elapsedPct, remaining: $0.remaining, window: "5h")
                } ?? []
                let weekly = split.weekly
                return shortColumns + besideReadings(used: weekly.usedPct, elapsed: weekly.elapsedPct,
                                                      remaining: weekly.remaining, window: "7d")
            }
            let usedIdx = min(max(dial.displayedUsedIndex, 0), max(dial.usedPcts.count - 1, 0))
            let used = dial.usedPcts.indices.contains(usedIdx) ? dial.usedPcts[usedIdx] : nil
            return besideReadings(used: used, elapsed: dial.elapsedPct, remaining: dial.remaining)
        }
        let columnCount = besideColumns.map(\.count).max() ?? 0
        let columnWidths = (0..<columnCount).map { col in
            besideColumns.compactMap { columns -> CGFloat? in
                guard columns.indices.contains(col) else { return nil }
                let column = columns[col]
                let font = column.lines.count > 1 ? m.dualFont : (columns.count == 1 ? m.singleFont : m.besideRemainingFont)
                return textWidth(column.lines.map(\.text) + column.alternatives, font: font, besideKern: m.besideKern)
            }.max() ?? 0
        }

        var width: CGFloat = imageEdgePadding
        for (i, dial) in dials.enumerated() {
            if i > 0 { width += m.ringGap }
            if showAvatarsBeside, dial.showAvatar { width += m.avatar + m.avatarGap }
            width += m.ringD
            for colWidth in columnWidths.prefix(besideColumns[i].count) {
                width += m.metricGap + colWidth
            }
        }
        width += imageEdgePadding

        let image = NSImage(size: NSSize(width: width, height: m.height), flipped: true) { _ in
            var x: CGFloat = imageEdgePadding
            for (i, dial) in dials.enumerated() {
                if i > 0 { x += m.ringGap }
                let avatarColor: NSColor = {
                    if let custom = dial.avatarColor { return custom }
                    if colorMode == .byLevel, let brand = dial.brandColors.first ?? nil {
                        return brand
                    }
                    return ink
                }()
                if showAvatarsBeside, dial.showAvatar {
                    BarIcon.drawAvatar(
                        dial.avatar,
                        in: NSRect(x: x, y: m.midY - m.avatar / 2, width: m.avatar, height: m.avatar),
                        ink: avatarColor
                    )
                    x += m.avatar + m.avatarGap
                }
                let cx = x + m.ringR
                drawDial(
                    dial,
                    at: CGPoint(x: cx, y: m.midY),
                    colorMode: colorMode,
                    ringCenter: ringCenter,
                    avatarColor: avatarColor,
                    reading: reading,
                    ink: ink,
                    metrics: m
                )
                x += m.ringD
                let columns = besideColumns[i]
                for (col, column) in columns.enumerated() {
                    let lines = column.lines
                    let labelX = x + m.metricGap
                    let colWidth = columnWidths[col]
                    if lines.count == 2 {
                        drawText(lines[0].text, x: labelX, midY: m.midY - m.dualLineOffset, font: m.dualFont, ink: ink, besideKern: m.besideKern)
                        drawText(
                            lines[1].text,
                            x: labelX,
                            midY: m.midY + m.dualLineOffset,
                            font: m.dualFont,
                            ink: lines[1].faded ? ink.withAlphaComponent(0.72) : ink,
                            besideKern: m.besideKern
                        )
                    } else if let only = lines.first {
                        let loneColumn = columns.count == 1
                        let font = loneColumn ? m.singleFont : m.besideRemainingFont
                        drawText(
                            only.text,
                            x: labelX,
                            midY: m.midY,
                            font: font,
                            ink: only.faded ? ink.withAlphaComponent(0.85) : ink,
                            besideKern: m.besideKern
                        )
                    }
                    x += m.metricGap + colWidth
                }
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - Dial drawing

    private static func drawDial(
        _ dial: Dial,
        at center: CGPoint,
        colorMode: IconColorMode,
        ringCenter: RingCenterContent,
        avatarColor: NSColor,
        reading: Reading,
        ink: NSColor,
        metrics m: Metrics
    ) {
        if let split = dial.codexSplit {
            drawCodexSplit(split, at: center, reading: reading, colorMode: colorMode,
                           ringCenter: ringCenter, ink: ink, metrics: m)
            return
        }
        let stroke = dial.usedPcts.count > 1 ? m.quotaStroke : m.singleStroke
        let hasTimeline = dial.elapsedPct != nil

        if let elapsed = dial.elapsedPct {
            drawTimelineTrack(at: center, elapsedPct: elapsed, segmentCount: dial.segmentCount,
                              showsRemaining: reading.timeRemaining, ink: ink, metrics: m)
        }

        for (index, used) in dial.usedPcts.enumerated() {
            let radius = hasTimeline
                ? usedRadiusTimeline(index: index, stroke: stroke, metrics: m)
                : usedRadiusWithoutTimeline(index: index, stroke: stroke, metrics: m)
            let brand = index < dial.brandColors.count ? dial.brandColors[index] : nil
            let tint = colorMode == .byLevel ? brand : nil
            let fill = RingDialSegments.progressRange(used, showsRemaining: reading.quotaRemaining)
            let emptyTint = fill?.isEmpty != false ? tint?.withAlphaComponent(0.45) : nil
            strokeFullCircle(at: center, radius: radius, color: emptyTint ?? ink.withAlphaComponent(0.18), width: stroke)
            guard let fill, !fill.isEmpty else { continue }

            let color = tint ?? ink
            let blinkOff = index < dial.blinkOff.count && dial.blinkOff[index]
            strokePctArc(
                at: center,
                radius: radius,
                fromPct: fill.lowerBound,
                toPct: fill.upperBound,
                color: blinkOff ? color.withAlphaComponent(0.35) : color,
                width: stroke
            )
        }

        switch ringCenter {
        case .none:
            break
        case .remaining:
            if let rem = dial.remaining, !rem.isEmpty {
                drawCenterRemaining(rem, at: center, font: m.centerFont, kern: m.centerKern, ink: ink)
            }
        case .icon:
            guard dial.showAvatar else { break }
            let last = max(dial.usedPcts.count - 1, 0)
            let innerR = hasTimeline
                ? usedRadiusTimeline(index: last, stroke: stroke, metrics: m)
                : usedRadiusWithoutTimeline(index: last, stroke: stroke, metrics: m)
            // Radial inset chosen for each mark; preserve the shared 50% opacity.
            let inset: CGFloat
            switch dial.avatar {
            case .cursor: inset = 0.5
            case .grok: inset = 0.5
            case .codex: inset = 0.8
            }
            let s = max(0, (innerR - stroke / 2 - inset) * 2)
            BarIcon.drawAvatar(
                dial.avatar,
                in: NSRect(x: center.x - s / 2, y: center.y - s / 2, width: s, height: s),
                ink: avatarColor,
                opacity: 0.5
            )
        }
    }

    private static func drawCodexSplit(
        _ split: CodexSplit, at center: CGPoint, reading: Reading, colorMode: IconColorMode,
        ringCenter: RingCenterContent, ink: NSColor, metrics m: Metrics
    ) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let usedR = usedRadiusTimeline(index: 0, stroke: m.singleStroke, metrics: m)

        func paint(_ period: SplitPeriod, on lobe: ClosedRange<CGFloat>, count: Int) {
            func fill(_ span: Range<Double>, radius: CGFloat, stroke: CGFloat, ink: NSColor) {
                guard !span.isEmpty else { return }
                let outer = radius + stroke / 2
                let inner = radius - stroke / 2
                func angle(_ percent: Double, radius: CGFloat) -> CGFloat {
                    // Parallel end faces offset by half the 1 pt seam gap.
                    let inset = asin(0.5 / radius)
                    let start = CGFloat(lobe.lowerBound - 90) * .pi / 180 + inset
                    let sweep = CGFloat(lobe.upperBound - lobe.lowerBound) * .pi / 180 - 2 * inset
                    return start + sweep * CGFloat(percent) / 100
                }
                let outerStart = angle(span.lowerBound, radius: outer)
                let outerEnd = angle(span.upperBound, radius: outer)
                let innerEnd = angle(span.upperBound, radius: inner)
                let path = CGMutablePath()
                path.addArc(center: center, radius: outer, startAngle: outerStart, endAngle: outerEnd, clockwise: false)
                path.addLine(to: CGPoint(x: center.x + inner * cos(innerEnd), y: center.y + inner * sin(innerEnd)))
                path.addArc(center: center, radius: inner, startAngle: innerEnd,
                            endAngle: angle(span.lowerBound, radius: inner), clockwise: true)
                path.closeSubpath()
                context.setFillColor(ink.cgColor)
                context.addPath(path)
                context.fillPath()
            }

            let elapsed = RingDialSegments.progressRange(period.elapsedPct, showsRemaining: reading.timeRemaining)
            let outerRadius = Double(m.outerR)
            let sweep = (lobe.upperBound - lobe.lowerBound) * Double.pi / 180 - 2 * asin(0.5 / outerRadius)
            let gap = 0.65 / (outerRadius * sweep) * 100
            let segment = (100 - Double(count - 1) * gap) / Double(count)
            for index in 0..<count {
                let start = Double(index) * (segment + gap)
                let end = index == count - 1 ? 100 : start + segment
                let span = start..<end
                fill(span, radius: m.outerR, stroke: m.timelineStroke, ink: ink.withAlphaComponent(0.22))
                if let elapsed {
                    fill(elapsed.clamped(to: span), radius: m.outerR, stroke: m.timelineStroke,
                         ink: ink.withAlphaComponent(0.92))
                }
            }
            let quota = RingDialSegments.progressRange(period.usedPct, showsRemaining: reading.quotaRemaining)
            let tint = colorMode == .byLevel ? period.quotaColor : nil
            let emptyTint = quota?.isEmpty != false ? tint?.withAlphaComponent(0.45) : nil
            fill(0..<100, radius: usedR, stroke: m.singleStroke, ink: emptyTint ?? ink.withAlphaComponent(0.18))
            if let quota {
                let quotaInk = tint ?? ink
                fill(quota, radius: usedR, stroke: m.singleStroke,
                     ink: period.blinkOff ? quotaInk.withAlphaComponent(0.35) : quotaInk)
            }
        }

        if let short = split.short { paint(short, on: -75...75, count: 5) }
        paint(split.weekly, on: 75...285, count: 7)
        // Two reset times cannot share the center. The beside-meter labels retain both.
        if ringCenter != .none {
            let size = 2 * (usedR - m.singleStroke / 2 - 0.8)
            BarIcon.drawAvatar(.codex, in: CGRect(x: center.x - size / 2, y: center.y - size / 2,
                                                  width: size, height: size), ink: ink, opacity: 0.5)
        }
    }

    private static func usedRadiusTimeline(index: Int, stroke: CGFloat, metrics m: Metrics) -> CGFloat {
        var r = m.outerR - m.timelineStroke / 2 - m.ringGapStroke - stroke / 2
        for _ in 0..<index { r -= stroke + m.ringGapStroke }
        return r
    }

    private static func usedRadiusWithoutTimeline(index: Int, stroke: CGFloat, metrics m: Metrics) -> CGFloat {
        var r = m.outerR - stroke / 2
        for _ in 0..<index { r -= stroke + m.ringGapStroke }
        return r
    }

    private static func drawTimelineTrack(
        at c: CGPoint, elapsedPct: Double, segmentCount: Int?, showsRemaining: Bool, ink: NSColor, metrics m: Metrics
    ) {
        let progress = RingDialSegments.progressRange(elapsedPct, showsRemaining: showsRemaining)
        let track = ink.withAlphaComponent(0.22)
        let highlight = ink.withAlphaComponent(0.92)
        if let segmentCount {
            for span in ElapsedRingSegmentation.spans(count: segmentCount, radius: Double(m.outerR)) {
                strokePctArc(at: c, radius: m.outerR, fromPct: span.start, toPct: span.end, color: track, width: m.timelineStroke)
                if let progress {
                    strokePctArc(at: c, radius: m.outerR, fromPct: max(progress.lowerBound, span.start),
                                 toPct: min(progress.upperBound, span.end), color: highlight, width: m.timelineStroke)
                }
            }
            return
        }
        strokeFullCircle(at: c, radius: m.outerR, color: track, width: m.timelineStroke)
        if let progress {
            strokePctArc(at: c, radius: m.outerR, fromPct: progress.lowerBound, toPct: progress.upperBound,
                         color: highlight, width: m.timelineStroke)
        }
    }

    private static func strokeFullCircle(at c: CGPoint, radius: CGFloat, color: NSColor, width: CGFloat) {
        let path = NSBezierPath(ovalIn: NSRect(
            x: c.x - radius,
            y: c.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .butt
        path.stroke()
    }

    private static func strokePctArc(
        at c: CGPoint,
        radius: CGFloat,
        fromPct: Double,
        toPct: Double,
        color: NSColor,
        width: CGFloat
    ) {
        guard toPct > fromPct + 0.05 else { return }
        // Flipped image (y↓): 0% at 12 o'clock, progressing clockwise on screen.
        // Path angles: 0 = 3 o'clock; CCW in path space = CW on screen when flipped.
        let startAngle = -90 + fromPct * 3.6
        let endAngle = -90 + toPct * 3.6
        let path = NSBezierPath()
        path.appendArc(
            withCenter: c,
            radius: radius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .butt
        path.stroke()
    }

    // MARK: - Labels / avatars

    private static func drawCenterRemaining(
        _ text: String,
        at c: CGPoint,
        font: NSFont,
        kern: CGFloat,
        ink: NSColor
    ) {
        let attributed = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: ink,
            .kern: kern,
        ])
        let size = attributed.size()
        attributed.draw(at: NSPoint(x: c.x - size.width / 2, y: c.y - size.height / 2))
    }

    /// Negative tracking on beside labels, scaled from the 8pt dual-stack kern.
    private static func tracking(for text: String, font: NSFont, besideKern: CGFloat) -> CGFloat {
        besideKern * (font.pointSize / 8)
    }

    private static func textWidth(_ texts: [String], font: NSFont, besideKern: CGFloat) -> CGFloat {
        ceil(texts.map { text in
            NSAttributedString(string: text, attributes: [
                .font: font,
                .kern: tracking(for: text, font: font, besideKern: besideKern),
            ]).size().width
        }.max() ?? 0)
    }

    private static func drawText(
        _ text: String,
        x: CGFloat,
        midY: CGFloat,
        font: NSFont,
        ink: NSColor,
        besideKern: CGFloat
    ) {
        let attributed = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: ink,
            .kern: tracking(for: text, font: font, besideKern: besideKern),
        ])
        attributed.draw(at: NSPoint(x: x, y: midY - attributed.size().height / 2))
    }
}
