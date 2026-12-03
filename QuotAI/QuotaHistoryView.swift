import AppKit
import Charts
import SwiftUI
import QuotAICore

/// Use the content's ideal height up to the visible screen. Above that,
/// retain the same layout in a scroll view.
struct FittedHistoryScroll<Content: View>: View {
    @State private var contentHeight: CGFloat = 400
    @ViewBuilder let content: () -> Content

    var body: some View {
        let availableHeight = max(240, (NSScreen.main?.visibleFrame.height ?? 800) - 64)
        ScrollView {
            content()
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self, of: { ceil($0.size.height) }) {
                    contentHeight = $0
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(contentHeight, availableHeight))
    }
}

struct QuotaName: View {
    let meter: PaceHistoryMeterId
    /// VoiceOver / help — full provider name (e.g. "Codex · 5-hour").
    let name: String
    /// Optional short kind beside the avatar ("5-hour", "Other"); brand text is omitted.
    var kind: String? = nil

    private var avatar: BarIcon.Avatar {
        switch meter {
        case .cursor, .other: return .cursor
        case .grok: return .grok
        case .codex: return .codex
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: BarIcon.templateAvatar(avatar, pointSize: 12))
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 12, height: 12)
                .accessibilityHidden(true)
            if let kind, !kind.isEmpty {
                Text(kind)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }
}

struct HistoryChartWell: View {
    @ObservedObject var history: QuotaHistoryModel
    let detached: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var editing: UUID?
    @State private var selectedElapsed: Double?
    @State private var idealPaceHovered = false
    @State private var addCurveHovered = false
    @State private var modeHover: QuotaHistoryModel.Mode?

