import SwiftUI
import QuotAICore

/// Billing blues (pace-independent). Light / dark overlay tokens from the prototype.
private enum BillingBlue {
    static func span(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0xb4 / 255, green: 0xd3 / 255, blue: 0xea / 255)
            : Color(red: 0xbe / 255, green: 0xd9 / 255, blue: 0xed / 255)
    }

    static func weekly(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0x6f / 255, green: 0x9f / 255, blue: 0xc8 / 255)
            : Color(red: 0x53 / 255, green: 0x8d / 255, blue: 0xb8 / 255)
    }

    static func short(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0x2c / 255, green: 0x5f / 255, blue: 0x97 / 255)
            : Color(red: 0x21 / 255, green: 0x49 / 255, blue: 0x72 / 255)
    }

    static func track(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color(red: 0xd2 / 255, green: 0xd2 / 255, blue: 0xd7 / 255)
    }
}

/// Weekly + short fills mapped onto one time axis. Shared by continuous and calendar tiles.
private struct BillingWindowMarks: View {
    var axisStart: Date
    var axisEnd: Date
    var clipStart: Date
    var clipEnd: Date
    var weekly: [CodexBillingPlotWindow]
    var short: [CodexBillingPlotWindow]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let span = axisEnd.timeIntervalSince(axisStart)
            ZStack(alignment: .leading) {
                ForEach(weekly) { window in
                    if let r = rect(window.start, window.end, width: w, span: span) {
                        let used = CGFloat(min(max(window.usedPercent / 100, 0), 1))
                        ZStack(alignment: .bottom) {
                            Rectangle().fill(BillingBlue.span(colorScheme))
                            Rectangle().fill(BillingBlue.weekly(colorScheme))
                                .frame(height: h * used)
                        }
                        .frame(width: r.width, height: h)
                        .offset(x: r.x)
                        .help(tip(window))
                    }
                }
                ForEach(short) { window in
                    if let r = rect(window.start, window.end, width: w, span: span) {
                        let used = CGFloat(min(max(window.usedPercent / 100, 0), 1))
                        let markH = h * used
                        if markH > 0.5 {
                            Rectangle().fill(BillingBlue.short(colorScheme))
                                .frame(width: r.width, height: markH)
                                .frame(width: r.width, height: h, alignment: .bottom)
                                .offset(x: r.x)
                                .help(tip(window))
                        }
                    }
                }
            }
        }
    }

    /// Fractional x position of `now` on this axis, when inside the clip.
    static func nowFraction(
        axisStart: Date, axisEnd: Date, clipStart: Date, clipEnd: Date, now: Date
    ) -> CGFloat? {
        let span = axisEnd.timeIntervalSince(axisStart)
        guard span > 0, now >= clipStart, now <= clipEnd else { return nil }
        return CGFloat(now.timeIntervalSince(axisStart) / span)
    }

    private func rect(
        _ start: Date, _ end: Date, width: CGFloat, span: TimeInterval
    ) -> (x: CGFloat, width: CGFloat)? {
        guard span > 0 else { return nil }
        let a = max(start, clipStart)
        let b = min(end, clipEnd)
        guard b > a else { return nil }
        let x = CGFloat(a.timeIntervalSince(axisStart) / span) * width
        return (x, max(CGFloat(b.timeIntervalSince(a) / span) * width, 1))
    }

    private func tip(_ window: CodexBillingPlotWindow) -> String {
        let fmt = Date.FormatStyle.dateTime.month(.abbreviated).day().hour().minute()
        let name = window.kind == .weekly ? "Weekly" : "5-hour"
        return "\(name): \(window.start.formatted(fmt)) – \(window.end.formatted(fmt)) · \(QuotaPercent.display(window.usedPercent))% used"
    }
}

/// Continuous or day-segmented one-row monthly plot (matches usage-bar height).
struct CodexMonthlyTimelinePlot: View {
    var cycleStart: Date
    var cycleEnd: Date
    var weekly: [CodexBillingPlotWindow]
    var short: [CodexBillingPlotWindow]
    var now: Date
    var segmented: Bool
    var showDayNumbers: Bool

    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsed = false
    @Environment(\.colorScheme) private var colorScheme

    private var billingDays: [Date] {
        CodexBillingPlotModel.billingDays(cycleStart: cycleStart, cycleEnd: cycleEnd)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if showDayNumbers {
                dayNumbersRow
            }
            GeometryReader { geo in
                let width = geo.size.width
                let height = geo.size.height
                let nowX = showCurrentElapsed
                    ? BillingWindowMarks.nowFraction(
                        axisStart: cycleStart, axisEnd: cycleEnd,
                        clipStart: cycleStart, clipEnd: cycleEnd, now: now
                    ).map { $0 * width }
                    : nil
                ZStack {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(BillingBlue.track(colorScheme))
                    BillingWindowMarks(
                        axisStart: cycleStart, axisEnd: cycleEnd,
                        clipStart: cycleStart, clipEnd: cycleEnd,
                        weekly: weekly, short: short
                    )
                }
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .mask {
                    if segmented {
                        let days = max(billingDays.count, 1)
                        let gap: CGFloat = 2.4
                        let slot = max((width - gap * CGFloat(days - 1)) / CGFloat(days), 1)
                        HStack(spacing: gap) {
                            ForEach(0..<days, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .frame(width: slot, height: height)
                            }
                        }
                        .frame(width: width, height: height, alignment: .leading)
                    } else {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if let nowX {
                        CardsBarNowMark(x: nowX, barHeight: height)
                    }
                }
            }
            .frame(height: 14)
        }
        .accessibilityLabel("Monthly billing timeline")
    }

