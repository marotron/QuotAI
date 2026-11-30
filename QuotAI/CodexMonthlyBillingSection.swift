import SwiftUI
import QuotAICore

/// Collapsible monthly billing block with continuous / segmented / calendar plots.
struct CodexMonthlyBillingSection: View {
    var billingDates: CodexBillingCycleDates
    var plotWindows: [CodexBillingPlotWindow]
    var now: Date
    @Binding var segmented: Bool
    @Binding var showDays: Bool
    @Binding var calendar: Bool
    @State private var infoExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()

            HStack(spacing: 4) {
                Text("Monthly billing cycle")
                    .font(.system(size: 10, weight: .semibold))
                Button {
                    infoExpanded.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 10))
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Monthly billing information")
                .accessibilityValue(infoExpanded ? "Expanded" : "Collapsed")

                Spacer(minLength: 4)

                if case .known(let start, let end) = billingDates {
                    Text(dateRangeLabel(start: start, end: end))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    if billingDates.isAvailable {
                        Text("·")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }

                if billingDates.isAvailable {
                    QuotaSubtleIconToggle(title: "Segments", glyph: .segments, isOn: segmented) {
                        if calendar { calendar = false }
                        segmented.toggle()
                    }
                    QuotaSubtleIconToggle(title: "Days", glyph: .days, isOn: showDays) {
                        showDays.toggle()
                    }
                    QuotaSubtleIconToggle(title: "Calendar", glyph: .calendar, isOn: calendar) {
                        calendar.toggle()
                        if calendar { segmented = false }
                    }
                }
            }
            .frame(minHeight: 16)

            if infoExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    CodexBillingLegend()
                    Text(infoCopy)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            switch billingDates {
            case .unavailable:
                Text("Set plan auto-renewal date in Settings → Account")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                    .accessibilityLabel("Set plan auto-renewal date in Settings, Account")
            case .known(let start, let end):
                let weekly = plotWindows.filter { $0.kind == .weekly }
                let short = CodexBillingPlotModel.shortClippedToWeekly(
                    plotWindows.filter { $0.kind == .short },
                    weekly: weekly
                )

                if calendar {
                    CodexMonthlyCalendarView(
                        cycleStart: start,
                        cycleEnd: end,
                        weekly: weekly,
                        short: short,
                        now: now,
                        showDayNumbers: showDays
                    )
                } else {
                    CodexMonthlyTimelinePlot(
                        cycleStart: start,
                        cycleEnd: end,
                        weekly: weekly,
                        short: short,
                        now: now,
                        segmented: segmented,
                        showDayNumbers: showDays
                    )
                }

                paceFooter(weekly: weekly, cycleStart: start, cycleEnd: end)
            }
        }
    }

    private var infoCopy: String {
        "Monthly pace compares dated weekly allowance equivalents to an ideal of one weekly allowance every seven elapsed days. Five-hour usage is plotted separately and excluded from the sum. Cycle bounds come from the plan auto-renewal date in Settings → Account. Height is window percentage used; calendar bottom text is that day’s estimated share of one weekly allowance."
    }

    private func dateRangeLabel(start: Date, end: Date) -> String {
        let fmt = Date.FormatStyle.dateTime.day().month(.abbreviated)
        return "\(start.formatted(fmt)) – \(end.formatted(fmt))"
    }

    @ViewBuilder
    private func paceFooter(
        weekly: [CodexBillingPlotWindow],
        cycleStart: Date,
        cycleEnd: Date
    ) -> some View {
        let elapsed = CodexBillingUtilization.billingElapsedPercent(
            cycleStart: cycleStart, asOf: now, cycleEnd: cycleEnd
        )
        let allowance = weekly.map(\.allowanceWindow)
        let pace = allowance.isEmpty
            ? nil
            : CodexBillingUtilization.monthlyPacePercent(
                windows: allowance, cycleStart: cycleStart, asOf: now, cycleEnd: cycleEnd
            )
        let leading: String = {
            if let pace {
                return "Monthly pace · \(pace)% of ideal"
            }
            return "Monthly pace unavailable"
        }()
        let trailing: String = {
            guard let elapsed else { return "" }
            return "\(elapsed)% of cycle elapsed"
        }()
        if !leading.isEmpty || !trailing.isEmpty {
            QuotaWindowTimingRow(leading: leading, trailing: trailing)
        }
    }
}

private extension CodexBillingCycleDates {
    var isAvailable: Bool {
        if case .known = self { return true }
        return false
    }
}
