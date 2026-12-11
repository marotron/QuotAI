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
    /// Live panel / detached chart pass the shared store so Events can list archives.
    var store: QuotaStore? = nil
    @ObservedObject var history: QuotaHistoryModel
    let detached: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var editing: UUID?
    @State private var selectedElapsed: Double?
    @State private var zoomDomain: ClosedRange<Double> = PaceHistoryChartZoom.fullDomain
    @State private var zoomBrush: ZoomBrushSelection?
    @State private var hoverElapsed: Double?
    @State private var zoomBadgeHovered = false
    /// Pointer inside the badge approach zone — expands the ghost badge to the Reset button.
    @State private var zoomBadgeZoneHovered = false
    @State private var idealPaceHovered = false
    @State private var readingsHovered = false
    @State private var modeHover: QuotaHistoryModel.Mode?
    @State private var eventsTabHover: QuotaHistoryModel.EventsTab?
    /// Same Live pace preference: Readings marks default hidden.
    @AppStorage("paceHistoryHiddenLayers") private var hiddenLayersRaw =
        PaceHistoryChartLayer.defaultHiddenLayersRaw
    @AppStorage(AppearancePreferences.reduceTransparencyKey) private var reduceTransparency = false

    /// Same Y ticks as live pace chart; 87.5 hosts the rotated "Used" title.
    private let axisTicksY: [Double] = [0, 25, 50, 75, 87.5, 100]
    private var axisTicksX: [Double] { PaceHistoryChartZoom.xAxisTickValues(domain: zoomDomain) }
    private static let historyMaxZoom: Double = 20
    private static let axisTertiary = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
    /// Same grey as live pace Ideal diagonal / legend swatch.
    private static let idealPaceColor = Color(red: 0x86 / 255, green: 0x86 / 255, blue: 0x8b / 255)
    /// Match live pace `PaceHistoryChart.codexBandColor` (#14b8a6).
    private static let fiveHourColor = Color(red: 0x14 / 255, green: 0xb8 / 255, blue: 0xa6 / 255)
    private static let discColor = Color(red: 0x7c / 255, green: 0x3a / 255, blue: 0xed / 255)
    private static let resetColor = Color(red: 0xf5 / 255, green: 0x9e / 255, blue: 0x0b / 255)
    /// Soft / selected band opacities match live `codexShortWindowMarks` / `selectedBand`.
    private static let fiveHourSoftOpacity = 0.12
    private static let fiveHourSelectedOpacity = 0.34
    private static let discSoftOpacity = 0.12
    private static let discSelectedOpacity = 0.34
    private static let resetSoftOpacity = 0.12
    private static let resetSelectedOpacity = 0.34
    /// Neutral wash for the superseded scheduled remainder after a new window starts.
    private static let remainderOpacity = 0.08
    /// Live disc min band width (~1.5pt) floored as elapsed-% for History (no plotW).
    private static let discMinElapsedSpan = 1.5
    private struct ZoomBrushSelection: Equatable {
        var a: Double
        var b: Double
        var lo: Double { min(a, b) }
        var hi: Double { max(a, b) }
        var span: Double { hi - lo }
        var isValid: Bool { PaceHistoryChartZoom.isValidSelection(span: span, maxZoom: Self.maxZoom) }

        private static let maxZoom = HistoryChartWell.historyMaxZoom
    }
    @State private var fiveHourExpandedOverrides: [String: Bool] = [:]
    @State private var discWindowExpandedOverrides: [String: Bool] = [:]
    @State private var discClusterExpandedOverrides: [String: Bool] = [:]
    private var chartBoxBorder: Color {
        colorScheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color(red: 0xd2 / 255, green: 0xd2 / 255, blue: 0xd7 / 255)
    }

    private var showReadingMarks: Bool {
        !hiddenLayersRaw.split(separator: ",")
            .compactMap { PaceHistoryChartLayer(rawValue: String($0)) }
            .contains(.readings)
    }

    /// Match hover snap widths used elsewhere in this chart.
    private var historyPlotWidth: Double { detached ? 620 : 420 }

    private func toggleReadingMarks() {
        var hidden = Set(
            hiddenLayersRaw.split(separator: ",")
                .compactMap { PaceHistoryChartLayer(rawValue: String($0)) }
        )
        if hidden.contains(.readings) {
            hidden.remove(.readings)
        } else {
            hidden.insert(.readings)
        }
        hiddenLayersRaw = hidden.map(\.rawValue).sorted().joined(separator: ",")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            chart
            HStack(spacing: 6) {
                historyModeSwitcher
                Spacer(minLength: 0)
                Button {
                    toggleReadingMarks()
                } label: {
                    Label {
                        Text("Readings")
                    } icon: {
                        // Match Live pace Readings legend swatch.
                        ZStack {
                            Circle()
                                .fill(Color.primary.opacity(0.18))
                                .frame(width: 10, height: 10)
                            Circle()
                                .strokeBorder(.foreground, lineWidth: 0.85)
                                .frame(width: 9.2, height: 9.2)
                            Circle()
                                .fill(.foreground)
                                .frame(width: 3.6, height: 3.6)
                        }
                        .frame(width: 12, height: 10)
                    }
                    .opacity(showReadingMarks ? 1 : 0.4)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                }
                .buttonStyle(PanelActionButtonStyle(
                    isHovered: readingsHovered,
                    idleBackground: showReadingMarks ? Color.primary.opacity(0.06) : .clear
                ))
                .onContinuousHover { phase in
                    switch phase {
                    case .active: readingsHovered = true
                    case .ended: readingsHovered = false
                    }
                }
                .help(showReadingMarks ? "Hide Readings" : "Show Readings")
                .accessibilityLabel("Readings")
                .accessibilityValue(showReadingMarks ? "Shown" : "Hidden")
                .accessibilityAddTraits(showReadingMarks ? .isSelected : [])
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
            switch history.mode {
            case .history: browser
            case .compare: plottedRows
            case .events: eventsBrowser
            }
        }
        .onChange(of: history.mode) { _, mode in
            selectedElapsed = nil
            editing = nil
            if mode != .events { history.clearEventsSelection() }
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
            if history.mode == .history {
                ForEach(historySupersededRemainderSpans, id: \.id) { span in
                    RectangleMark(
                        xStart: .value("New window start", span.lo),
                        xEnd: .value("Old scheduled end", span.hi),
                        yStart: .value("Bottom", 0.0),
                        yEnd: .value("Top", 100.0)
                    )
                    .foregroundStyle(Color.primary.opacity(Self.remainderOpacity))
                }
                ForEach(historyResetBoundarySpans, id: \.id) { span in
                    RectangleMark(
                        xStart: .value("Reset boundary start", span.lo),
                        xEnd: .value("Reset boundary end", span.hi),
                        yStart: .value("Bottom", 0.0),
                        yEnd: .value("Top", 100.0)
                    )
                    .foregroundStyle(Self.resetColor.opacity(Self.resetSoftOpacity))
                }
            }
            if history.mode == .events {
                switch history.eventsTab {
                case .fiveHour:
                    ForEach(eventsSoftFiveHourSpans, id: \.id) { span in
                        RectangleMark(
                            xStart: .value("Window start", span.lo),
                            xEnd: .value("Window end", span.hi),
                            yStart: .value("Bottom", 0.0),
                            yEnd: .value("Top", 100.0)
                        )
                        .foregroundStyle(Self.fiveHourColor.opacity(Self.fiveHourSoftOpacity))
                    }
                case .discrepancies:
                    ForEach(eventsSoftDiscrepancySpans, id: \.id) { span in
                        RectangleMark(
                            xStart: .value("Cluster start", span.lo),
                            xEnd: .value("Cluster end", span.hi),
                            yStart: .value("Bottom", 0.0),
                            yEnd: .value("Top", 100.0)
                        )
                        .foregroundStyle(Self.discColor.opacity(Self.discSoftOpacity))
                    }
                case .resets:
                    ForEach(historySupersededRemainderSpans, id: \.id) { span in
                        RectangleMark(
                            xStart: .value("New window start", span.lo),
                            xEnd: .value("Old scheduled end", span.hi),
                            yStart: .value("Bottom", 0.0),
                            yEnd: .value("Top", 100.0)
                        )
                        .foregroundStyle(Color.primary.opacity(Self.remainderOpacity))
                    }
                    ForEach(eventsSoftResetSpans, id: \.id) { span in
                        RectangleMark(
                            xStart: .value("Reset start", span.lo),
                            xEnd: .value("Reset end", span.hi),
                            yStart: .value("Bottom", 0.0),
                            yEnd: .value("Top", 100.0)
                        )
                        .foregroundStyle(Self.resetColor.opacity(Self.resetSoftOpacity))
                    }
                }
                if let highlight = history.eventsHighlight {
                    let fillOpacity: Double = {
                        switch highlight.kind {
                        case .fiveHour: return Self.fiveHourSelectedOpacity
                        case .discrepancy: return Self.discSelectedOpacity
                        case .reset: return Self.resetSelectedOpacity
                        }
                    }()
                    RectangleMark(
                        xStart: .value("Event start", highlight.lo),
                        xEnd: .value("Event end", highlight.hi),
                        yStart: .value("Bottom", 0.0),
                        yEnd: .value("Top", 100.0)
                    )
                    .foregroundStyle(eventsHighlightColor(highlight.kind).opacity(fillOpacity))
                    if let rule = highlight.ruleElapsed {
                        RuleMark(x: .value("Event", rule))
                            .foregroundStyle(eventsHighlightColor(highlight.kind).opacity(0.85))
                            .lineStyle(StrokeStyle(lineWidth: 1))
                    }
                }
            }
            ForEach(history.displayedCurves) { curve in
                if let window = history.window(curve.window), let trace = window.trace {
                    let readings = trace.plottedReadings
                    let color = curve.color.resolved(for: window)
                    let pattern = curve.pattern == .automatic ? window.defaultPattern : curve.pattern
                    ForEach(Array(readings.enumerated()), id: \.offset) { _, reading in
                        if readings.count == 1 {
                            if showReadingMarks {
                                historyReadingPointMarks(
                                    elapsedPct: reading.elapsedPct,
                                    usedPct: reading.usedPct,
                                    ink: color
                                )
                            } else {
                                PointMark(x: .value("Elapsed", reading.elapsedPct),
                                          y: .value("Used", reading.usedPct))
                                    .foregroundStyle(color)
                                    .symbolSize(16)
                            }
                        } else {
                            LineMark(x: .value("Elapsed", reading.elapsedPct),
                                     y: .value("Used", reading.usedPct),
                                     series: .value("Curve", curve.id.uuidString))
                                .foregroundStyle(color)
                                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: pattern.dash))
                                .interpolationMethod(.linear)
                        }
                    }
                    // Spaced target discs on the drawn (downsampled) stroke — same Live mark style.
                    if showReadingMarks, readings.count > 1 {
                        ForEach(
                            Array(historyReadingMarkPoints(readings).enumerated()),
                            id: \.offset
                        ) { _, mark in
                            historyReadingPointMarks(
                                elapsedPct: mark.elapsedPct,
                                usedPct: mark.usedPct,
                                ink: color
                            )
                        }
                    }
                }
            }
            if let selectedElapsed {
                RuleMark(x: .value("Elapsed", selectedElapsed)).foregroundStyle(.secondary)
            }
            if let hoverElapsed {
                RuleMark(x: .value("Hover", hoverElapsed))
                    .foregroundStyle(Color.primary.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))

                ForEach(hoverReadings(at: hoverElapsed)) { row in
                    PointMark(
                        x: .value("Elapsed", row.elapsed),
                        y: .value("Used", row.used)
                    )
                    .symbolSize(50)
                    .foregroundStyle(curveColor(for: row.curve).opacity(0.25))
                }
            }
        }
        .chartXScale(domain: zoomDomain)
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: axisTicksX) { value in
                if let n = value.as(Double.self), !isPlotPerimeterTick(n),
                   abs(n - 87.5) > 0.01, abs(n - 83.5) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
                if let n = value.as(Double.self) {
                    AxisValueLabel(anchor: abs(n - 100) < 0.5 ? .trailing : .center) { historyXTickLabel(n) }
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
        .chartOverlay { proxy in
            GeometryReader { geo in
                let plotRect: CGRect = {
                    if let anchor = proxy.plotFrame {
                        return geo[anchor]
                    }
                    return CGRect(origin: .zero, size: geo.size)
                }()
                ZStack(alignment: .topLeading) {
                    historyZoomOverlay(proxy: proxy, plotRect: plotRect)

                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            guard zoomBrush == nil else {
                                hoverElapsed = nil
                                zoomBadgeZoneHovered = false
                                return
                            }
                            switch phase {
                            case .active(let location):
                                guard plotRect.contains(location) else {
                                    hoverElapsed = nil
                                    zoomBadgeZoneHovered = false
                                    return
                                }
                                let inBadgeZone = zoomBadgeZoneContains(location, plotRect: plotRect)
                                if inBadgeZone != zoomBadgeZoneHovered {
                                    zoomBadgeZoneHovered = inBadgeZone
                                }
                                guard !inBadgeZone else {
                                    hoverElapsed = nil
                                    return
                                }
                                let localX = location.x - plotRect.origin.x
                                if let elapsed: Double = proxy.value(atX: localX) {
                                    hoverElapsed = clampToHistoryDomain(elapsed)
                                }
                            case .ended:
                                hoverElapsed = nil
                                zoomBadgeZoneHovered = false
                            }
                        }
                        .simultaneousGesture(historyZoomDrag(proxy: proxy, plotRect: plotRect))
                        .onTapGesture(count: 2) {
                            resetHistoryZoom()
                        }
                        .focusable()
                        .focusEffectDisabled()
                        .onExitCommand {
                            resetHistoryZoom()
                        }

                    Text("Elapsed")
                        .font(.system(size: 9))
                        .foregroundStyle(Self.axisTertiary)
                        .frame(width: plotRect.width, alignment: .trailing)
                        .offset(x: plotRect.minX, y: plotRect.maxY + 5)
                        .allowsHitTesting(false)

                    historyZoomBadge
                        .padding(.leading, plotRect.minX + 8)
                        .padding(.top, plotRect.minY + 8)

                    if let hoverElapsed, zoomBrush == nil,
                       !hoverReadings(at: hoverElapsed).isEmpty || hoverWindowDate(at: hoverElapsed) != nil {
                        placedHistoryTipView(
                            in: geo.size,
                            plotRect: plotRect,
                            elapsed: hoverElapsed
                        )
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .allowsHitTesting(true)
            }
        }
        .chartXSelection(value: $selectedElapsed)
        .chartLegend(.hidden)
        .frame(height: detached ? 255 : 180)
        .accessibilityLabel("Quota used versus percentage of each window elapsed")
    }

    // MARK: - History zoom

    @ViewBuilder
    private func historyZoomOverlay(proxy: ChartProxy, plotRect: CGRect) -> some View {
        if let zoomBrush,
           let xLo = proxy.position(forX: zoomBrush.lo),
           let xHi = proxy.position(forX: zoomBrush.hi) {
            let left = plotRect.minX + min(xLo, xHi)
            let right = plotRect.minX + max(xLo, xHi)
            let ok = zoomBrush.isValid
            let fill = ok
                ? Color(red: 0x34 / 255, green: 0xc7 / 255, blue: 0x59 / 255).opacity(0.22)
                : Color(red: 0xff / 255, green: 0x3b / 255, blue: 0x30 / 255).opacity(0.18)
            let stroke = ok
                ? Color(red: 0x34 / 255, green: 0xc7 / 255, blue: 0x59 / 255).opacity(0.75)
                : Color(red: 0xff / 255, green: 0x3b / 255, blue: 0x30 / 255).opacity(0.70)

            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: max(0, left - plotRect.minX), height: plotRect.height)
                .offset(x: plotRect.minX, y: plotRect.minY)
                .allowsHitTesting(false)
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: max(0, plotRect.maxX - right), height: plotRect.height)
                .offset(x: right, y: plotRect.minY)
                .allowsHitTesting(false)
            Rectangle()
                .fill(fill)
                .overlay(Rectangle().strokeBorder(stroke, lineWidth: 1))
                .frame(width: max(1, right - left), height: plotRect.height)
                .offset(x: left, y: plotRect.minY)
                .allowsHitTesting(false)
        }
    }

    private func historyZoomDrag(proxy: ChartProxy, plotRect: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard plotRect.contains(value.startLocation) else { return }
                let startLocal = value.startLocation.x - plotRect.origin.x
                let currentLocal = value.location.x - plotRect.origin.x
                guard let a: Double = proxy.value(atX: startLocal),
                      let b: Double = proxy.value(atX: currentLocal) else { return }
                let next = ZoomBrushSelection(a: clampToHistoryDomain(a), b: clampToHistoryDomain(b))
                if let zoomBrush,
                   abs(zoomBrush.a - next.a) < 0.05,
                   abs(zoomBrush.b - next.b) < 0.05 {
                    return
                }
                zoomBrush = next
            }
            .onEnded { _ in
                defer { zoomBrush = nil }
                guard let zoomBrush, zoomBrush.isValid else { return }
                zoomDomain = PaceHistoryChartZoom.clamp(
                    zoomBrush.lo...zoomBrush.hi,
                    maxZoom: Self.historyMaxZoom
                )
            }
    }

    @ViewBuilder
    private var historyZoomBadge: some View {
        let preview = zoomBrush
        let zoomed = PaceHistoryChartZoom.isZoomed(zoomDomain)
        if let preview {
            historyZoomBadgeLabel(
                text: String(format: "×%.1f", min(PaceHistoryChartZoom.zoomFactor(preview.lo...preview.hi), 99.9)),
                showsReset: false,
                previewOK: preview.isValid,
                resetHovered: false
            )
        } else if zoomed {
            if zoomBadgeHovered || zoomBadgeZoneHovered {
                Button(action: resetHistoryZoom) {
                    historyZoomBadgeLabel(
                        text: String(format: "×%.1f", PaceHistoryChartZoom.zoomFactor(zoomDomain)),
                        showsReset: true,
                        previewOK: nil,
                        resetHovered: zoomBadgeHovered
                    )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    zoomBadgeHovered = hovering
                }
                .onDisappear { zoomBadgeHovered = false }
                .help("Reset zoom to full elapsed range")
                .accessibilityLabel("Reset zoom")
            } else {
                // Ghost monitor: ×N.N only, pointer passes through to the plot beneath.
                historyZoomBadgeLabel(
                    text: String(format: "×%.1f", PaceHistoryChartZoom.zoomFactor(zoomDomain)),
                    showsReset: false,
                    previewOK: nil,
                    resetHovered: false,
                    ghost: true
                )
                .allowsHitTesting(false)
            }
        }
    }

    private func historyZoomBadgeLabel(
        text: String,
        showsReset: Bool,
        previewOK: Bool?,
        resetHovered: Bool,
        ghost: Bool = false
    ) -> some View {
        let ink: Color = {
            guard let previewOK else { return Color.secondary }
            if previewOK {
                return colorScheme == .dark
                    ? Color(red: 0x30 / 255, green: 0xd1 / 255, blue: 0x58 / 255)
                    : Color(red: 0x24 / 255, green: 0x8a / 255, blue: 0x3d / 255)
            }
            return colorScheme == .dark
                ? Color(red: 0xff / 255, green: 0x69 / 255, blue: 0x61 / 255)
                : Color(red: 0xd7 / 255, green: 0x00 / 255, blue: 0x15 / 255)
        }()
        let resetInk: Color = resetHovered ? Color.accentColor : ink.opacity(0.55)

        return HStack(spacing: 6) {
            Text(text)
                .monospacedDigit()
                .foregroundStyle(ink)
            if showsReset {
                Text("Reset")
                    .foregroundStyle(resetInk)
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background(
            Capsule()
                .fill(Color(nsColor: .windowBackgroundColor).opacity(reduceTransparency ? 1 : (ghost ? 0.50 : 0.92)))
                .shadow(color: .black.opacity(ghost ? 0 : 0.10), radius: ghost ? 0 : 5, y: ghost ? 0 : 2)
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5)
        )
        .contentShape(Capsule())
    }

    private func resetHistoryZoom() {
        zoomBrush = nil
        zoomBadgeHovered = false
        zoomBadgeZoneHovered = false
        zoomDomain = PaceHistoryChartZoom.fullDomain
    }

    /// Approach zone around the top-leading badge (expanded frame + ~6pt margin).
    private func zoomBadgeZoneContains(_ location: CGPoint, plotRect: CGRect) -> Bool {
        CGRect(x: plotRect.minX + 2, y: plotRect.minY + 2, width: 102, height: 34).contains(location)
    }

    private func clampToHistoryDomain(_ elapsed: Double) -> Double {
        min(max(elapsed, zoomDomain.lowerBound), zoomDomain.upperBound)
    }

    private struct HoverCurveReading: Identifiable {
        let curve: PlottedCurve
        let window: HistoryWindow
        let reading: PaceHistoryReadingPresentation.Reading
        let pointerElapsed: Double

        var id: UUID { curve.id }

        var elapsed: Double {
            if case .saved(let sample) = reading { return sample.elapsedPct }
            return pointerElapsed
        }

        var used: Double {
            switch reading {
            case .saved(let sample): return sample.usedPct
            case .estimated(let used): return used
            }
        }

        var approximate: Bool {
            if case .estimated = reading { return true }
            return false
        }
    }

    private func hoverReadings(at elapsed: Double) -> [HoverCurveReading] {
        let span = max(zoomDomain.upperBound - zoomDomain.lowerBound, 1e-9)
        let snap = span * 1.5 / (detached ? 620 : 420)
        return history.displayedCurves.compactMap { curve in
            guard let window = history.window(curve.window),
                  let trace = window.trace,
                  let reading = PaceHistoryReadingPresentation.reading(
                    trace.readings, at: elapsed, snap: snap
                  ) else { return nil }
            return HoverCurveReading(
                curve: curve,
                window: window,
                reading: reading,
                pointerElapsed: elapsed
            )
        }
    }

    private func curveColor(for curve: PlottedCurve) -> Color {
        guard let window = history.window(curve.window) else { return .secondary }
        return curve.color.resolved(for: window)
    }

    /// Target discs for History curves — matches Live `readingPointMarks`.
    @ChartContentBuilder
    private func historyReadingPointMarks(
        elapsedPct: Double,
        usedPct: Double,
        ink: Color
    ) -> some ChartContent {
        PointMark(x: .value("Elapsed", elapsedPct), y: .value("Used", usedPct))
            .symbol {
                ZStack {
                    Circle()
                        .fill(Color(nsColor: .windowBackgroundColor))
                        .frame(width: 5.6, height: 5.6)
                    Circle()
                        .fill(ink.opacity(0.55))
                        .frame(width: 5.3, height: 5.3)
                    Circle()
                        .strokeBorder(ink, lineWidth: 0.25)
                        .frame(width: 5.0, height: 5.0)
                    Circle()
                        .fill(ink)
                        .frame(width: 2.0, height: 2.0)
                }
            }
    }

    /// Spaced mark candidates from the plotted stroke (~5 pt), keeping peaks/valleys.
    private func historyReadingMarkPoints(
        _ readings: [PaceHistorySample]
    ) -> [PaceHistorySample] {
        let spacing = PaceHistoryChartModel.readingMarkSpacing(
            domain: zoomDomain,
            plotWidth: historyPlotWidth
        )
        let markableXs = PaceHistoryChartModel.markableElapsedPercents(
            points: readings.map { (elapsed: $0.elapsedPct, used: $0.usedPct) },
            domain: zoomDomain,
            spacing: spacing,
            includeExtrema: true
        )
        return readings.filter { markableXs.contains($0.elapsedPct) }
    }

    private func tipView(elapsed: Double) -> some View {
        let values = hoverReadings(at: elapsed)
        let readings = tipWhenReadings(atElapsed: elapsed, meterIDs: values.map(\.window.id.meter))
        let discCluster = hoverDiscCluster(at: elapsed)
        let windowDate = hoverWindowDate(at: elapsed)

        return VStack(alignment: .leading, spacing: 0) {
            Text("Elapsed \(Int(elapsed.rounded()))%")
                .foregroundStyle(.secondary.opacity(0.85))
                .padding(.bottom, 4)

            if let windowDate {
                Text(formatHoverWindowDate(windowDate))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 4)
            } else if !readings.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(readings.enumerated()), id: \.offset) { _, reading in
                        Text(formatWhenReading(reading))
                    }
                }
                .foregroundStyle(.secondary)
                .padding(.bottom, 4)
            }

            ForEach(values) { row in
                let usage = String(format: row.approximate ? "%.1f%%" : "%.2f%%", row.used)
                HStack(spacing: 6) {
                    Image(nsImage: BarIcon.tintedAvatar(
                        avatar(for: row.window.id.meter),
                        ink: nsColor(for: row.window.id.meter),
                        pointSize: 12
                    ))
                    .frame(width: 12, height: 12)
                    Text(shortName(for: row.window))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.approximate ? "\(usage)* used" : "\(usage) used")
                        .monospacedDigit()
                        .fixedSize()
                }
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            }

            if let discCluster {
                tipDiscSection(discCluster, atElapsed: elapsed)
            }

            if values.contains(where: \.approximate) {
                Text("* Estimated")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
        }
        .font(.system(size: 10))
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(minWidth: 148, alignment: .leading)
        .fixedSize(horizontal: true, vertical: true)
        .modifier(QuotAITipSurface(usesGlass: true))
        .allowsHitTesting(false)
    }

    /// Cluster under the cursor while Events → Discrepancies is open.
    private func hoverDiscCluster(at elapsed: Double) -> CursorDiscrepancyCluster? {
        let clusters = eventsDiscrepancyClustersForBrowsed
        guard !clusters.isEmpty else { return nil }
        let pad = 0.4
        return clusters.first { cluster in
            let lo = cluster.elapsedLo
            let hi = max(cluster.elapsedHi, lo + Self.discMinElapsedSpan)
            return elapsed >= lo - pad && elapsed <= min(hi, 100) + pad
        }
    }

    @ViewBuilder
    private func tipDiscSection(_ cluster: CursorDiscrepancyCluster, atElapsed elapsed: Double) -> some View {
        let events = tipDiscEvents(in: cluster, atElapsed: elapsed)
        if !events.isEmpty {
            Rectangle()
                .fill(Color.secondary.opacity(0.35))
                .frame(height: 1)
                .padding(.top, 6)
                .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(events.enumerated()), id: \.offset) { _, event in
                    Text(shortDiscEventLine(event))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    /// Closest event in the cluster to the hover clock, plus its in-cluster neighbors (1–3 rows).
    private func tipDiscEvents(
        in cluster: CursorDiscrepancyCluster,
        atElapsed elapsed: Double
    ) -> [CursorDiscrepancyEvent] {
        let ordered = cluster.events.sorted { $0.timestamp < $1.timestamp }
        guard !ordered.isEmpty else { return [] }

        let pivotIndex: Int = {
            guard let at = tipDateForDiscMatch(atElapsed: elapsed) else { return 0 }
            var best = 0
            var bestDelta = abs(ordered[0].timestamp.timeIntervalSince(at))
            for i in ordered.indices.dropFirst() {
                let delta = abs(ordered[i].timestamp.timeIntervalSince(at))
                if delta < bestDelta {
                    best = i
                    bestDelta = delta
                }
            }
            return best
        }()

        var picked: [CursorDiscrepancyEvent] = []
        if pivotIndex > 0 {
            picked.append(ordered[pivotIndex - 1])
        }
        picked.append(ordered[pivotIndex])
        if pivotIndex + 1 < ordered.count {
            picked.append(ordered[pivotIndex + 1])
        }
        return picked
    }

    private func tipDateForDiscMatch(atElapsed elapsed: Double) -> Date? {
        tipWhenReadings(atElapsed: elapsed, meterIDs: [.cursor, .other])
            .first(where: { $0.family == nil || $0.family == .cursor })?
            .at
            ?? tipWhenReadings(atElapsed: elapsed, meterIDs: [.cursor, .other]).first?.at
    }

    /// Strip-style row for the tip: `unbilled · other claude-4.5-sonnet 09:18`.
    private func shortDiscEventLine(_ event: CursorDiscrepancyEvent) -> String {
        let kind: String = {
            switch event.kind {
            case .unbilledActivity: return "unbilled"
            case .unattributedQuotaChange: return "unattributed"
            }
        }()
        let meter: String = {
            switch event.meter {
            case .cursorModels: return "cursor"
            case .otherModels: return "other"
            }
        }()
        let models = event.displayModelLabel
        let time = event.timestamp.formatted(.dateTime.hour().minute())
        if models == "—" {
            return "\(kind) · \(meter) \(time)"
        }
        return "\(kind) · \(meter) \(models) \(time)"
    }

    private func tipWhenReadings(
        atElapsed elapsed: Double,
        meterIDs: [PaceHistoryMeterId]
    ) -> [PaceHistoryTipPresentation.WhenReading] {
        var anchors: [PaceHistoryTipPresentation.BillingFamily: PaceHistoryTipPresentation.PeriodAnchor] = [:]
        for curve in history.displayedCurves {
            guard let window = history.window(curve.window),
                  let trace = window.trace else { continue }
            let id = window.id.meter
            let family = PaceHistoryTipPresentation.billingFamily(for: id)
            guard anchors[family] == nil,
                  let anchor = PaceHistoryTipPresentation.periodAnchor(from: trace.readings) else {
                continue
            }
            anchors[family] = anchor
        }
        return PaceHistoryTipPresentation.whenReadings(
            elapsedPct: elapsed,
            visibleMeterIds: Array(Set(meterIDs)),
            anchorsByFamily: anchors
        )
    }

    private func formatWhenReading(_ reading: PaceHistoryTipPresentation.WhenReading) -> String {
        let day = reading.at.formatted(.dateTime.month(.abbreviated).day())
        let time = reading.at.formatted(.dateTime.hour().minute())
        let date = "\(day) \(time)"
        let ago = PaceHistoryTipPresentation.relativeAgo(from: reading.at, to: Date())
        let body = "\(date) · \(ago)"
        if let family = reading.family {
            if case .codex = family { return "Codex \(body)" }
            return "\(family.tipPrefix) \(body)"
        }
        return body
    }

    /// Calendar date at the hovered elapsed % of the single displayed curve's window
    /// (History / Events / detached chart), from its reported start/end. Nil in
    /// Compare mode, where each family keeps its own when-reading row.
    private func hoverWindowDate(at elapsed: Double) -> Date? {
        guard history.displayedCurves.count == 1,
              let curve = history.displayedCurves.first,
              let window = history.window(curve.window) else { return nil }
        let end = window.end ?? window.trace?.last.timestamp
        guard let end, end > window.id.start else { return nil }
        let fraction = min(max(elapsed / 100, 0), 1)
        return window.id.start.addingTimeInterval(fraction * end.timeIntervalSince(window.id.start))
    }

    private func formatHoverWindowDate(_ date: Date) -> String {
        let day = date.formatted(.dateTime.day().month(.abbreviated))
        let time = date.formatted(.dateTime.hour().minute())
        let ago = PaceHistoryTipPresentation.relativeAgo(from: date, to: Date())
        return "\(day), \(time) · \(ago)"
    }

    private func shortName(for window: HistoryWindow) -> String {
        switch window.id.meter {
        case .cursor: return "Cursor"
        case .other: return "Other"
        case .grok: return "Grok"
        case .codex: return window.meterName
        }
    }

    private func avatar(for id: PaceHistoryMeterId) -> BarIcon.Avatar {
        switch id {
        case .cursor, .other: return .cursor
        case .grok: return .grok
        case .codex: return .codex
        }
    }

    private func nsColor(for id: PaceHistoryMeterId) -> NSColor {
        switch id {
        case .cursor:
            return NSColor(calibratedRed: 0x8b / 255, green: 0x5c / 255, blue: 0xf6 / 255, alpha: 1)
        case .other:
            return NSColor(calibratedRed: 0xd9 / 255, green: 0x46 / 255, blue: 0xef / 255, alpha: 1)
        case .grok:
            return NSColor(calibratedRed: 0xc0 / 255, green: 0x84 / 255, blue: 0xfc / 255, alpha: 1)
        case .codex(let meterID):
            return meterID.hasSuffix(".primary")
                ? NSColor(calibratedRed: 0x14 / 255, green: 0xb8 / 255, blue: 0xa6 / 255, alpha: 1)
                : NSColor(calibratedRed: 0x38 / 255, green: 0xbd / 255, blue: 0xf8 / 255, alpha: 1)
        }
    }

    private func placedHistoryTipView(in size: CGSize, plotRect: CGRect, elapsed: Double) -> some View {
        let gap: CGFloat = 38
        let span = max(zoomDomain.upperBound - zoomDomain.lowerBound, 1e-9)
        let frac = (elapsed - zoomDomain.lowerBound) / span
        let guide = plotRect.minX + CGFloat(frac) * plotRect.width
        let mid = (zoomDomain.lowerBound + zoomDomain.upperBound) / 2
        let tipOnLeft = elapsed >= mid
        return tipView(elapsed: elapsed)
            .padding(.leading, tipOnLeft ? 0 : guide + gap)
            .padding(.trailing, tipOnLeft ? size.width - guide + gap : 0)
            .padding(.top, 8)
            .frame(
                width: size.width,
                height: size.height,
                alignment: tipOnLeft ? .topTrailing : .topLeading
            )
    }

    private func isPlotPerimeterTick(_ n: Double) -> Bool {
        abs(n) < 0.5 || abs(n - 100) < 0.5
    }

    @ViewBuilder
    private func historyXTickLabel(_ n: Double) -> some View {
        if abs(n - 83.5) < 0.5 || abs(n - 100) < 0.5 {
            EmptyView()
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

    private func eventsHighlightColor(_ kind: QuotaHistoryModel.EventsHighlight.Kind) -> Color {
        switch kind {
        case .fiveHour: return Self.fiveHourColor
        case .discrepancy: return Self.discColor
        case .reset: return Self.resetColor
        }
    }

    private var eventsFiveHourRows: [CodexAdvancedWindow] {
        guard let store else { return [] }
        let accountID = store.codex.activeAccountID
        let shortWindows = CodexWeeklyShortWindow.history(
            records: store.codexHistoryObservations,
            live: CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows)?.short,
            liveAccountID: accountID
        )
        let ratios = store.codex.enabled && !store.codex.requiresSignIn && store.codex.trackFiveHourWeeklyRatio
            ? store.fiveHourWeeklyRatioRecords.filter { $0.accountID == nil || $0.accountID == accountID }
            : []
        return CodexAdvancedWindow.rows(windows: shortWindows, ratios: ratios).reversed()
    }

    /// Soft teal bands for 5h rows listed under the browsed weekly header (not every geometric intersect).
    private var eventsSoftFiveHourSpans: [(id: String, lo: Double, hi: Double)] {
        guard history.eventsTab == .fiveHour,
              let week = history.browsedCodexWeekly,
              let rows = eventsFiveHourGroups.first(where: { $0.week?.id == week.id })?.rows
        else { return [] }
        let end = week.end ?? week.id.start.addingTimeInterval(7 * 24 * 3600)
        return rows.compactMap { row in
            guard let interval = row.interval,
                  let span = CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
                    start: interval.start, end: interval.end,
                    periodStart: week.id.start, periodEnd: end
                  ), span.lo < span.hi
            else { return nil }
            let id: String = {
                switch row.id {
                case .observed(let date): return "obs-\(date.timeIntervalSince1970)"
                case .ratio(let uuid): return "ratio-\(uuid.uuidString)"
                }
            }()
            return (id, span.lo, span.hi)
        }
    }

    /// Clusters for soft bands + hover tip on the browsed Cursor/Other period (Discrepancies tab).
    private var eventsDiscrepancyClustersForBrowsed: [CursorDiscrepancyCluster] {
        guard history.mode == .events,
              history.eventsTab == .discrepancies,
              let window = history.browsedCursorFamily,
              let end = window.end ?? window.trace?.last.timestamp,
              end > window.id.start
        else { return [] }
        let meter: CursorMeterClassification = window.id.meter == .cursor ? .cursorModels : .otherModels
        let events = eventsDiscrepancies.filter { $0.meter == meter }
        return CursorDiscrepancyClusterer.cluster(
            events: events,
            periodStart: window.id.start,
            periodEnd: end
        )
    }

    /// Soft purple bands for discrepancy clusters on the browsed Cursor/Other period.
    private var eventsSoftDiscrepancySpans: [(id: String, lo: Double, hi: Double)] {
        eventsDiscrepancyClustersForBrowsed.map { cluster in
            (
                cluster.id,
                cluster.elapsedLo,
                max(cluster.elapsedHi, cluster.elapsedLo + Self.discMinElapsedSpan)
            )
        }
    }

    /// Soft amber bands for mid-window resets whose period matches the browsed curve.
    private var eventsSoftResetSpans: [(id: String, lo: Double, hi: Double)] {
        guard history.eventsTab == .resets,
              let window = history.browsedWindow.flatMap({ history.window($0) })
        else { return [] }
        return eventsResets.compactMap { event in
            guard event.meterId == window.id.meter,
                  history.windowMatching(periodStart: event.periodStart, meter: event.meterId)?.id == window.id
            else { return nil }
            guard let span = history.resetBoundaryDisplaySpan(event, in: window) else { return nil }
            return (event.id, span.lo, span.hi)
        }
    }

    /// Short amber boundary bands for early-window resets on the browsed curve (History mode).
    private var historyResetBoundarySpans: [(id: String, lo: Double, hi: Double)] {
        guard let window = history.browsedWindow.flatMap({ history.window($0) }) else { return [] }
        return eventsResets.compactMap { event in
            guard case .earlyWindow = event, event.meterId == window.id.meter,
                  history.windowMatching(periodStart: event.periodStart, meter: event.meterId)?.id == window.id,
                  let span = history.resetBoundaryDisplaySpan(event, in: window) else { return nil }
            return (event.id, span.lo, span.hi)
        }
    }

    /// Grey superseded remainders (new start → old scheduled end) on the browsed curve.
    private var historySupersededRemainderSpans: [(id: String, lo: Double, hi: Double)] {
        guard let window = history.browsedWindow.flatMap({ history.window($0) }) else { return [] }
        return eventsResets.compactMap { event in
            guard event.meterId == window.id.meter,
                  history.windowMatching(periodStart: event.periodStart, meter: event.meterId)?.id == window.id,
                  let span = event.remainderSpan else { return nil }
            return (event.id, span.lo, span.hi)
        }
    }

    private var browsedHostsResets: Bool {
        guard let window = history.browsedWindow.flatMap({ history.window($0) }) else { return false }
        return eventsResets.contains { event in
            event.meterId == window.id.meter
                && history.windowMatching(periodStart: event.periodStart, meter: event.meterId)?.id == window.id
        }
    }

    private struct EventsFiveHourGroup: Identifiable {
        let id: String
        let week: HistoryWindow?
        let title: String
        let subtitle: String
        let rows: [CodexAdvancedWindow]
    }

    private var eventsFiveHourGroups: [EventsFiveHourGroup] {
        let rows = eventsFiveHourRows
        guard !rows.isEmpty else { return [] }
        var buckets: [HistoryWindow.ID: [CodexAdvancedWindow]] = [:]
        var orphans: [CodexAdvancedWindow] = []
        for row in rows {
            guard let interval = row.interval,
                  let week = history.weeklyWindowOverlapping(interval)
            else {
                orphans.append(row)
                continue
            }
            buckets[week.id, default: []].append(row)
        }
        var groups: [EventsFiveHourGroup] = []
        for week in history.codexWeeklyWindows() {
            guard let weekRows = buckets[week.id], !weekRows.isEmpty else { continue }
            let subtitle = week.current ? "This week" : week.periodLabel
            groups.append(EventsFiveHourGroup(
                id: "\(week.id.meter.rawValue)|\(week.id.start.timeIntervalSince1970)",
                week: week,
                title: week.dateLabel,
                subtitle: "\(weekRows.count) · \(subtitle)",
                rows: weekRows
            ))
        }
        if !orphans.isEmpty {
            groups.append(EventsFiveHourGroup(
                id: "unmatched",
                week: nil,
                title: "No saved weekly curve",
                subtitle: "\(orphans.count)",
                rows: orphans
            ))
        }
        return groups
    }

    private var preferredExpandedFiveHourGroupID: String? {
        if case .fiveHour(let id) = history.eventsSelection {
            if let match = eventsFiveHourGroups.first(where: { $0.rows.contains { $0.id == id } }) {
                return match.id
            }
        }
        if let browsed = history.browsedWindow,
           let match = eventsFiveHourGroups.first(where: { $0.week?.id == browsed }) {
            return match.id
        }
        return eventsFiveHourGroups.first?.id
    }

    private func isFiveHourGroupExpanded(_ id: String) -> Bool {
        if let override = fiveHourExpandedOverrides[id] { return override }
        return id == preferredExpandedFiveHourGroupID
    }

    private func activateFiveHourGroup(_ group: EventsFiveHourGroup) {
        if isFiveHourGroupExpanded(group.id) {
            fiveHourExpandedOverrides[group.id] = false
            return
        }
        if let week = group.week {
            history.browseFiveHourWeek(week.id)
        } else {
            history.clearEventsSelection()
        }
        fiveHourExpandedOverrides[group.id] = true
    }

    private var eventsDiscrepancies: [CursorDiscrepancyEvent] {
        guard let store, store.discrepancyDetectionEnabled else { return [] }
        return store.cursorDiscrepancyEvents.reversed()
    }

    private var eventsResets: [HistoryResetEvent] {
        guard let store else { return [] }
        let midWindow = store.midWindowQuotaResetEvents.filter { event in
            guard case .codex = event.meterId else { return true }
            return store.codex.enabled && !store.codex.requiresSignIn
                && event.accountID == store.codex.activeAccountID
        }.map(HistoryResetEvent.midWindow)
        let earlyWindows: [HistoryResetEvent]
        if store.codex.enabled && !store.codex.requiresSignIn {
            earlyWindows = store.codexEarlyWindowResets.filter {
                $0.accountID == store.codex.activeAccountID
            }.map(HistoryResetEvent.earlyWindow)
        } else {
            earlyWindows = []
        }
        return (midWindow + earlyWindows).sorted { $0.sortDate > $1.sortDate }
    }

    @ViewBuilder private var eventsBrowser: some View {
        VStack(alignment: .leading, spacing: 8) {
            eventsTabBar
            if let caption = history.eventsCaption {
                Text(caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Plotted event: \(caption)")
            }
            switch history.eventsTab {
            case .fiveHour:
                eventsFiveHourList
            case .discrepancies:
                eventsDiscrepancyList
            case .resets:
                eventsResetList
            }
        }
    }

    private var eventsTabBar: some View {
        HStack(spacing: 0) {
            eventsTabButton(.fiveHour, count: eventsFiveHourRows.count, color: Self.fiveHourColor, avatar: .codex)
            eventsTabButton(.discrepancies, count: eventsDiscrepancies.count, color: Self.discColor, avatar: .cursor)
            eventsTabButton(.resets, count: eventsResets.count, color: Self.resetColor)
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
        .accessibilityLabel("Events")
    }

    private func eventsTabButton(
        _ tab: QuotaHistoryModel.EventsTab,
        count: Int,
        color: Color,
        avatar: BarIcon.Avatar? = nil
    ) -> some View {
        let selected = history.eventsTab == tab
        let hovered = eventsTabHover == tab
        let labelInk = selected ? Color.primary : Color.secondary
        // Pre-tinted NSImage ignores ButtonStyle foreground — match menu-blue white labels.
        let avatarInk = hovered ? Color.white : labelInk
        return Button {
            history.selectEventsTab(
                tab,
                browsedHostsResets: browsedHostsResets,
                resetEvents: eventsResets
            )
        } label: {
            HStack(spacing: 4) {
                if let avatar {
                    Image(nsImage: BarIcon.tintedAvatar(avatar, ink: NSColor(avatarInk), pointSize: 11))
                        .frame(width: 11, height: 11)
                        .accessibilityHidden(true)
                }
                Text(tab.rawValue)
                    .fontWeight(selected ? .semibold : .regular)
                Text("\(count)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(selected ? color : Color.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(color.opacity(selected ? 0.22 : 0.08)))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelActionButtonStyle(
            isHovered: hovered,
            idleBackground: selected ? Color.primary.opacity(0.06) : .clear
        ))
        .onContinuousHover { phase in
            switch phase {
            case .active: eventsTabHover = tab
            case .ended:
                if eventsTabHover == tab { eventsTabHover = nil }
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var eventsFiveHourList: some View {
        let groups = eventsFiveHourGroups
        if groups.isEmpty {
            Text("No Codex 5-hour windows recorded.")
                .foregroundStyle(.secondary)
        } else {
            eventsScrollList(count: groups.reduce(0) { $0 + $1.rows.count } + groups.count) {
                ForEach(groups) { group in
                    eventsFiveHourGroup(group)
                }
            }
            .onChange(of: history.eventsSelection) { _, selection in
                guard case .fiveHour(let id) = selection,
                      let groupID = eventsFiveHourGroups.first(where: { $0.rows.contains { $0.id == id } })?.id
                else { return }
                fiveHourExpandedOverrides[groupID] = true
            }
        }
    }

    @ViewBuilder
    private func eventsFiveHourGroup(_ group: EventsFiveHourGroup) -> some View {
        let expanded = isFiveHourGroupExpanded(group.id)
        let averageShare = CodexFiveHourWeeklyRatioRecord.meanWeeklyShare(
            of: group.rows.compactMap(\.ratio)
        )
        let averageLabel = averageShare.map { "≈\(eventsFormatRatioPercent($0))% of 7d" }
        VStack(alignment: .leading, spacing: 0) {
            Button { activateFiveHourGroup(group) } label: {
                HStack(spacing: 6) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 10, alignment: .center)
                    Text(group.title)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if let averageLabel {
                        Text(averageLabel)
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Self.fiveHourColor)
                            .fixedSize()
                    }
                    Text(group.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 4)
                .background {
                    PanelChrome.fill(Color.primary.opacity(0.04), minimum: PanelChrome.buttonRadius)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(group.title)
            .accessibilityValue(
                averageLabel.map { "\($0), \(group.subtitle)" } ?? group.subtitle
            )
            .accessibilityHint(
                expanded
                    ? "Collapse week"
                    : (group.week == nil
                        ? "Expand week"
                        : "Expand week and plot its 5-hour windows")
            )
            .accessibilityAddTraits(.isHeader)

            if expanded {
                ForEach(group.rows) { row in
                    eventsFiveHourRow(row)
                }
            }
        }
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private func eventsFiveHourRow(_ row: CodexAdvancedWindow) -> some View {
        let selected = history.eventsSelection == .fiveHour(row.id)
        VStack(alignment: .leading, spacing: 0) {
            Button { history.selectFiveHour(row) } label: {
                HStack(spacing: 6) {
                    Circle().fill(Self.fiveHourColor.opacity(selected ? 0.9 : 0.55)).frame(width: 6, height: 6)
                    ViewThatFits(in: .horizontal) {
                        Text(eventsFiveHourLabel(row))
                            .fontWeight(selected ? .semibold : .regular)
                            .fixedSize()
                        Text(eventsFiveHourLabel(row, includeToday: false))
                            .fontWeight(selected ? .semibold : .regular)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if !selected, let implied = row.ratio?.weeklyEstimate {
                        Text("≈\(eventsFormatRatioPercent(implied))% of 7d")
                            .foregroundStyle(.secondary)
                            .fixedSize()
                        eventsChipDivider
                            .accessibilityHidden(true)
                    }
                    if let used = row.observed?.usedPercent {
                        Text("\(QuotaPercent.format(used)) used")
                    } else if let peak = row.ratio?.peak5h {
                        Text("\(eventsFormatRatioPercent(peak))% peak")
                    }
                }
                .monospacedDigit()
                .padding(.vertical, 5)
                .padding(.leading, 16)
                .padding(.trailing, 4)
                .background {
                    if selected {
                        PanelChrome.fill(Self.fiveHourColor.opacity(0.12), minimum: PanelChrome.buttonRadius)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])

            if selected, let ratio = row.ratio {
                Text("5h→7d · \(eventsRatioDetailLabel(ratio))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 28)
                    .padding(.trailing, 4)
                    .padding(.bottom, 5)
                    .accessibilityLabel("5 hour to 7 day, \(eventsRatioDetailLabel(ratio))")
            }
        }
    }

    private var eventsChipDivider: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.35))
            .frame(width: 1, height: 10)
    }

    private func eventsRatioDetailLabel(_ record: CodexFiveHourWeeklyRatioRecord) -> String {
        if let implied = record.weeklyEstimate, let delta = record.weeklyDelta {
            let peak = eventsFormatRatioPercent(record.peak5h)
            let deltaText = eventsFormatSignedRatioPercent(delta)
            let impliedText = eventsFormatRatioPercent(implied)
            return "peak \(peak)% · Δ7d \(deltaText)% · ≈\(impliedText)% of 7d"
        }
        let reason: String
        switch record.incompleteReason {
        case .weeklyResetMidPeriod: reason = "7d reset mid-period"
        case .peakZero: reason = "peak 0%"
        case .missingUsage: reason = "missing usage"
        case .missingWeeklyBaseline: reason = "no weekly reading near the window start"
        case .missingWeeklyEnd: reason = "no reliable weekly reading near the end"
        case .noMeasurableWeeklyChange: reason = "no measurable weekly change"
        case .none: reason = "not enough weekly data for an estimate"
        }
        return "Weekly estimate unavailable · \(reason)"
    }

    private func eventsFormatSignedRatioPercent(_ value: Double) -> String {
        let body = eventsFormatRatioPercent(abs(value))
        if value > 0 { return "+\(body)" }
        if value < 0 { return "−\(body)" }
        return body
    }

    private struct EventsDiscrepancyClusterGroup: Identifiable {
        let id: String
        let cluster: CursorDiscrepancyCluster
        var title: String {
            let count = cluster.events.count
            let countLabel = count == 1 ? "1 event" : "\(count) events"
            let span = String(format: "%.1f–%.1f%%", cluster.elapsedLo, cluster.elapsedHi)
            return "Cluster · \(countLabel) · \(span)"
        }
    }

    private struct EventsDiscrepancyWindowGroup: Identifiable {
        let id: String
        let window: HistoryWindow?
        let title: String
        let subtitle: String
        let clusters: [EventsDiscrepancyClusterGroup]
        var eventCount: Int { clusters.reduce(0) { $0 + $1.cluster.events.count } }
    }

    private var eventsDiscrepancyGroups: [EventsDiscrepancyWindowGroup] {
        let rows = eventsDiscrepancies
        guard !rows.isEmpty else { return [] }
        var buckets: [HistoryWindow.ID: [CursorDiscrepancyEvent]] = [:]
        var orphans: [CursorDiscrepancyEvent] = []
        for event in rows {
            let meter: PaceHistoryMeterId = event.meter == .cursorModels ? .cursor : .other
            if let match = history.windowContaining(event.timestamp, meter: meter) {
                buckets[match.id, default: []].append(event)
            } else {
                orphans.append(event)
            }
        }
        var groups: [EventsDiscrepancyWindowGroup] = []
        for window in history.cursorFamilyWindows() {
            guard let events = buckets[window.id], !events.isEmpty else { continue }
            let end = window.end ?? window.trace?.last.timestamp ?? window.id.start.addingTimeInterval(30 * 24 * 3600)
            let clusters = CursorDiscrepancyClusterer.cluster(
                events: events,
                periodStart: window.id.start,
                periodEnd: max(end, window.id.start.addingTimeInterval(1))
            ).map { EventsDiscrepancyClusterGroup(id: $0.id, cluster: $0) }
            let subtitle = window.current ? "Current" : window.periodLabel
            groups.append(EventsDiscrepancyWindowGroup(
                id: "\(window.id.meter.rawValue)|\(window.id.start.timeIntervalSince1970)",
                window: window,
                title: "\(window.meterName) · \(window.dateLabel)",
                subtitle: "\(events.count) · \(subtitle)",
                clusters: clusters
            ))
        }
        if !orphans.isEmpty {
            let synthetic = CursorDiscrepancyClusterer.cluster(
                events: orphans,
                periodStart: orphans.map(\.timestamp).min() ?? .distantPast,
                periodEnd: (orphans.map(\.timestamp).max() ?? .distantPast).addingTimeInterval(1)
            ).map { EventsDiscrepancyClusterGroup(id: $0.id, cluster: $0) }
            groups.append(EventsDiscrepancyWindowGroup(
                id: "unmatched",
                window: nil,
                title: "No saved curve",
                subtitle: "\(orphans.count)",
                clusters: synthetic.isEmpty
                    ? [EventsDiscrepancyClusterGroup(
                        id: "orphan-flat",
                        cluster: CursorDiscrepancyCluster(
                            elapsedLo: 0, elapsedHi: 0, centerElapsed: 0, events: orphans
                        )
                    )]
                    : synthetic
            ))
        }
        return groups
    }

    private var preferredExpandedDiscWindowID: String? {
        switch history.eventsSelection {
        case .discrepancy(let id):
            if let match = eventsDiscrepancyGroups.first(where: {
                $0.clusters.contains { $0.cluster.events.contains { $0.id == id } }
            }) { return match.id }
        case .discrepancyCluster(let clusterID):
            if let match = eventsDiscrepancyGroups.first(where: {
                $0.clusters.contains { $0.id == clusterID }
            }) { return match.id }
        default: break
        }
        if let browsed = history.browsedWindow,
           let match = eventsDiscrepancyGroups.first(where: { $0.window?.id == browsed }) {
            return match.id
        }
        return eventsDiscrepancyGroups.first?.id
    }

    /// Child event selection reveals its cluster; cluster-row selection does not expand.
    private var preferredExpandedDiscClusterID: String? {
        guard case .discrepancy(let id) = history.eventsSelection else { return nil }
        return eventsDiscrepancyGroups
            .flatMap(\.clusters)
            .first { $0.cluster.events.contains { $0.id == id } }?
            .id
    }

    private func isDiscWindowExpanded(_ id: String) -> Bool {
        if let override = discWindowExpandedOverrides[id] { return override }
        return id == preferredExpandedDiscWindowID
    }

    private func isDiscClusterExpanded(_ id: String) -> Bool {
        if let override = discClusterExpandedOverrides[id] { return override }
        return id == preferredExpandedDiscClusterID
    }

    private func toggleDiscWindow(_ id: String) {
        discWindowExpandedOverrides[id] = !isDiscWindowExpanded(id)
    }

    private func toggleDiscCluster(_ id: String) {
        discClusterExpandedOverrides[id] = !isDiscClusterExpanded(id)
    }

    @ViewBuilder private var eventsDiscrepancyList: some View {
        let groups = eventsDiscrepancyGroups
        if groups.isEmpty {
            Text(store?.discrepancyDetectionEnabled == true ? "No discrepancies recorded." : "Discrepancy detection is off.")
                .foregroundStyle(.secondary)
        } else {
            eventsScrollList(count: groups.reduce(0) { $0 + $1.eventCount } + groups.count) {
                ForEach(groups) { group in
                    eventsDiscrepancyWindowGroup(group)
                }
            }
            .onChange(of: history.eventsSelection) { _, selection in
                switch selection {
                case .discrepancy(let id):
                    if let group = eventsDiscrepancyGroups.first(where: {
                        $0.clusters.contains { $0.cluster.events.contains { $0.id == id } }
                    }) {
                        discWindowExpandedOverrides[group.id] = true
                        if let cluster = group.clusters.first(where: {
                            $0.cluster.events.contains { $0.id == id }
                        }) {
                            discClusterExpandedOverrides[cluster.id] = true
                        }
                    }
                case .discrepancyCluster(let clusterID):
                    if let group = eventsDiscrepancyGroups.first(where: {
                        $0.clusters.contains { $0.id == clusterID }
                    }) {
                        discWindowExpandedOverrides[group.id] = true
                    }
                default: break
                }
            }
        }
    }

    @ViewBuilder
    private func eventsDiscrepancyWindowGroup(_ group: EventsDiscrepancyWindowGroup) -> some View {
        let expanded = isDiscWindowExpanded(group.id)
        VStack(alignment: .leading, spacing: 0) {
            Button { toggleDiscWindow(group.id) } label: {
                HStack(spacing: 6) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 10, alignment: .center)
                    Text(group.title)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(group.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 4)
                .background {
                    PanelChrome.fill(Color.primary.opacity(0.04), minimum: PanelChrome.buttonRadius)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(group.title)
            .accessibilityValue(group.subtitle)
            .accessibilityHint(expanded ? "Collapse window" : "Expand window")
            .accessibilityAddTraits(.isHeader)

            if expanded {
                ForEach(group.clusters) { clusterGroup in
                    eventsDiscrepancyClusterGroup(clusterGroup, window: group.window)
                }
            }
        }
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private func eventsDiscrepancyClusterGroup(
        _ group: EventsDiscrepancyClusterGroup,
        window: HistoryWindow?
    ) -> some View {
        let expanded = isDiscClusterExpanded(group.id)
        let selected = history.eventsSelection == .discrepancyCluster(group.id)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Button { toggleDiscCluster(group.id) } label: {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 10, alignment: .center)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "Collapse cluster" : "Expand cluster")

                Button {
                    if let window {
                        history.selectDiscrepancyCluster(group.cluster, in: window)
                    } else if let first = group.cluster.events.first {
                        history.selectDiscrepancy(first)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle().fill(Self.discColor.opacity(selected ? 0.9 : 0.55)).frame(width: 6, height: 6)
                        Text(group.title)
                            .fontWeight(selected ? .semibold : .regular)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let start = group.cluster.events.map(\.timestamp).min(),
                           let end = group.cluster.events.map(\.timestamp).max() {
                            ViewThatFits(in: .horizontal) {
                                Text(QuotaHistoryDateRange.format(start: start, end: start == end ? nil : end))
                                    .fixedSize()
                                Text(QuotaHistoryDateRange.format(start: start, end: start == end ? nil : end, includeToday: false))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            .padding(.vertical, 5)
            .padding(.leading, 16)
            .padding(.trailing, 4)
            .background {
                if selected {
                    PanelChrome.fill(Self.discColor.opacity(0.12), minimum: PanelChrome.buttonRadius)
                }
            }

            if expanded {
                ForEach(group.cluster.events) { event in
                    eventsDiscrepancyRow(event)
                }
            }
        }
    }

    @ViewBuilder
    private func eventsDiscrepancyRow(_ event: CursorDiscrepancyEvent) -> some View {
        let selected = history.eventsSelection == .discrepancy(event.id)
        Button { history.selectDiscrepancy(event) } label: {
            HStack(spacing: 6) {
                Circle().fill(Self.discColor.opacity(selected ? 0.9 : 0.55)).frame(width: 6, height: 6)
                Text(eventsDiscrepancyLabel(event)).fontWeight(selected ? .semibold : .regular).lineLimit(1)
                Spacer(minLength: 4)
                Text(event.timestamp.formatted(.dateTime.month(.abbreviated).day().hour().minute()))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.vertical, 5)
            .padding(.leading, 32)
            .padding(.trailing, 4)
            .background {
                if selected {
                    PanelChrome.fill(Self.discColor.opacity(0.12), minimum: PanelChrome.buttonRadius)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var eventsResetList: some View {
        let rows = eventsResets
        if rows.isEmpty {
            Text("No quota resets recorded.")
                .foregroundStyle(.secondary)
        } else {
            eventsScrollList(count: rows.count) {
                ForEach(rows) { event in
                    let selected = history.eventsSelection == .reset(event.id)
                    Button { history.selectReset(event) } label: {
                        HStack(spacing: 6) {
                            Circle().fill(Self.resetColor.opacity(selected ? 0.9 : 0.55)).frame(width: 6, height: 6)
                            Text(eventsResetLabel(event)).fontWeight(selected ? .semibold : .regular).lineLimit(1)
                            Spacer(minLength: 4)
                            ViewThatFits(in: .horizontal) {
                                Text(eventsResetDate(event))
                                    .fixedSize()
                                Text(eventsResetDate(event, includeToday: false))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, 5)
                        .padding(.horizontal, 4)
                        .background {
                            if selected {
                                PanelChrome.fill(Self.resetColor.opacity(0.12), minimum: PanelChrome.buttonRadius)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder
    private func eventsScrollList<Content: View>(count: Int, @ViewBuilder content: () -> Content) -> some View {
        if count <= 6 {
            VStack(spacing: 0) { content() }
        } else {
            ScrollView {
                LazyVStack(spacing: 0) { content() }
            }
            .frame(height: 170)
        }
    }

    private func eventsFiveHourLabel(_ row: CodexAdvancedWindow, includeToday: Bool = true) -> String {
        if let interval = row.interval {
            return QuotaHistoryDateRange.format(start: interval.start, end: interval.end, includeToday: includeToday)
        }
        if let closed = row.ratio?.closedAt {
            return "Closed \(closed.formatted(.dateTime.day().month(.abbreviated).hour().minute()))"
        }
        return "5-hour window"
    }

    private func eventsFormatRatioPercent(_ value: Double) -> String {
        String(format: "%g", (value * 10).rounded() / 10)
    }

    private func eventsDiscrepancyLabel(_ event: CursorDiscrepancyEvent) -> String {
        let meter = event.meter == .cursorModels ? "Cursor" : "Other"
        let kind: String = {
            switch event.kind {
            case .unbilledActivity: return "Unbilled"
            case .unattributedQuotaChange: return "Unattributed"
            }
        }()
        let models = event.displayModelLabel
        return models == "—" ? "\(kind) · \(meter)" : "\(kind) · \(meter) · \(models)"
    }

    private func eventsResetLabel(_ event: HistoryResetEvent) -> String {
        let meter: String
        switch event.meterId {
        case .cursor: meter = "Cursor"
        case .other: meter = "Other"
        case .grok: meter = "Grok"
        case .codex(let id):
            meter = id == "codex.primary" ? "Codex 5h" : id == "codex.secondary" ? "Codex 7d" : id
        }
        switch event {
        case .midWindow(let reset):
            return "\(meter) \(String(format: "%.1f→%.1f%%", reset.beforeUsedPct, reset.afterUsedPct))"
        case .earlyWindow(let reset):
            return "Codex 7d · \(reset.evidence == .observed ? "Early reset" : "Possible reset")"
        }
    }

    private func eventsResetDate(_ event: HistoryResetEvent, includeToday: Bool = true) -> String {
        switch event {
        case .midWindow(let reset):
            return QuotaHistoryDateRange.format(start: reset.beforeTimestamp, end: reset.afterTimestamp,
                                                includeToday: includeToday, includeTimeAcrossDays: true)
        case .earlyWindow(let reset):
            return "Overlap · " + QuotaHistoryDateRange.format(start: reset.newStart, end: reset.scheduledEnd,
                                                               includeToday: includeToday, includeTimeAcrossDays: true)
        }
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
            if window.earlyReset != nil {
                Text("Gray: scheduled remainder after the new window started · amber: reset boundary.")
                    .foregroundStyle(.secondary)
            }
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
                    ViewThatFits(in: .horizontal) {
                        Text(item.dateLabel).fixedSize()
                        Text(item.compactDateLabel).lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    Text(item.compact ? "\(item.periodLabel) · compacted" : item.periodLabel)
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
                        Label("Add window", systemImage: "plus")
                    }
                    .buttonStyle(CompactPlotChromeButtonStyle(horizontalPadding: 8))
                    .help("Add a window to Compare")
                    .accessibilityLabel("Add window to Compare")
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
                            .frame(width: 12, height: 10)
                        }
                        .buttonStyle(CompactPlotChromeButtonStyle(horizontalPadding: 6))
                        .help("Edit curve color and line pattern")
                        .accessibilityLabel("Style \(window.meterName), \(window.dateLabel)")
                        curvePickers($curve, window: window)
                            .opacity(curve.isVisible ? 1 : 0.55)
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
            Text(detail.percent)
                .monospacedDigit()
                .frame(minWidth: 34, alignment: .trailing)
                .help(detail.description)
                .accessibilityLabel(detail.description)
        } else {
            Text("—").monospacedDigit().frame(minWidth: 34, alignment: .trailing)
        }
    }

    private struct UsedDetail {
        var percent: String
        var description: String
    }

    private func usedDetail(_ window: HistoryWindow) -> UsedDetail? {
        guard let trace = window.trace else { return nil }
        let percent: Double
        var approximate = window.compact
        var stampDate: Date?
        var estimatedReading = false
        if let selectedElapsed {
            guard let reading = PaceHistoryReadingPresentation.reading(
                trace.readings, at: selectedElapsed, snap: 0
            ) else { return nil }
            switch reading {
            case .saved(let sample):
                percent = sample.usedPct
                stampDate = sample.timestamp
            case .estimated(let usage):
                estimatedReading = true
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
        let readingKind = estimatedReading ? "Estimated usage" : (selectedElapsed == nil ? "Latest reading" : "Reading")
        let description = stampDate.map {
            "\(readingKind): \(percentText) used at \(QuotaHistoryDateRange.format(start: $0, end: nil))"
        } ?? "\(readingKind): \(percentText) used"
        return UsedDetail(percent: percentText, description: description)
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

    private func curvePickers(_ curve: Binding<PlottedCurve>, window: HistoryWindow) -> some View {
        HStack(spacing: 4) {
            CompareQuotaMenu(curve: curve, window: window, history: history)
                .frame(width: 75, height: 20)
            CompareWindowMenu(curve: curve, window: window, history: history)
                .frame(minWidth: 117, maxWidth: .infinity, minHeight: 20, maxHeight: 20)
        }
        .frame(maxWidth: .infinity)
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