    /// Equal-width day-of-month labels centered on each cycle day slot (matches proto).
    private var dayNumbersRow: some View {
        let calendar = Calendar.current
        return HStack(spacing: 0) {
            ForEach(billingDays, id: \.self) { day in
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(size: 7).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mon–Sun calendar tiles (~30 pt day plots). Reuses `BillingWindowMarks`.
struct CodexMonthlyCalendarView: View {
    var cycleStart: Date
    var cycleEnd: Date
    var weekly: [CodexBillingPlotWindow]
    var short: [CodexBillingPlotWindow]
    var now: Date
    var showDayNumbers: Bool

    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsed = false
    @Environment(\.colorScheme) private var colorScheme

    private var calendar: Calendar { .current }

    var body: some View {
        let days = CodexBillingPlotModel.billingDays(
            cycleStart: cycleStart, cycleEnd: cycleEnd, calendar: calendar
        )
        let pad = days.first.map { CodexBillingPlotModel.mondayIndex($0, calendar: calendar) } ?? 0
        let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 7)

        VStack(alignment: .leading, spacing: 3) {
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"], id: \.self) { label in
                    Text(label)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(0..<pad, id: \.self) { _ in Color.clear.frame(height: 30) }
                ForEach(days, id: \.self) { dayTile($0, first: days.first) }
            }
        }
        .accessibilityLabel("Billing calendar")
    }

    private func dayTile(_ dayStart: Date, first: Date?) -> some View {
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart)
            ?? dayStart.addingTimeInterval(86_400)
        let clipStart = max(dayStart, cycleStart)
        let clipEnd = min(dayEnd, cycleEnd)
        let dayWeekly = weekly.filter {
            CodexBillingUtilization.overlapSeconds(
                aStart: $0.start, aEnd: $0.end, bStart: clipStart, bEnd: clipEnd
            ) > 0
        }
        let daily = CodexBillingUtilization.dailyUsedPercent(
            windows: dayWeekly.map(\.allowanceWindow),
            dayStart: dayStart, dayEnd: dayEnd,
            cycleStart: cycleStart, asOf: now, cycleEnd: cycleEnd
        )
        let n = calendar.component(.day, from: dayStart)
        let label = (n == 1 || dayStart == first)
            ? dayStart.formatted(.dateTime.month(.abbreviated).day())
            : "\(n)"
        let isToday = calendar.isDate(dayStart, inSameDayAs: now)

        return ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(BillingBlue.track(colorScheme))
            BillingWindowMarks(
                axisStart: dayStart, axisEnd: dayEnd,
                clipStart: clipStart, clipEnd: clipEnd,
                weekly: weekly, short: short
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

            if showCurrentElapsed,
               let frac = BillingWindowMarks.nowFraction(
                axisStart: dayStart, axisEnd: dayEnd,
                clipStart: clipStart, clipEnd: clipEnd, now: now
               ) {
                GeometryReader { geo in
                    CardsBarNowMark(x: frac * geo.size.width, barHeight: geo.size.height)
                }
            }

            VStack {
                HStack {
                    Spacer(minLength: 0)
                    if showDayNumbers {
                        Text(label)
                            .font(.system(size: 9, weight: isToday ? .semibold : .regular))
                            .foregroundStyle(isToday ? Color.accentColor : Color.secondary)
                    }
                }
                .padding(2)
                Spacer(minLength: 0)
                if let daily {
                    Text(String(format: "%.1f%%", daily))
                        .font(.system(size: 9, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white)
                        .shadow(color: BillingBlue.short(colorScheme), radius: 2)
                        .padding(.bottom, 2)
                }
            }
        }
        .frame(height: 30)
        .accessibilityLabel(label)
    }
}

/// Swatch row for the monthly info disclosure.
struct CodexBillingLegend: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 8) {
            swatch(BillingBlue.span(colorScheme), "Weekly window")
            swatch(BillingBlue.weekly(colorScheme), "Weekly used")
            swatch(BillingBlue.short(colorScheme), "5-hour used")
            HStack(spacing: 4) {
                CardsBarMarkChrome(
                    fill: Color.primary,
                    height: 8 + CardsBarMarkerMetrics.extend * 2
                )
                Text("Current elapsed").font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
    }

    private func swatch(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 8, height: 5)
            Text(title).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}