    /// Same Y ticks as live pace chart; 87.5 hosts the rotated "Used" title.
    private let axisTicksY: [Double] = [0, 25, 50, 75, 87.5, 100]
    private var axisTicksX: [Double] { PaceHistoryChartZoom.fullAxisTickValues }
    private static let axisTertiary = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
    /// Same grey as live pace Ideal diagonal / legend swatch.
    private static let idealPaceColor = Color(red: 0x86 / 255, green: 0x86 / 255, blue: 0x8b / 255)
    private var chartBoxBorder: Color {
        colorScheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color(red: 0xd2 / 255, green: 0xd2 / 255, blue: 0xd7 / 255)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            chart
            HStack(spacing: 6) {
                historyModeSwitcher
                Spacer(minLength: 0)
                Button {
                    history.idealPace.toggle()
                } label: {
                    Label {
                        Text("Ideal pace")
                    } icon: {
                        // Discrete capsules match Live pace legend Ideal swatch.
                        HStack(spacing: 1.5) {
                            Capsule()
                                .fill(idealPaceHovered ? Color.white : Self.idealPaceColor)
                                .frame(width: 2.5, height: 1.5)
                            Capsule()
                                .fill(idealPaceHovered ? Color.white : Self.idealPaceColor)
                                .frame(width: 2.5, height: 1.5)
                            Capsule()
                                .fill(idealPaceHovered ? Color.white : Self.idealPaceColor)
                                .frame(width: 2.5, height: 1.5)
                        }
                        .frame(width: 12, height: 8)
                    }
                    .opacity(history.idealPace ? 1 : 0.4)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                }
                .buttonStyle(PanelActionButtonStyle(
                    isHovered: idealPaceHovered,
                    idleBackground: history.idealPace ? Color.primary.opacity(0.06) : .clear
                ))
                .onContinuousHover { phase in
                    switch phase {
                    case .active: idealPaceHovered = true
                    case .ended: idealPaceHovered = false
                    }
                }
                .help(history.idealPace ? "Hide Ideal pace" : "Show Ideal pace")
                .accessibilityAddTraits(history.idealPace ? .isSelected : [])
            }
            Divider()
            if history.mode == .history { browser }
            else { plottedRows }
        }
        .onChange(of: history.mode) { _, _ in
            selectedElapsed = nil
            editing = nil
        }
        .onChange(of: history.browsedWindow) { _, _ in selectedElapsed = nil }
        .controlSize(.small)
        // Match Cards timing / stats type (QuotaWindowTimingRow).
        .font(.system(size: 10))
        .padding(9)
        .background {
            PanelChrome.fill(.quaternary.opacity(0.48), minimum: PanelChrome.trackMinimum)
        }
        .clipShape(PanelChrome.continuous(minimum: PanelChrome.trackMinimum))
        .containerShape(PanelChrome.continuous(minimum: PanelChrome.trackMinimum))
    }

    private var historyModeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(QuotaHistoryModel.Mode.allCases, id: \.self) { mode in
                let selected = history.mode == mode
                let hovered = modeHover == mode
                Button {
                    history.mode = mode
                } label: {
                    Text(mode.rawValue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                }
                .buttonStyle(PanelActionButtonStyle(
                    isHovered: hovered,
                    idleBackground: selected ? Color.primary.opacity(0.06) : .clear
                ))
                .onContinuousHover { phase in
                    switch phase {
                    case .active: modeHover = mode
                    case .ended:
                        if modeHover == mode { modeHover = nil }
                    }
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2)
        .background {
            PanelChrome.fill(Color.primary.opacity(0.035), minimum: PanelChrome.buttonRadius + 2)
                .overlay {
                    PanelChrome.strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5, minimum: PanelChrome.buttonRadius + 2)
                }
        }
        .containerShape(PanelChrome.continuous(minimum: PanelChrome.buttonRadius + 2))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quota history")
    }

    private var chart: some View {
        Chart {
            if history.idealPace {
                ForEach([0.0, 100.0], id: \.self) { pct in
                    LineMark(x: .value("Elapsed", pct), y: .value("Used", pct), series: .value("Curve", "Ideal"))
                        .foregroundStyle(.secondary.opacity(0.65))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            }
            ForEach(history.displayedCurves) { curve in
                if let window = history.window(curve.window), let trace = window.trace {
                    let readings = trace.plottedReadings
                    let color = curve.color.resolved(for: window)
                    let pattern = curve.pattern == .automatic ? window.defaultPattern : curve.pattern
                    ForEach(Array(readings.enumerated()), id: \.offset) { _, reading in
                        if readings.count == 1 {
                            PointMark(x: .value("Elapsed", reading.elapsedPct),
                                      y: .value("Used", reading.usedPct))
                                .foregroundStyle(color)
                                .symbolSize(16)
                        } else {
                            LineMark(x: .value("Elapsed", reading.elapsedPct),
                                     y: .value("Used", reading.usedPct),
                                     series: .value("Curve", curve.id.uuidString))
                                .foregroundStyle(color)
                                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: pattern.dash))
                                .interpolationMethod(.linear)
                        }
                    }
                }
            }
            if let selectedElapsed {
                RuleMark(x: .value("Elapsed", selectedElapsed)).foregroundStyle(.secondary)
            }
        }
        .chartXScale(domain: 0...100)
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: axisTicksX) { value in
                if let n = value.as(Double.self), !isPlotPerimeterTick(n),
                   abs(n - 87.5) > 0.01, abs(n - 83.5) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
                if let n = value.as(Double.self) {
                    AxisValueLabel { historyXTickLabel(n) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(preset: .inset, position: .leading, values: axisTicksY) { value in
                if let n = value.as(Double.self), !isPlotPerimeterTick(n),
                   abs(n - 87.5) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
                AxisValueLabel(anchor: .leading) {
                    if let n = value.as(Double.self) {
                        historyYTickLabel(n)
                    }
                }
            }
        }
        .chartPlotStyle { plotArea in
            plotArea
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(chartBoxBorder.opacity(0.8), lineWidth: 0.5)
            )
        }
        .chartXSelection(value: $selectedElapsed)
        .chartLegend(.hidden)
        .frame(height: detached ? 255 : 180)
        .accessibilityLabel("Quota used versus percentage of each window elapsed")
    }

    private func isPlotPerimeterTick(_ n: Double) -> Bool {
        abs(n) < 0.5 || abs(n - 100) < 0.5
    }

    @ViewBuilder
    private func historyXTickLabel(_ n: Double) -> some View {
        if abs(n - 83.5) < 0.5 {
            Text("Elapsed")
                .font(.system(size: 9))
                .foregroundStyle(Self.axisTertiary)
                .offset(x: -5)
        } else if abs(n - 87.5) < 0.5 {
            Text("100%")
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.axisTertiary)
                .offset(x: 20)
        } else if abs(n) >= 0.5 {
            Text(historyTickText(n))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.axisTertiary)
        }
    }

    @ViewBuilder
    private func historyYTickLabel(_ n: Double) -> some View {
        if abs(n - 87.5) < 0.5 {
            Text("Used")
                .font(.system(size: 9))
                .foregroundStyle(Self.axisTertiary)
                .fixedSize()
                .rotationEffect(.degrees(90))
                .frame(width: 11, height: 30)
                .offset(x: 0, y: 8)
        } else {
            Text(abs(n) < 0.5 ? "0" : historyTickText(n))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.axisTertiary)
                .shadow(color: Color(nsColor: .windowBackgroundColor).opacity(0.55), radius: 0.75)
                .padding(.leading, 0)
                .padding(.top, 16)
        }
    }

    private func historyTickText(_ n: Double) -> String {
        String(Int(n.rounded())) + "%"
    }

    @ViewBuilder private var browser: some View {
        if let selected = history.browsedWindow, let window = history.window(selected) {
            let meter = selected.meter
            HStack(spacing: 6) {
                Text("Browse by quota")
                    .foregroundStyle(.secondary)
                HistoryQuotaMenu(meter: meter, history: history)
                    .frame(width: 92, height: 20)
                Spacer(minLength: 0)
                if let selectedElapsed {
                    Text("\(Int(selectedElapsed.rounded()))% elapsed")
                        .foregroundStyle(.secondary)
                }
                usedReadout(window)
            }
            .accessibilityElement(children: .contain)
            let windows = history.browsingAllSeries
                ? history.windows.sorted { $0.id.start > $1.id.start }
                : history.windows(for: meter)
            if windows.count <= 5 {
                VStack(spacing: 0) {
                    ForEach(windows) { item in
                        historyRow(item)
                        if item.id != windows.last?.id { Divider() }
                    }
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(windows) { item in
                            historyRow(item)
                            if item.id != windows.last?.id { Divider() }
                        }
                    }
                }
                .frame(height: 170)
            }
        } else {
            Text("No saved quota readings.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func historyRow(_ item: HistoryWindow) -> some View {
        let inComparison = history.contains(item.id)
        HStack(spacing: 5) {
            Button {
                history.browse(item.id)
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(item.id == history.browsedWindow ? Color.accentColor : .clear)
                        .frame(width: 5, height: 5)
                    if history.browsingAllSeries {
                        QuotaName(meter: item.id.meter, name: item.meterName, kind: item.kindLabel)
                            .frame(width: 70, alignment: .leading)
                    }
                    Text(item.dateLabel).lineLimit(1)
                    Spacer(minLength: 2)
                    Text(item.compact ? "Archived · compacted" : item.periodLabel)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(item.id == history.browsedWindow ? .isSelected : [])
            Button {
                history.addToComparison(item.id)
            } label: {
                Image(systemName: inComparison ? "checkmark" : "plus")
                    .frame(width: 13)
            }
            .buttonStyle(CompactPlotChromeButtonStyle(horizontalPadding: 6, selected: inComparison))
            .disabled(inComparison)
            .accessibilityAddTraits(inComparison ? .isSelected : [])
            .help(inComparison ? "Added to Compare" : "Add to Compare")
            .accessibilityLabel((inComparison ? "Already in Compare: " : "Add to Compare: ") + item.dateLabel)
        }
        .frame(minHeight: 33)
    }

    private var plottedRows: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Plotted windows").fontWeight(.semibold)
                Spacer()
                if let selectedElapsed { Text("\(Int(selectedElapsed.rounded()))% elapsed").foregroundStyle(.secondary) }
                if let available = history.windows.first(where: { !history.contains($0.id) }) {
                    Button {
                        history.addToComparison(available.id)
                    } label: {
                        Label("Add curve", systemImage: "plus")
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                    }
                    .buttonStyle(PanelActionButtonStyle(isHovered: addCurveHovered))
                    .onContinuousHover { phase in
                        switch phase {
                        case .active: addCurveHovered = true
                        case .ended: addCurveHovered = false
                        }
                    }
                }
            }
            if history.curves.isEmpty { Text("Add windows from History to compare them.").foregroundStyle(.secondary) }
            ForEach($history.curves) { $curve in
                if let window = history.window(curve.window) {
                    Divider()
                    let pattern: CurvePattern = curve.pattern == .automatic ? window.defaultPattern : curve.pattern
                    HStack(spacing: 6) {
                        Button {
                            history.toggleCurveVisibility(curve.id)
                        } label: {
                            Image(systemName: curve.isVisible ? "eye" : "eye.slash")
                                .frame(width: 12)
                        }
                        .buttonStyle(CompactPlotChromeButtonStyle(horizontalPadding: 6))
                        .help(curve.isVisible ? "Hide curve" : "Show curve")
                        .accessibilityLabel((curve.isVisible ? "Hide " : "Show ") + window.meterName)
                        .accessibilityIdentifier("toggleCompareCurve")
                        .opacity(curve.isVisible ? 1 : 0.45)
                        Button {
                            editing = editing == curve.id ? nil : curve.id
                        } label: {
                            CurveSwatch(
                                color: curve.color.resolved(for: window).opacity(curve.isVisible ? 1 : 0.35),
                                dash: pattern.dash
                            )
                            .frame(width: 19, height: 10)
                        }
                        .buttonStyle(CompactPlotChromeButtonStyle(horizontalPadding: 7))
                        .help("Edit curve color and line pattern")
                        .accessibilityLabel("Style \(window.meterName), \(window.dateLabel)")
                        curvePickers($curve, window: window)
                            .opacity(curve.isVisible ? 1 : 0.55)
                        Spacer(minLength: 0)
                        usedReadout(window)
                            .opacity(curve.isVisible ? 1 : 0.55)
                        Button(role: .destructive) { history.removeFromComparison(curve.id) } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .semibold))
                                .frame(width: 10)
                        }
                        .buttonStyle(CompactPlotChromeButtonStyle(horizontalPadding: 8))
                        .accessibilityLabel("Remove \(window.meterName), \(window.dateLabel)")
                    }
                    if editing == curve.id { palette($curve, window: window).padding(.leading, 34) }

                }
            }
        }
    }

    @ViewBuilder
    private func usedReadout(_ window: HistoryWindow) -> some View {
        if let detail = usedDetail(window) {
            HStack(spacing: 4) {
                if let stamp = detail.stamp {
                    Text(stamp)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Text(detail.percent)
                    .monospacedDigit()
                    .frame(minWidth: 34, alignment: .trailing)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(detail.stamp.map { "\($0), \(detail.percent)" } ?? detail.percent)
        } else {
            Text("—").monospacedDigit().frame(minWidth: 34, alignment: .trailing)
        }
    }

    private struct UsedDetail {
        var percent: String
        var stamp: String?
    }

    private func usedDetail(_ window: HistoryWindow) -> UsedDetail? {
        guard let trace = window.trace else { return nil }
        let percent: Double
        var approximate = window.compact
        var stampDate: Date?
        if let selectedElapsed {
            guard let reading = PaceHistoryReadingPresentation.reading(
                trace.readings, at: selectedElapsed, snap: 0
            ) else { return nil }
            switch reading {
            case .saved(let sample):
                percent = sample.usedPct
                stampDate = sample.timestamp
            case .estimated(let usage):
                percent = usage
                approximate = true
                stampDate = estimatedTimestamp(in: trace.readings, at: selectedElapsed)
            }
        } else {
            percent = trace.last.usedPct
            stampDate = trace.last.timestamp
        }
        let value = percent.formatted(.number.precision(.fractionLength(window.compact ? 0 : 1)))
        let percentText = (approximate ? "≈" : "") + value + "%"
        return UsedDetail(
            percent: percentText,
            stamp: stampDate.map { formatStamp($0, multiDay: window.spansMultipleDays) }
        )
    }

    private func estimatedTimestamp(in readings: [PaceHistorySample], at elapsed: Double) -> Date? {
        guard readings.count >= 2 else { return readings.first?.timestamp }
        let ordered = readings.sorted { $0.elapsedPct < $1.elapsedPct }
        guard let after = ordered.first(where: { $0.elapsedPct >= elapsed }) else {
            return ordered.last?.timestamp
        }
        guard let before = ordered.last(where: { $0.elapsedPct <= elapsed }) else {
            return after.timestamp
        }
        if before.elapsedPct == after.elapsedPct { return before.timestamp }
        let t = (elapsed - before.elapsedPct) / (after.elapsedPct - before.elapsedPct)
        return before.timestamp.addingTimeInterval(after.timestamp.timeIntervalSince(before.timestamp) * t)
    }

    private func formatStamp(_ date: Date, multiDay: Bool) -> String {
        if multiDay {
            return date.formatted(.dateTime.day().month(.abbreviated).hour().minute())
        }
        return date.formatted(.dateTime.hour().minute())
    }

    private func curvePickers(_ curve: Binding<PlottedCurve>, window: HistoryWindow) -> some View {
        HStack(spacing: 4) {
            CompareQuotaMenu(curve: curve, window: window, history: history)
                .frame(width: 94, height: 20)
            CompareWindowMenu(curve: curve, window: window, history: history)
                .frame(width: 117, height: 20)
        }
    }

    private func palette(_ curve: Binding<PlottedCurve>, window: HistoryWindow) -> some View {
        ViewThatFits {
            HStack(spacing: 8) { colorTiles(curve, window: window); patternPicker(curve) }
            VStack(alignment: .leading, spacing: 4) { colorTiles(curve, window: window); patternPicker(curve) }
        }
    }

    private func colorTiles(_ curve: Binding<PlottedCurve>, window: HistoryWindow) -> some View {
        HStack(spacing: 4) {
            ForEach(CurveColor.allCases) { color in
                Button {
                    curve.wrappedValue.color = color
                } label: {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(color.resolved(for: window))
                        .overlay {
                            if color == .automatic {
                                Text("Auto").font(.system(size: 9, weight: .semibold)).foregroundStyle(.black)
                            } else if curve.wrappedValue.color == color {
                                Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.white).shadow(color: .black.opacity(0.7), radius: 1)
                            }
                        }
                        .frame(width: color == .automatic ? 28 : 19, height: 16)
                        .padding(2)
                        .background {
                            if curve.wrappedValue.color == color {
                                PanelChrome.strokeBorder(Color.accentColor, lineWidth: 1.5, minimum: PanelChrome.buttonRadius)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(curve.wrappedValue.color == color ? .isSelected : [])
                .accessibilityLabel(color.rawValue)
                .help(color.rawValue)
            }
        }
    }

    private func patternPicker(_ curve: Binding<PlottedCurve>) -> some View {
        Picker("Line", selection: curve.pattern) {
            ForEach(CurvePattern.allCases) { Text($0.rawValue).tag($0) }
        }
        .fixedSize()
    }
}

/// Live pace / Open chart window row above the History card — blue only on hover.
struct HistoryToolbarRow: View {
    let onLivePace: () -> Void
    let onOpenChart: () -> Void
    @State private var liveHovered = false
    @State private var openHovered = false

    var body: some View {
        HStack {
            Button(action: onLivePace) {
                Label("Live pace", systemImage: "chevron.left")
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
            }
            .buttonStyle(PanelActionButtonStyle(isHovered: liveHovered))
            .onContinuousHover { phase in
                switch phase {
                case .active: liveHovered = true
                case .ended: liveHovered = false
                }
            }
            .accessibilityIdentifier("returnToLivePace")
            Spacer()
            Button(action: onOpenChart) {
                Label("Open chart window", systemImage: "macwindow")
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
            }
            .buttonStyle(PanelActionButtonStyle(isHovered: openHovered))
            .onContinuousHover { phase in
                switch phase {
                case .active: openHovered = true
                case .ended: openHovered = false
                }
            }
            .help("Open History in its own window and return the menu to Live pace")
            .accessibilityIdentifier("detachQuotaHistory")
        }
        .font(.system(size: 11))
    }
}

/// AppKit owns the menu button and its tracking area so hover chrome survives native menu rendering.
private struct HistoryQuotaMenu: NSViewRepresentable {
    let meter: PaceHistoryMeterId
    @ObservedObject var history: QuotaHistoryModel

    func makeNSView(context: Context) -> HistoryQuotaMenuButton {
        let button = HistoryQuotaMenuButton()
        button.setAccessibilityLabel("Browse by quota")
        return button
    }

    func updateNSView(_ button: HistoryQuotaMenuButton, context: Context) {
        let selected = history.windows(for: meter).first
        button.titleText = history.browsingAllSeries ? "All series" : (selected?.kindLabel ?? meter.rawValue)
        button.avatar = history.browsingAllSeries ? nil : Self.avatar(for: meter)
        button.choices = [CompactMenuChoice(title: "All series", avatar: nil, enabled: true, action: { history.browseAllSeries() })] + history.meterIDs.map { id in
            let sample = history.windows(for: id).first
            return CompactMenuChoice(title: sample?.kindLabel ?? id.rawValue, avatar: Self.avatar(for: id), enabled: true, action: { history.browseMeter(id) })
        }
        button.refreshAppearance()
    }

    static func avatar(for meter: PaceHistoryMeterId) -> BarIcon.Avatar {
        switch meter {
        case .cursor, .other: return .cursor
        case .grok: return .grok
        case .codex: return .codex
        }
    }
}

private struct CompactMenuChoice {
    let title: String
    let avatar: BarIcon.Avatar?
    let enabled: Bool
    let action: () -> Void
}

private struct CompareQuotaMenu: NSViewRepresentable {
    let curve: Binding<PlottedCurve>
    let window: HistoryWindow
    @ObservedObject var history: QuotaHistoryModel

    func makeNSView(context: Context) -> HistoryQuotaMenuButton {
        let button = HistoryQuotaMenuButton()
        button.setAccessibilityLabel("Quota")
        return button
    }

    func updateNSView(_ button: HistoryQuotaMenuButton, context: Context) {
        button.titleText = window.kindLabel ?? window.id.meter.rawValue
        button.avatar = HistoryQuotaMenu.avatar(for: window.id.meter)
        button.choices = history.meterIDs.compactMap { meter in
            guard let first = history.windows(for: meter).first else { return nil }
            let enabled = meter == window.id.meter || history.windows(for: meter).contains { !history.contains($0.id) }
            return CompactMenuChoice(title: first.kindLabel ?? meter.rawValue, avatar: HistoryQuotaMenu.avatar(for: meter), enabled: enabled) {
                if let choice = history.windows(for: meter).first(where: { !history.contains($0.id) }) {
                    curve.wrappedValue.window = choice.id
                }
            }
        }
        button.refreshAppearance()
    }
}

private struct CompareWindowMenu: NSViewRepresentable {
    let curve: Binding<PlottedCurve>
    let window: HistoryWindow
    @ObservedObject var history: QuotaHistoryModel

    func makeNSView(context: Context) -> HistoryQuotaMenuButton {
        let button = HistoryQuotaMenuButton()
        button.setAccessibilityLabel("Window")
        return button
    }

    func updateNSView(_ button: HistoryQuotaMenuButton, context: Context) {
        button.titleText = window.periodLabel + " · " + window.dateLabel
        button.avatar = nil
        button.choices = history.windows(for: window.id.meter).map { choice in
            CompactMenuChoice(title: choice.periodLabel + " · " + choice.dateLabel, avatar: nil, enabled: choice.id == window.id || !history.contains(choice.id)) {
                curve.wrappedValue.window = choice.id
            }
        }
        button.refreshAppearance()
    }
}

private final class HistoryQuotaMenuButton: NSButton {
    var titleText = ""
    var avatar: BarIcon.Avatar?
    var choices: [CompactMenuChoice] = []
    private var tracking: NSTrackingArea?
    private var hovered = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        wantsLayer = true
        layer?.cornerRadius = PanelChrome.buttonRadius
        layer?.cornerCurve = .continuous
        target = self
        action = #selector(showMenu)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { hovered = true; refreshAppearance() }
    override func mouseExited(with event: NSEvent) { hovered = false; refreshAppearance() }

    func refreshAppearance() {
        setAccessibilityValue(titleText)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let background = hovered ? NSColor(srgbRed: 0x0a / 255, green: 0x82 / 255, blue: 1, alpha: 1) : NSColor.labelColor.withAlphaComponent(0.08)
            layer?.backgroundColor = background.cgColor
        }
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshAppearance()
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink: NSColor = hovered ? .white : .labelColor
        if let avatar {
            let icon = BarIcon.tintedAvatar(avatar, ink: ink, pointSize: 12)
            icon.draw(in: NSRect(x: 7, y: (bounds.height - 12) / 2, width: 12, height: 12))
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [.foregroundColor: ink, .font: NSFont.systemFont(ofSize: 10), .paragraphStyle: paragraph]
        let text = NSAttributedString(string: titleText, attributes: attributes)
        let textX: CGFloat = avatar == nil ? 7 : 23
        text.draw(in: NSRect(x: textX, y: (bounds.height - text.size().height) / 2, width: bounds.width - textX - 17, height: text.size().height))

        if let chevron = NSImage(systemSymbolName: "chevron.up.chevron.down", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 8, weight: .semibold).applying(.init(paletteColors: [ink]))) {
            chevron.draw(in: NSRect(x: bounds.width - 14, y: (bounds.height - 10) / 2, width: 8, height: 10))
        }
    }

    @objc private func showMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (index, choice) in choices.enumerated() {
            let item = NSMenuItem(title: choice.title, action: #selector(selectChoice(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.isEnabled = choice.enabled
            if let avatar = choice.avatar {
                item.image = BarIcon.templateAvatar(avatar, pointSize: 12)
                // macOS 27 can hide menu images by default; these distinguish quota providers.
                #if compiler(>=6.4)
                if #available(macOS 27.0, *) { item.preferredImageVisibility = .visible }
                #else
                // Keep builds made with older SDKs working on macOS 27 too.
                if item.responds(to: NSSelectorFromString("setPreferredImageVisibility:")) {
                    item.setValue(1, forKey: "preferredImageVisibility") // NSMenuItemImageVisibility.visible
                }
                #endif
            }
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: bounds.height), in: self)
    }

    @objc private func selectChoice(_ sender: NSMenuItem) {
        guard choices.indices.contains(sender.tag) else { return }
        choices[sender.tag].action()
    }
}

/// Bordered chrome with controllable horizontal inset; compact height near small menu pickers.
private struct CompactPlotChromeButtonStyle: ButtonStyle {
    var horizontalPadding: CGFloat
    var height: CGFloat = 20
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        CompactPlotChromeLabel(label: configuration.label, pressed: configuration.isPressed, horizontalPadding: horizontalPadding, height: height, selected: selected)
    }

    private struct CompactPlotChromeLabel: View {
        let label: ButtonStyleConfiguration.Label
        let pressed: Bool
        let horizontalPadding: CGFloat
        let height: CGFloat
        let selected: Bool
        @State private var hovered = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let highlighted = enabled && (hovered || pressed)
            label
            .frame(maxHeight: .infinity)
            .padding(.horizontal, horizontalPadding)
            .frame(height: height)
            .foregroundStyle(highlighted ? Color.white : (selected ? Color.accentColor : Color.primary))
            .background {
                PanelChrome.fill(
                    highlighted ? Color(red: 0x0a / 255, green: 0x82 / 255, blue: 1) : Color.primary.opacity(0.08),
                    minimum: PanelChrome.buttonRadius
                )
            }
            .overlay {
                if selected {
                    PanelChrome.strokeBorder(Color.accentColor, lineWidth: 1.5, minimum: PanelChrome.buttonRadius)
                }
            }
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
        }
    }
}

private struct CurveSwatch: View {
    let color: Color
    let dash: [CGFloat]

    var body: some View {
        Canvas { context, size in
            let path = Path { path in
                path.move(to: CGPoint(x: 1, y: size.height / 2))
                path.addLine(to: CGPoint(x: size.width - 1, y: size.height / 2))
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: dash))
        }
    }
}
