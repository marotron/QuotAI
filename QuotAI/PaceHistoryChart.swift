import Charts
import SwiftUI
import QuotAICore

/// Panel pace-history plot: 2:1 used × elapsed with corridors, trajectories, and hover tip.
struct PaceHistoryChart: View {
    var cursorThresholds: PaceAlertThresholds
    var grokThresholds: PaceAlertThresholds
    var series: [PaceHistoryMeterId: [PaceHistorySample]]
    var showOtherModels: Bool
    /// Precomputed discrepancy clusters for soft grey bands + advanced strip.
    var discrepancyClusters: [CursorDiscrepancyCluster] = []
    /// Mid-window used-% cliffs for the currently plotted meters.
    var midWindowQuotaResets: [MidWindowQuotaResetEvent] = []
    var cursorPeriod: ClosedRange<Date>? = nil
    var quotaHistory: PaceHistorySampleStore? = nil
    var codexHistoryAccountID: String? = nil
    /// Closed Codex 5h→7d ratio records; sorted by close date in Advanced.
    var fiveHourWeeklyRatioRecords: [CodexFiveHourWeeklyRatioRecord] = []
    /// When off, suppress ratio rows and details even when old records exist.
    var fiveHourWeeklyRatioTrackingEnabled: Bool = false
    var codexCurrentWeek: CodexWeeklyHistoryPeriod? = nil
    var codexWeeks: [CodexWeeklyHistoryPeriod] = []
    var codexWeeklyShortWindows: [CodexWeeklyShortWindow] = []
    var codexWeeklySamples: (CodexWeeklyHistoryPeriod) -> [PaceHistorySample] = { _ in [] }
    var seriesNames: [PaceHistoryMeterId: String] = [:]
    /// Meter-avatar filter from the panel (solo / hide / all).
    var seriesFilter: PaceHistorySeriesFilter = .all
    /// X (elapsed %) domain. Held by the panel so remounts via `.id(paceHistoryEpoch)` keep zoom.
    @Binding var xDomain: ClosedRange<Double>

    /// Persisted, not `@State`: the chart is remounted on every history write (`.id(paceHistoryEpoch)`),
    /// which would reset `@State`. Default hides Readings; other layers start visible.
    @AppStorage("paceHistoryHiddenLayers") private var hiddenLayersRaw =
        PaceHistoryChartLayer.defaultHiddenLayersRaw
    /// Family corridor visibility (separate from over/under/even chips). Default: Cursor only.
    @AppStorage("paceHistoryShowCursorCorridor") private var showCursorCorridor = true
    @AppStorage("paceHistoryShowGrokCorridor") private var showGrokCorridor = false
    @State private var previousCodexSamples: [PaceHistorySample]?
    @State private var selectedHistoryMeter: PaceHistoryMeterId?
    @State private var selectedHistoryPeriod: Date?
    @State private var archivedQuotaSamples: [PaceHistorySample] = []
    @State private var hoverElapsed: Double?
    /// Live brush while dragging (session-only; cleared on release).
    @State private var brush: BrushSelection?
    /// Advanced disclosure only — not persisted across launches / chart remounts.
    @State private var advancedOpen = false
    @State private var advancedTab: AdvancedTab? = .discrepancies
    @State private var stripBodyOpen = false
    @State private var selectedClusterID: String?
    @State private var selectedCodexWindowID: CodexAdvancedWindow.ID?
    @State private var selectedDiscrepancyEventID: CursorDiscrepancyEvent.ID?
    @State private var selectedQuotaResetID: MidWindowQuotaResetEvent.ID?
    /// Hover-expanding legend chip title (Over / Under / Ideal).
    @State private var hoveredLegendChip: String?

    private enum AdvancedTab: String, Hashable {
        case discrepancies
        case codex
        case resets

        var chartLayer: PaceHistoryChartLayer {
            switch self {
            case .discrepancies: return .disc
            case .codex: return .codexWindows
            case .resets: return .quotaResets
            }
        }
    }
    /// Zoom badge hover — "Reset" turns blue while the pointer is over the capsule.
    @State private var zoomBadgeHovered = false
    @Environment(\.colorScheme) private var colorScheme

    private struct BrushSelection: Equatable {
        var a: Double
        var b: Double
        var lo: Double { min(a, b) }
        var hi: Double { max(a, b) }
        var span: Double { hi - lo }
        var isValid: Bool { PaceHistoryChartZoom.isValidSelection(span: span) }
    }

    private var previousCodexWeek: CodexWeeklyHistoryPeriod? { codexCurrentWeek?.previous(in: codexWeeks) }

    private var displayedCodexWeek: CodexWeeklyHistoryPeriod? {
        if let meter = codexCurrentWeek.map({ PaceHistoryMeterId.codex($0.windowID) }), meter == selectedHistoryMeter, let selectedHistoryPeriod,
           let duration = archivedQuotaSamples.last?.periodEnd?.timeIntervalSince(selectedHistoryPeriod),
           case .codex(let id) = meter {
            return CodexWeeklyHistoryPeriod(windowID: id, duration: duration,
                resetsAt: selectedHistoryPeriod.addingTimeInterval(duration))
        }
        return previousCodexSamples == nil ? codexCurrentWeek : previousCodexWeek
    }

    private var plottedSeries: [PaceHistoryMeterId: [PaceHistorySample]] {
        var displayed = series
        if let current = codexCurrentWeek, let previous = previousCodexWeek, let previousCodexSamples {
            displayed.removeValue(forKey: .codex(current.windowID))
            displayed[.codex(previous.windowID)] = previousCodexSamples
        }
        if let selectedHistoryMeter, selectedHistoryPeriod != nil {
            displayed[selectedHistoryMeter] = archivedQuotaSamples
        }
        return displayed
    }

    private var hiddenLayers: Set<PaceHistoryChartLayer> {
        Set(hiddenLayersRaw.split(separator: ",").compactMap { PaceHistoryChartLayer(rawValue: String($0)) })
    }

    private var visibleLayers: Set<PaceHistoryChartLayer> {
        Set(PaceHistoryChartLayer.allCases).subtracting(hiddenLayers)
    }

    private func showsAdvancedLayer(_ layer: PaceHistoryChartLayer) -> Bool {
        advancedOpen && visibleLayers.contains(layer)
    }

    private func toggleLayer(_ layer: PaceHistoryChartLayer) {
        var hidden = hiddenLayers
        if hidden.contains(layer) {
            hidden.remove(layer)
        } else {
            hidden.insert(layer)
        }
        hiddenLayersRaw = hidden.map(\.rawValue).sorted().joined(separator: ",")
    }

    /// Panel 470 − 14×2 well margin − 14×2 well pad (same fill as proto `svg { width:100% }`).
    /// Fixed — no GeometryReader↔@State loop (that hung Charts / Metal on open).
    private let plotW: CGFloat = 414
    private var plotH: CGFloat { plotW / 2 }
    /// 22 — gutter below the plot that hosts the outside x-axis labels.
    private let axisPadBottom: CGFloat = 22
    /// Y-only: 87.5 hosts the rotated "Used %" title between 100 and 75.
    private let axisTicksY: [Double] = [0, 25, 50, 75, 87.5, 100]
    private var axisTicksX: [Double] {
        PaceHistoryChartZoom.xAxisTickValues(domain: xDomain)
    }

    private static let cursorColor = Color(red: 0x8b / 255, green: 0x5c / 255, blue: 0xf6 / 255)
    private static let otherColor = Color(red: 0xd9 / 255, green: 0x46 / 255, blue: 0xef / 255)
    private static let grokColor = Color(red: 0xc0 / 255, green: 0x84 / 255, blue: 0xfc / 255)
    private static let evenColor = Color(red: 0x86 / 255, green: 0x86 / 255, blue: 0x8b / 255)
    private static let overFill = Color(red: 1, green: 0x9f / 255, blue: 0x0a / 255)
    private static let underFill = Color(red: 0x0a / 255, green: 0x84 / 255, blue: 1)
    private static let tertiary = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
    private static let discColor = Color(red: 0x7c / 255, green: 0x3a / 255, blue: 0xed / 255)
    private static let codexBandColor = Color(red: 0x14 / 255, green: 0xb8 / 255, blue: 0xa6 / 255)
    private static let quotaResetColor = Color(red: 0xf5 / 255, green: 0x9e / 255, blue: 0x0b / 255)
    /// ~1.5pt min band width in elapsed-% space at `plotW`.
    private var discMinElapsedSpan: Double { Double(1.5 / plotW * 100) }

    private enum ChipTitleVisibility {
        case always
        case never
        case onHover
    }

    /// Plot box hairline — mirrors `MenuBarWindowPanel.divider` (card border).
    private var chartBoxBorder: Color {
        colorScheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color(red: 0xd2 / 255, green: 0xd2 / 255, blue: 0xd7 / 255)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            chartBody
                .frame(width: plotW, height: plotH + axisPadBottom)
                .frame(maxWidth: .infinity)
                // Keep Charts out of any residual layout animation on hide.
                .geometryGroup()
                .transaction { $0.animation = nil }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Pace history chart, used percent versus elapsed percent")

            legend
                // Leaving the plot for the legend/… control often skips hover
                // `.ended`; clear so the dashed RuleMark does not stick on the right.
                .onHover { if $0 { hoverElapsed = nil } }

            if advancedOpen { advancedContent }
        }
    }

    private var chartBody: some View {
        Chart {
            discBandMarks
            codexShortWindowMarks
            quotaResetBandMarks
            overMarks
            underMarks
            evenMarks
            advancedSelectionMarks
            seriesMarks
            hoverMarks
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: axisTicksX) { value in
                // Interior dashed grid only — domain ends sit on the solid axis rect;
                // 87.5 and 83.5 are label-only strips on the full plane (no grid).
                if let n = value.as(Double.self), !isXPerimeterTick(n),
                   abs(n - 87.5) > 0.01, abs(n - 83.5) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
                if let n = value.as(Double.self) {
                    AxisValueLabel {
                        xTickLabel(n)
                    }
                }
            }
        }
        .chartYAxis {
            // `.inset` draws labels inside the plot at the leading edge
            // (proto `data-yaxis="inside"`); no gutter is reserved either side.
            AxisMarks(preset: .inset, position: .leading, values: axisTicksY) { value in
                if let n = value.as(Double.self), !isPlotPerimeterTick(n),
                   abs(n - 87.5) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
                AxisValueLabel(anchor: .leading) {
                    if let n = value.as(Double.self) {
                        yTickLabel(n)
                    }
                }
            }
        }
        .chartPlotStyle { plotArea in
            plotArea
                .frame(width: plotW, height: plotH)
                // Same hairline as the chart card border in MenuBarWindowPanel
                // (`divider` 0.8 / 0.5pt) — lighter than the old secondary 0.45.
                .overlay(
                    Rectangle()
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
                let plotOrigin = plotRect.origin.x
                ZStack(alignment: .topLeading) {
                    brushOverlay(proxy: proxy, plotRect: plotRect)

                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            guard brush == nil else {
                                hoverElapsed = nil
                                return
                            }
                            switch phase {
                            case .active(let location):
                                // Axis gutter is still inside this overlay; ignore it so
                                // exiting toward Labels / … does not park a RuleMark
                                // near the right spine.
                                guard plotRect.contains(location) else {
                                    hoverElapsed = nil
                                    return
                                }
                                let localX = location.x - plotOrigin
                                if let elapsed: Double = proxy.value(atX: localX) {
                                    hoverElapsed = clampToDomain(elapsed)
                                }
                            case .ended:
                                hoverElapsed = nil
                            }
                        }
                        .simultaneousGesture(brushDragGesture(proxy: proxy, plotRect: plotRect))
                        .onTapGesture(count: 2) {
                            resetZoom()
                        }
                        .onTapGesture { location in
                            guard brush == nil, plotRect.contains(location) else { return }
                            let localX = location.x - plotOrigin
                            guard let elapsed: Double = proxy.value(atX: localX) else { return }
                            selectCluster(atElapsed: clampToDomain(elapsed))
                        }
                        .focusable()
                        .focusEffectDisabled()
                        .onExitCommand {
                            resetZoom()
                        }

                    zoomBadge
                        .padding(.leading, plotRect.minX + 8)
                        .padding(.top, plotRect.minY + 8)

                    if let hoverElapsed, brush == nil, !hoverReadings.isEmpty {
                        placedTipView(in: geo.size, plotOrigin: plotOrigin, elapsed: hoverElapsed)
                    }
                }
            }
        }
        .chartLegend(.hidden)
    }

    // MARK: - Zoom brush / badge

    @ViewBuilder
    private func brushOverlay(proxy: ChartProxy, plotRect: CGRect) -> some View {
        if let brush,
           let xLo = proxy.position(forX: brush.lo),
           let xHi = proxy.position(forX: brush.hi) {
            let left = plotRect.minX + min(xLo, xHi)
            let right = plotRect.minX + max(xLo, xHi)
            let ok = brush.isValid
            let fill = ok
                ? Color(red: 0x34 / 255, green: 0xc7 / 255, blue: 0x59 / 255).opacity(0.22)
                : Color(red: 0xff / 255, green: 0x3b / 255, blue: 0x30 / 255).opacity(0.18)
            let stroke = ok
                ? Color(red: 0x34 / 255, green: 0xc7 / 255, blue: 0x59 / 255).opacity(0.75)
                : Color(red: 0xff / 255, green: 0x3b / 255, blue: 0x30 / 255).opacity(0.70)

            // Neutral side veils — outside selection only (no red/green).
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

    private func brushDragGesture(proxy: ChartProxy, plotRect: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard plotRect.contains(value.startLocation) else { return }
                let startLocal = value.startLocation.x - plotRect.origin.x
                let curLocal = value.location.x - plotRect.origin.x
                guard let a: Double = proxy.value(atX: startLocal),
                      let b: Double = proxy.value(atX: curLocal) else { return }
                hoverElapsed = nil
                let next = BrushSelection(a: clampToDomain(a), b: clampToDomain(b))
                // Skip sub-pixel domain chatter so Charts is not rebuilt every mouse move.
                if let brush,
                   abs(brush.a - next.a) < 0.05,
                   abs(brush.b - next.b) < 0.05 {
                    return
                }
                brush = next
            }
            .onEnded { _ in
                defer { brush = nil }
                guard let brush else { return }
                guard brush.isValid else { return }
                xDomain = PaceHistoryChartZoom.clamp(brush.lo...brush.hi)
            }
    }

    @ViewBuilder
    private var zoomBadge: some View {
        let preview = brush
        let zoomed = PaceHistoryChartZoom.isZoomed(xDomain)
        if let preview {
            let factor = PaceHistoryChartZoom.zoomFactor(preview.lo...preview.hi)
            zoomBadgeLabel(
                text: String(format: "×%.1f", min(factor, 99.9)),
                showsReset: false,
                previewOK: preview.isValid,
                resetHovered: false
            )
        } else if zoomed {
            Button(action: resetZoom) {
                zoomBadgeLabel(
                    text: String(format: "×%.1f", PaceHistoryChartZoom.zoomFactor(xDomain)),
                    showsReset: true,
                    previewOK: nil,
                    resetHovered: zoomBadgeHovered
                )
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                zoomBadgeHovered = hovering
                if hovering { hoverElapsed = nil }
            }
            .onDisappear { zoomBadgeHovered = false }
            .help("Reset zoom to full elapsed range")
            .accessibilityLabel("Reset zoom")
        }
    }

    private func zoomBadgeLabel(
        text: String,
        showsReset: Bool,
        previewOK: Bool?,
        resetHovered: Bool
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
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.92))
                .shadow(color: .black.opacity(0.10), radius: 5, y: 2)
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5)
        )
        .contentShape(Capsule())
    }

    private func resetZoom() {
        brush = nil
        zoomBadgeHovered = false
        xDomain = PaceHistoryChartZoom.fullDomain
    }

    private func clampToDomain(_ elapsed: Double) -> Double {
        min(max(elapsed, xDomain.lowerBound), xDomain.upperBound)
    }

    // MARK: - Chart content builders

    @ChartContentBuilder
    private var discBandMarks: some ChartContent {
        if showsAdvancedLayer(.disc) {
            ForEach(discrepancyClusters) { cluster in
                if let span = clippedToDomain(paintedDiscSpan(for: cluster)) {
                    RectangleMark(
                        xStart: .value("DiscStart", span.lo),
                        xEnd: .value("DiscEnd", span.hi),
                        yStart: .value("Bottom", 0.0),
                        yEnd: .value("Top", 100.0)
                    )
                    .foregroundStyle(Self.discColor.opacity(0.13))
                }
            }
        }
    }

    @ChartContentBuilder
    private var codexShortWindowMarks: some ChartContent {
        if showsAdvancedLayer(.codexWindows), weeklySeriesVisible,
           let week = displayedCodexWeek {
            ForEach(codexWeeklyShortWindows.filter { $0.start < week.end && $0.end > week.start }) { window in
                if let span = CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
                    start: window.start, end: window.end, periodStart: week.start, periodEnd: week.end
                ), span.lo < xDomain.upperBound, span.hi > xDomain.lowerBound {
                    RectangleMark(
                        xStart: .value("Window start", max(span.lo, xDomain.lowerBound)),
                        xEnd: .value("Window end", min(span.hi, xDomain.upperBound)),
                        yStart: .value("Bottom", 0.0),
                        yEnd: .value("Top", 100.0)
                    )
                    .foregroundStyle(Self.codexBandColor.opacity(0.12))
                }
            }
        }
    }

    @ChartContentBuilder
    private var quotaResetBandMarks: some ChartContent {
        if showsAdvancedLayer(.quotaResets) {
            ForEach(midWindowQuotaResets) { event in
                if let span = clippedToDomain(paintedQuotaResetSpan(for: event)) {
                    RectangleMark(
                        xStart: .value("ResetStart", span.lo),
                        xEnd: .value("ResetEnd", span.hi),
                        yStart: .value("Bottom", 0.0),
                        yEnd: .value("Top", 100.0)
                    )
                    .foregroundStyle(Self.quotaResetColor.opacity(0.13))
                }
            }
        }
    }

    @ChartContentBuilder
    private var advancedSelectionMarks: some ChartContent {
        if showsAdvancedLayer(.codexWindows),
           let id = selectedCodexWindowID,
           let row = codexAdvancedRows.first(where: { $0.id == id }),
           let span = chartSpan(for: row), let clipped = clippedToDomain(span) {
            selectedBand(clipped, color: Self.codexBandColor)
        }
        if showsAdvancedLayer(.quotaResets), advancedTab == .resets,
           let resetID = selectedQuotaResetID,
           let event = midWindowQuotaResets.first(where: { $0.id == resetID }),
           let clipped = clippedToDomain(paintedQuotaResetSpan(for: event)) {
            // No single RuleMark: the exact reset moment is unknown; only the before→after gap is known.
            selectedBand(clipped, color: Self.quotaResetColor)
        }
        if showsAdvancedLayer(.disc), advancedTab == .discrepancies,
           let eventID = selectedDiscrepancyEventID,
           let event = selectedCluster?.events.first(where: { $0.id == eventID }),
           let elapsed = elapsed(for: event) {
            // Keep a point event visible at any zoom. The rule marks its actual timestamp.
            let halfWidth = (xDomain.upperBound - xDomain.lowerBound) * 3 / plotW
            if let clipped = clippedToDomain((lo: elapsed - halfWidth, hi: elapsed + halfWidth)) {
                selectedBand(clipped, color: Self.discColor)
            }
            if xDomain.contains(elapsed) {
                RuleMark(x: .value("Discrepancy event", elapsed))
                    .foregroundStyle(Self.discColor.opacity(0.8))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        } else if showsAdvancedLayer(.disc), advancedTab == .discrepancies,
                  stripBodyOpen, let cluster = selectedCluster,
                  let clipped = clippedToDomain(paintedDiscSpan(for: cluster)) {
            selectedBand(clipped, color: Self.discColor)
        }
    }

    private func paintedQuotaResetSpan(for event: MidWindowQuotaResetEvent) -> (lo: Double, hi: Double) {
        let span = event.uncertaintyElapsedSpan
        let hi = max(span.hi, span.lo + discMinElapsedSpan)
        return (span.lo, min(hi, 100))
    }

    private func selectedBand(_ span: (lo: Double, hi: Double), color: Color) -> some ChartContent {
        RectangleMark(
            xStart: .value("Selection start", span.lo),
            xEnd: .value("Selection end", span.hi),
            yStart: .value("Bottom", 0.0),
            yEnd: .value("Top", 100.0)
        )
        .foregroundStyle(color.opacity(0.34))
    }

    @ChartContentBuilder
    private var overMarks: some ChartContent {
        if visibleLayers.contains(.over) {
            if showCursorCorridor {
                overCorridorMarks(
                    boundary: cursorOverBoundary,
                    seriesKey: "cursor",
                    fillOpacity: showGrokCorridor ? 0.10 : 0.16,
                    dash: [3.5, 2.5]
                )
            }
            if showGrokCorridor {
                overCorridorMarks(
                    boundary: grokOverBoundary,
                    seriesKey: "grok",
                    fillOpacity: showCursorCorridor ? 0.10 : 0.16,
                    dash: [2, 2.5]
                )
            }
        }
    }

    @ChartContentBuilder
    private var underMarks: some ChartContent {
        if visibleLayers.contains(.under) {
            if showCursorCorridor {
                underCorridorMarks(
                    boundary: cursorUnderBoundary,
                    seriesKey: "cursor",
                    fillOpacity: showGrokCorridor ? 0.10 : 0.16,
                    dash: [3.5, 2.5]
                )
            }
            if showGrokCorridor {
                underCorridorMarks(
                    boundary: grokUnderBoundary,
                    seriesKey: "grok",
                    fillOpacity: showCursorCorridor ? 0.10 : 0.16,
                    dash: [2, 2.5]
                )
            }
        }
    }

    @ChartContentBuilder
    private func overCorridorMarks(
        boundary: [PaceHistoryChartPoint],
        seriesKey: String,
        fillOpacity: Double,
        dash: [CGFloat]
    ) -> some ChartContent {
        // Keep full corridor geometry; Charts clips drawing to the plot box.
        ForEach(boundary, id: \.elapsedPct) { pt in
            AreaMark(
                x: .value("Elapsed", pt.elapsedPct),
                yStart: .value("Boundary", pt.usedPct),
                yEnd: .value("Top", 100.0),
                series: .value("Layer", "OverFill-\(seriesKey)")
            )
            .foregroundStyle(Self.overFill.opacity(fillOpacity))
            .interpolationMethod(.monotone)
        }
        ForEach(boundary, id: \.elapsedPct) { pt in
            LineMark(
                x: .value("Elapsed", pt.elapsedPct),
                y: .value("Used", pt.usedPct),
                series: .value("Layer", "Over-\(seriesKey)")
            )
            .foregroundStyle(Self.overFill)
            .lineStyle(StrokeStyle(lineWidth: 0.7, dash: dash))
            .interpolationMethod(.monotone)
        }
    }

    @ChartContentBuilder
    private func underCorridorMarks(
        boundary: [PaceHistoryChartPoint],
        seriesKey: String,
        fillOpacity: Double,
        dash: [CGFloat]
    ) -> some ChartContent {
        ForEach(boundary, id: \.elapsedPct) { pt in
            AreaMark(
                x: .value("Elapsed", pt.elapsedPct),
                yStart: .value("Bottom", 0.0),
                yEnd: .value("Boundary", pt.usedPct),
                series: .value("Layer", "UnderFill-\(seriesKey)")
            )
            .foregroundStyle(Self.underFill.opacity(fillOpacity))
            .interpolationMethod(.monotone)
        }
        ForEach(boundary, id: \.elapsedPct) { pt in
            LineMark(
                x: .value("Elapsed", pt.elapsedPct),
                y: .value("Used", pt.usedPct),
                series: .value("Layer", "Under-\(seriesKey)")
            )
            .foregroundStyle(Self.underFill)
            .lineStyle(StrokeStyle(lineWidth: 0.7, dash: dash))
            .interpolationMethod(.monotone)
        }
    }

    @ChartContentBuilder
    private var evenMarks: some ChartContent {
        if visibleLayers.contains(.even) {
            ForEach(evenDiagonal, id: \.elapsedPct) { pt in
                LineMark(
                    x: .value("Elapsed", pt.elapsedPct),
                    y: .value("Used", pt.usedPct),
                    series: .value("Layer", "Even")
                )
                .foregroundStyle(Self.evenColor.opacity(0.85))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .interpolationMethod(.monotone)
            }
        }
    }

    @ChartContentBuilder
    private var seriesMarks: some ChartContent {
        ForEach(plottedMeterIds, id: \.rawValue) { meterId in
            ForEach(downsampledSeriesPoints(for: meterId)) { row in
                LineMark(
                    x: .value("Elapsed", row.elapsedPct),
                    y: .value("Used", row.usedPct),
                    series: .value("Meter", meterId.rawValue)
                )
                .foregroundStyle(color(for: meterId))
                .opacity(0.75)
                .lineStyle(StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
                // Linear matches hover interpolation and keeps reading discs on the stroke.
                // Overview `.monotone` overshot between vertices so discs floated off the curve.
                .interpolationMethod(.linear)
            }

            // Reading marks share line vertices (plus zoom plateau candidates). Spacing
            // keeps Charts cheap; extrema stay marked so peaks the line visits keep a disc.
            if visibleLayers.contains(.readings) {
                ForEach(readingMarkPoints(for: meterId)) { row in
                    readingPointMarks(
                        elapsedPct: row.elapsedPct,
                        usedPct: row.usedPct,
                        ink: color(for: meterId)
                    )
                }
            }
        }

        ForEach(seriesEndPoints) { end in
            // Current tip: original end halo + core (independent of reading-point style).
            PointMark(
                x: .value("Elapsed", end.elapsedPct),
                y: .value("Used", end.usedPct)
            )
            .symbolSize(30)
            .foregroundStyle(Color(nsColor: .windowBackgroundColor))
            PointMark(
                x: .value("Elapsed", end.elapsedPct),
                y: .value("Used", end.usedPct)
            )
            .symbolSize(20)
            .foregroundStyle(color(for: end.meterId))
            .annotation(position: .trailing, alignment: .leading, spacing: 4) {
                HStack(spacing: 2) {
                    if visibleLayers.contains(.icons) {
                        // Other has no dedicated avatar asset — reuse the Cursor
                        // avatar inked in the Other fuchsia, matching the meter row.
                        Image(nsImage: BarIcon.tintedAvatar(
                            avatar(for: end.meterId),
                            ink: nsColor(for: end.meterId),
                            pointSize: 10
                        ))
                        .frame(width: 10, height: 10)
                    }
                    if visibleLayers.contains(.names) {
                        Text(endLabel(for: end.meterId))
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(color(for: end.meterId))
                            .shadow(color: Color(nsColor: .windowBackgroundColor).opacity(0.7), radius: 1.2)
                    }
                }
                .offset(y: endAnnotationOffsetsY[end.meterId] ?? 0)
            }
        }
    }

    /// Target · liked reading mark (prototype): translucent quota plate, thin ring, solid core.
    /// End tips stay on the original halo+core look. Native Charts can't do true destination-out
    /// knock-out; a window-background disc approximates clearing the own line under the plate.
    /// One `PointMark` (not four) so zoomed dense history stays cheap for Charts / Metal.
    @ChartContentBuilder
    private func readingPointMarks(elapsedPct: Double, usedPct: Double, ink: Color) -> some ChartContent {
        // Plate r 2.65 → Ø 5.3; ring r 2.5 / stroke 0.25; core r 1.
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

    @ChartContentBuilder
    private var hoverMarks: some ChartContent {
        if let hoverElapsed {
            RuleMark(x: .value("Hover", hoverElapsed))
                .foregroundStyle(Color.primary.opacity(0.28))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))

            ForEach(hoverReadings) { row in
                PointMark(
                    x: .value("Elapsed", row.elapsed),
                    y: .value("Used", row.used)
                )
                .symbolSize(50)
                .foregroundStyle(color(for: row.id).opacity(0.25))
            }
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    burnChipGroup
                    Spacer(minLength: 4)
                    legendTrailing
                }
                VStack(alignment: .leading, spacing: 6) {
                    burnChipGroup
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        legendTrailing
                    }
                }
            }

        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Chart layer filters")
    }

    private var legendTrailing: some View {
        HStack(spacing: 6) {
            visibilityGroup
            advancedToggle
        }
    }

    private var burnChipGroup: some View {
        chipGroup {
            familyCorridorChip(
                title: "Cursor",
                isOn: showCursorCorridor,
                titleVisibility: .never,
                toggle: { showCursorCorridor.toggle() }
            ) {
                Image(nsImage: BarIcon.tintedAvatar(
                    .cursor,
                    ink: .secondaryLabelColor,
                    pointSize: 10
                ))
                .frame(width: 10, height: 10)
            }
            chipDivider
            familyCorridorChip(
                title: "Grok",
                isOn: showGrokCorridor,
                titleVisibility: .never,
                toggle: { showGrokCorridor.toggle() }
            ) {
                Image(nsImage: BarIcon.tintedAvatar(
                    .grok,
                    ink: .secondaryLabelColor,
                    pointSize: 10
                ))
                .frame(width: 10, height: 10)
            }
            chipDivider
            legendChip(.over, title: "Over burn", titleVisibility: .onHover) {
                burnSwatch(over: true)
            }
            chipDivider
            legendChip(.under, title: "Under burn", titleVisibility: .onHover) {
                burnSwatch(over: false)
            }
            chipDivider
            legendChip(.even, title: "Ideal pace", titleVisibility: .onHover) {
                // Discrete capsules match Over/Under swatches — stroked dashes alias badly at 1pt.
                HStack(spacing: 1.5) {
                    Capsule().fill(Self.evenColor).frame(width: 2.5, height: 1.5)
                    Capsule().fill(Self.evenColor).frame(width: 2.5, height: 1.5)
                    Capsule().fill(Self.evenColor).frame(width: 2.5, height: 1.5)
                }
                .frame(width: 12, height: 8)
            }
        }
    }

    private var visibilityGroup: some View {
        chipGroup {
            legendChip(.names, title: "Labels", titleVisibility: .never) {
                Image(systemName: "textformat")
                    .font(.system(size: 10, weight: .medium))
                    .frame(width: 12, height: 10)
            }
            chipDivider
            legendChip(.icons, title: "Icons", titleVisibility: .never) {
                Image(systemName: "photo")
                    .font(.system(size: 10, weight: .medium))
                    .frame(width: 12, height: 10)
            }
            chipDivider
            legendChip(.readings, title: "Readings", titleVisibility: .never) {
                ZStack {
                    Circle()
                        .fill(Color.secondary.opacity(0.35))
                        .frame(width: 10, height: 10)
                    Circle()
                        .strokeBorder(Color.secondary, lineWidth: 0.85)
                        .frame(width: 9.2, height: 9.2)
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 3.6, height: 3.6)
                }
                .frame(width: 12, height: 10)
            }
        }
    }

    private var advancedToggle: some View {
        let discCount = discrepancyEventCount
        let shortCount = codexAdvancedRows.count
        let resetCount = midWindowQuotaResets.count
        return Button {
            setAdvancedOpen(!advancedOpen)
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 13, weight: .light))
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(advancedOpen ? Color.primary.opacity(0.06) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(advancedOpen ? "Hide advanced" : "Advanced")
        .accessibilityLabel(
            advancedOpen
                ? "Advanced, \(discCount) discrepancies, \(shortCount) Codex 5-hour windows, \(resetCount) mid-window resets"
                : "Show advanced, \(discCount) discrepancies, \(shortCount) Codex 5-hour windows, \(resetCount) mid-window resets"
        )
        .accessibilityAddTraits(advancedOpen ? .isSelected : [])
    }

    private var discrepancyEventCount: Int {
        discrepancyClusters.reduce(0) { $0 + $1.events.count }
    }

    private var codexAdvancedRows: [CodexAdvancedWindow] {
        CodexAdvancedWindow.rows(
            windows: codexWeeklyShortWindows,
            ratios: fiveHourWeeklyRatioTrackingEnabled ? fiveHourWeeklyRatioRecords : []
        )
    }

    private var advancedContent: some View {
        let codexRows = codexAdvancedRows
        return VStack(alignment: .leading, spacing: 8) {
            advancedTabBar(codexCount: codexRows.count, resetCount: midWindowQuotaResets.count)
            if let quotaHistory {
                quotaHistoryPicker(quotaHistory)
            }
            Group {
                switch advancedTab {
                case .discrepancies:
                    if discrepancyClusters.isEmpty {
                        Text("No discrepancies")
                            .foregroundStyle(Self.tertiary)
                            .padding(.vertical, 4)
                    } else {
                        discrepancyStrip
                            .onHover { if $0 { hoverElapsed = nil } }
                    }
                case .codex:
                    if let previousCodexWeek {
                        Toggle("Show previous Codex week on chart", isOn: Binding(
                            get: { previousCodexSamples != nil },
                            set: { showPrevious in
                                previousCodexSamples = showPrevious ? codexWeeklySamples(previousCodexWeek) : nil
                                resetZoom()
                            }
                        ))
                        .toggleStyle(.checkbox)
                    }
                    if previousCodexSamples?.isEmpty == true {
                        Text("No saved readings for the previous Codex week.")
                            .foregroundStyle(Self.tertiary)
                    }
                    codexWindowsList(codexRows)
                case .resets:
                    quotaResetsList
                case nil:
                    EmptyView()
                }
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
        .onChange(of: advancedTab) { _, tab in
            if tab != .codex, previousCodexSamples != nil {
                previousCodexSamples = nil
                resetZoom()
            }
        }
    }

    @ViewBuilder
    private func quotaHistoryPicker(_ history: PaceHistorySampleStore) -> some View {
        let meters = history.archivedMeters(accountID: codexHistoryAccountID)
        if !meters.isEmpty {
            HStack {
                Picker("Quota history", selection: Binding(
                    get: { selectedHistoryMeter },
                    set: { meter in
                        selectedHistoryMeter = meter
                        selectedHistoryPeriod = nil
                        archivedQuotaSamples = []
                        resetZoom()
                    }
                )) {
                    Text("Choose quota").tag(nil as PaceHistoryMeterId?)
                    ForEach(meters, id: \.rawValue) { meter in
                        Text(historyQuotaName(meter)).tag(Optional(meter))
                    }
                }
                if let meter = selectedHistoryMeter {
                    let periods = history.archivedPeriods(for: meter, accountID: codexHistoryAccountID)
                    Picker("Window", selection: Binding(
                        get: { selectedHistoryPeriod },
                        set: { start in
                            selectedHistoryPeriod = start
                            archivedQuotaSamples = start.map {
                                history.archivedSeries(for: meter, startingAt: $0, accountID: codexHistoryAccountID)
                            } ?? []
                            resetZoom()
                        }
                    )) {
                        Text("Current").tag(nil as Date?)
                        ForEach(periods, id: \.start) { period in
                            let start = period.start.formatted(.dateTime.day().month(.abbreviated).year().hour().minute())
                            Text(period.fullResolution ? start : "\(start) · 100×100").tag(Optional(period.start))
                        }
                    }
                    .labelsHidden()
                }
            }
            .pickerStyle(.menu)
            .controlSize(.small)
        }
    }

    private func historyQuotaName(_ meter: PaceHistoryMeterId) -> String {
        if case .codex(let id) = meter, let last = quotaHistory?.archivedPeriods(
            for: meter, accountID: codexHistoryAccountID
        ).first {
            let sample = quotaHistory?.archivedSeries(for: meter, startingAt: last.start, accountID: codexHistoryAccountID).first
            if let end = sample?.periodEnd {
                let hours = Int(end.timeIntervalSince(last.start) / 3600 + 0.5)
                if hours == 5 { return "Codex · 5h" }
                if hours == 168 { return "Codex · 7d" }
            }
            return seriesNames[meter] ?? id
        }
        return endLabel(for: meter)
    }

    private func advancedTabBar(codexCount: Int, resetCount: Int) -> some View {
        HStack(spacing: 0) {
            advancedTabButton(
                .discrepancies,
                title: "Discrepancies",
                count: discrepancyEventCount,
                color: Self.discColor
            )
            advancedTabButton(
                .codex,
                title: "5-hour windows",
                count: codexCount,
                color: Self.codexBandColor,
                accessibilityTitle: "Codex 5-hour windows",
                avatar: .codex
            )
            advancedTabButton(
                .resets,
                title: "Resets",
                count: resetCount,
                color: Self.quotaResetColor
            )
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5)
                )
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Advanced")
    }

    private func setAdvancedTab(_ tab: AdvancedTab?) {
        guard advancedTab != tab else { return }
        selectedCodexWindowID = nil
        selectedDiscrepancyEventID = nil
        selectedQuotaResetID = nil
        if tab == .discrepancies { selectedClusterID = nil }
        advancedTab = tab
    }

    private func advancedTabButton(
        _ tab: AdvancedTab,
        title: String,
        count: Int,
        color: Color,
        accessibilityTitle: String? = nil,
        avatar: BarIcon.Avatar? = nil
    ) -> some View {
        let expanded = advancedTab == tab
        let shown = visibleLayers.contains(tab.chartLayer)
        let a11y = accessibilityTitle ?? title
        let labelInk = expanded ? Color.primary : Color.secondary

        return HStack(spacing: 0) {
            Button {
                setAdvancedTab(expanded ? nil : tab)
            } label: {
                HStack(spacing: 4) {
                    if let avatar {
                        Image(nsImage: BarIcon.tintedAvatar(
                            avatar,
                            ink: NSColor(labelInk),
                            pointSize: 11
                        ))
                        .frame(width: 11, height: 11)
                        .accessibilityHidden(true)
                    }
                    Text(title)
                        .fontWeight(expanded ? .semibold : .regular)
                        .foregroundStyle(labelInk)
                }
                .padding(.leading, 9)
                .padding(.trailing, 4)
                .frame(minHeight: 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(expanded ? "Collapse \(a11y)" : "Expand \(a11y)")
            .accessibilityLabel(a11y)
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")

            Button {
                toggleLayer(tab.chartLayer)
                if !shown { setAdvancedTab(tab) }
            } label: {
                Text("\(count)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(shown ? Color.primary : Color.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        Capsule().fill(shown ? color.opacity(0.28) : Color.primary.opacity(0.08))
                    )
                    .padding(.trailing, 6)
                    .frame(minHeight: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(shown ? "Hide \(a11y) regions on chart" : "Show \(a11y) regions on chart and expand list")
            .accessibilityLabel("\(a11y) chart regions, \(count) records")
            .accessibilityValue(shown ? "Shown" : "Hidden")
        }
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(expanded ? Color.primary.opacity(0.10) : Color.clear)
        )
    }

    private func codexWindowsList(_ rows: [CodexAdvancedWindow]) -> some View {
        Group {
            if rows.isEmpty {
                Text("No observed Codex 5-hour windows")
                    .foregroundStyle(Self.tertiary)
                    .padding(.vertical, 4)
            } else {
                ScrollViewReader { proxy in
                    advancedHistoryList(count: rows.count) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(rows) { row in
                                codexWindowRow(row)
                                    .id(row.id)
                            }
                        }
                    }
                    .task(id: selectedCodexWindowID) {
                        guard let id = selectedCodexWindowID else { return }
                        await Task.yield()
                        if !Task.isCancelled { proxy.scrollTo(id) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func codexWindowRow(_ row: CodexAdvancedWindow) -> some View {
        let expanded = selectedCodexWindowID == row.id
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                toggleCodexWindow(row)
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Self.codexBandColor.opacity(expanded ? 0.9 : 0.55))
                        .frame(width: 6, height: 6)
                    Text(codexWindowDateLabel(row))
                        .fontWeight(expanded ? .semibold : .regular)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if !expanded, split(for: row) == nil, let implied = row.ratio?.weeklyEstimate {
                        Text("≈\(formatRatioPercent(implied))% of 7d")
                            .foregroundStyle(.secondary)
                            .fixedSize()
                        chipDivider
                            .accessibilityHidden(true)
                    }
                    if let used = row.observed?.usedPercent {
                        Text("\(QuotaPercent.format(used)) used")
                    } else if let ratio = row.ratio {
                        Text("\(formatRatioPercent(ratio.peak5h))% peak")
                    }
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .frame(width: 9)
                }
                .font(.system(size: 11).monospacedDigit())
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(expanded ? [.isSelected] : [])
            .accessibilityHint(expanded ? "Collapse window details" : "Expand window details")
            if expanded {
                let outsideDisplayedWeek = chartSpan(for: row) == nil
                let rollover = split(for: row)
                if rollover != nil || row.ratio != nil || outsideDisplayedWeek {
                    VStack(alignment: .leading, spacing: 2) {
                        if let rollover {
                            splitPortion("Before weekly reset", rollover.before, startsAtReset: false)
                            splitPortion("After weekly reset", rollover.after, startsAtReset: true)
                        } else if let ratio = row.ratio {
                            Text("5h→7d · \(ratioDetailLabel(ratio))")
                        }
                        if outsideDisplayedWeek {
                            Text("Outside the displayed Codex week")
                                .foregroundStyle(Self.tertiary)
                        }
                    }
                    .font(.system(size: 11))
                    .padding(.leading, 12)
                    .padding(.bottom, 5)
                }
            }
        }
        .padding(.horizontal, 3)
        .background {
            if expanded {
                RoundedRectangle(cornerRadius: 4).fill(Self.codexBandColor.opacity(0.12))
            }
        }
    }

    private func split(for row: CodexAdvancedWindow) -> CodexWeeklyWindowSplit? {
        row.interval.flatMap { CodexWeeklyWindowSplit.resolve(short: $0, weeks: codexWeeks) }
    }

    private func splitPortion(
        _ title: String, _ portion: CodexWeeklyWindowSplit.Portion, startsAtReset: Bool
    ) -> some View {
        let duration = Duration.seconds(max(60, portion.interval.duration.rounded()))
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 2))
        let timing = "\(title) · \(portion.interval.duration < 60 ? "<1 min" : duration)"
        guard fiveHourWeeklyRatioTrackingEnabled else { return Text(timing) }
        if portion.interval.start >= Date() { return Text(timing) }
        let samples = portion.week.map(codexWeeklySamples) ?? []
        let weekly = portion.week == nil ? "Weekly readings unavailable" : "Weekly change unavailable"
        let detail = portion.weeklyChange(in: samples, asOf: Date(), startsAtReset: startsAtReset)
            .map { "Observed +\(formatRatioPercent($0)) pp weekly" } ?? weekly
        return Text("\(timing) · \(detail)")
    }

    private func toggleCodexWindow(_ row: CodexAdvancedWindow) {
        if selectedCodexWindowID == row.id {
            selectedCodexWindowID = nil
            return
        }
        selectedCodexWindowID = row.id
        if showsAdvancedLayer(.codexWindows), let span = chartSpan(for: row),
           clippedToDomain(span) == nil {
            resetZoom()
        }
    }

    private func codexWindowDateLabel(_ row: CodexAdvancedWindow) -> String {
        if let interval = row.interval {
            return "\(ratioWhenLabel(interval.start)) – \(ratioWhenLabel(interval.end))"
        }
        guard let ratio = row.ratio else { return "—" }
        return "Closed \(ratioWhenLabel(ratio.closedAt))"
    }

    private func ratioWhenLabel(_ date: Date) -> String {
        "\(date.formatted(.dateTime.day().month(.abbreviated))) \(date.formatted(.dateTime.hour().minute()))"
    }

    private func ratioDetailLabel(_ record: CodexFiveHourWeeklyRatioRecord) -> String {
        if let implied = record.weeklyEstimate, let delta = record.weeklyDelta {
            let peak = formatRatioPercent(record.peak5h)
            let deltaText = formatSignedRatioPercent(delta)
            let impliedText = formatRatioPercent(implied)
            return "peak \(peak)% · Δ7d \(deltaText)% · ≈\(impliedText)% of 7d"
        }
        let reason: String
        switch record.incompleteReason {
        case .weeklyResetMidPeriod: reason = "7d reset mid-period"
        case .peakZero: reason = "peak 0%"
        case .missingUsage: reason = "missing usage"
        case .missingWeeklyBaseline: reason = "no weekly reading before the window"
        case .missingWeeklyEnd: reason = "no reliable weekly reading near the end"
        case .noMeasurableWeeklyChange: reason = "no measurable weekly change"
        case .none: reason = "not enough weekly data for an estimate"
        }
        return "Weekly estimate unavailable · \(reason)"
    }

    private func formatRatioPercent(_ value: Double) -> String {
        String(format: "%g", (value * 10).rounded() / 10)
    }

    private func formatSignedRatioPercent(_ value: Double) -> String {
        let body = formatRatioPercent(abs(value))
        if value > 0 { return "+\(body)" }
        if value < 0 { return "−\(body)" }
        return body
    }

    /// Mini bar for the burn chips: same 16% corridor fill as the plot, with a 3-block band.
    private func burnSwatch(over: Bool) -> some View {
        Canvas { context, size in
            let ink = over ? Self.overFill : Self.underFill
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ink.opacity(0.16)))
            // Band thickness matches the exact-pace dashes (1.5pt).
            let bandH: CGFloat = 1.5
            let bandY = over ? size.height - bandH : 0
            // Three blocks: short left, long centre, short right (proportions from the burn drawings).
            for (x0, x1) in [(0.0, 0.083), (0.29, 0.708), (0.917, 1.0)] {
                let rect = CGRect(
                    x: size.width * x0,
                    y: bandY,
                    width: size.width * (x1 - x0),
                    height: bandH
                )
                context.fill(Path(rect), with: .color(ink))
            }
        }
        .frame(width: 12, height: 8)
        .clipShape(RoundedRectangle(cornerRadius: 1))
    }

    /// Hairline between chips inside a group; short (inset from the group edges) like toolbar separators.
    private var chipDivider: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.35))
            .frame(width: 1, height: 10)
    }

    /// Shared container so related chips read as one control.
    private func chipGroup<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 0) {
            content()
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5)
                )
        )
    }

    private func legendChip<Swatch: View>(
        _ layer: PaceHistoryChartLayer,
        title: String,
        titleVisibility: ChipTitleVisibility = .always,
        @ViewBuilder swatch: () -> Swatch
    ) -> some View {
        familyCorridorChip(
            title: title,
            isOn: visibleLayers.contains(layer),
            titleVisibility: titleVisibility,
            toggle: { toggleLayer(layer) },
            swatch: swatch
        )
    }

    private func familyCorridorChip<Swatch: View>(
        title: String,
        isOn: Bool,
        titleVisibility: ChipTitleVisibility = .always,
        toggle: @escaping () -> Void,
        @ViewBuilder swatch: () -> Swatch
    ) -> some View {
        let expanded: Bool = {
            switch titleVisibility {
            case .always: return true
            case .never: return false
            case .onHover: return hoveredLegendChip == title
            }
        }()
        return Button(action: toggle) {
            HStack(spacing: expanded ? 5 : 0) {
                swatch()
                Text(title)
                    .strikethrough(!isOn)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .opacity(expanded ? 1 : 0)
                    // Collapse with width 0; when open, omit width so the label hugs
                    // its text (SwiftUI maxWidth expands to the ceiling; CSS max-width does not).
                    .frame(width: expanded ? nil : 0, alignment: .leading)
                    .clipped()
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .opacity(isOn ? 1 : 0.38)
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "Shown" : "Hidden")
        .onHover { hovering in
            guard titleVisibility == .onHover else { return }
            withAnimation(.easeInOut(duration: 0.16)) {
                if hovering {
                    hoveredLegendChip = title
                } else if hoveredLegendChip == title {
                    hoveredLegendChip = nil
                }
            }
        }
    }

    // MARK: - Discrepancy strip

    private var discrepancyStrip: some View {
        Group {
            if let cluster = selectedCluster {
                discrepancyStripBody(cluster: cluster, index: selectedClusterIndex)
            } else {
                Text("No discrepancies")
                    .foregroundStyle(Self.tertiary)
                    .padding(.vertical, 4)
            }
        }
    }

    @ViewBuilder
    private func discrepancyStripBody(
        cluster: CursorDiscrepancyCluster,
        index: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                stripBodyOpen.toggle()
                if !stripBodyOpen { selectedDiscrepancyEventID = nil }
            } label: {
                HStack(spacing: 6) {
                    Text("\(cluster.events.count)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(Self.discColor.opacity(0.18))
                        )
                    (
                        Text("Discrepancies").fontWeight(.semibold)
                            + Text(" · \(clusterPeriodRangeLabel(cluster))")
                    )
                    .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(
                        "\(Int(cluster.elapsedLo.rounded()))–\(Int(cluster.elapsedHi.rounded()))% elapsed"
                    )
                    .foregroundStyle(Self.tertiary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(stripBodyOpen ? 90 : 0))
                        .foregroundStyle(Self.tertiary)
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Discrepancy cluster details")

            if stripBodyOpen {
                HStack(spacing: 8) {
                    Button("←") { stepCluster(by: -1) }
                        .buttonStyle(.plain)
                    Text("Cluster \(index + 1) of \(discrepancyClusters.count)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Button("→") { stepCluster(by: 1) }
                        .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    Text(kindMixLabel(for: cluster))
                        .font(.system(size: 11))
                        .foregroundStyle(Self.tertiary)
                }
                .padding(.top, 6)

                advancedHistoryList(count: cluster.events.count) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(cluster.events.enumerated()), id: \.element.id) { offset, event in
                            if offset > 0 {
                                Divider().opacity(0.35)
                            }
                            discrepancyEventRow(event)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .id(cluster.id)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func discrepancyEventRow(_ event: CursorDiscrepancyEvent) -> some View {
        let selected = selectedDiscrepancyEventID == event.id
        return Button {
            toggleDiscrepancyEvent(event)
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(meterDotColor(event.meter))
                    .frame(width: 6, height: 6)
                Text("\(kindLabel(event.kind)) · \(meterLabel(event.meter))")
                    .fontWeight(selected ? .semibold : .regular)
                    .lineLimit(1)
                Text(event.displayModelLabel)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(discEventTimeLabel(event.timestamp))
                    .foregroundStyle(selected ? Self.discColor : Self.tertiary)
                    .monospacedDigit()
            }
            .font(.system(size: 11))
            .padding(.horizontal, 3)
            .padding(.vertical, 4)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 4).fill(Self.discColor.opacity(0.13))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityHint(selected ? "Clear highlight" : "Highlight this time on the chart")
    }

    private func toggleDiscrepancyEvent(_ event: CursorDiscrepancyEvent) {
        hoverElapsed = nil
        if selectedDiscrepancyEventID == event.id {
            selectedDiscrepancyEventID = nil
            return
        }
        selectedDiscrepancyEventID = event.id
        if showsAdvancedLayer(.disc), let elapsed = elapsed(for: event),
           !xDomain.contains(elapsed) {
            resetZoom()
        }
    }

    /// Never indexes an empty cluster list — 0.23.0 crashed Advanced on `discrepancyClusters[0]`.
    private var selectedCluster: CursorDiscrepancyCluster? {
        if let id = resolvedSelectedClusterID,
           let match = discrepancyClusters.first(where: { $0.id == id }) {
            return match
        }
        return discrepancyClusters.last
    }

    private var selectedClusterIndex: Int {
        guard let selected = selectedCluster else { return 0 }
        return discrepancyClusters.firstIndex(where: { $0.id == selected.id }) ?? 0
    }

    private var resolvedSelectedClusterID: String? {
        if let selectedClusterID,
           discrepancyClusters.contains(where: { $0.id == selectedClusterID }) {
            return selectedClusterID
        }
        return discrepancyClusters.last?.id
    }

    private func paintedDiscSpan(for cluster: CursorDiscrepancyCluster) -> (lo: Double, hi: Double) {
        let lo = cluster.elapsedLo
        let hi = max(cluster.elapsedHi, lo + discMinElapsedSpan)
        return (lo, min(hi, 100))
    }

    private func elapsed(for event: CursorDiscrepancyEvent) -> Double? {
        guard let cursorPeriod else { return nil }
        return CursorDiscrepancyElapsed.percent(at: event.timestamp,
            periodStart: cursorPeriod.lowerBound, periodEnd: cursorPeriod.upperBound)
    }

    private func chartSpan(for row: CodexAdvancedWindow) -> (lo: Double, hi: Double)? {
        guard let week = displayedCodexWeek, let interval = row.interval else { return nil }
        return CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
            start: interval.start, end: interval.end, periodStart: week.start, periodEnd: week.end
        )
    }

    private func clippedToDomain(_ span: (lo: Double, hi: Double)) -> (lo: Double, hi: Double)? {
        let lo = max(span.lo, xDomain.lowerBound)
        let hi = min(span.hi, xDomain.upperBound)
        return lo < hi ? (lo, hi) : nil
    }

    private var weeklySeriesVisible: Bool {
        displayedCodexWeek.map { plottedMeterIds.contains(.codex($0.windowID)) } ?? false
    }

    private func setAdvancedOpen(_ open: Bool) {
        hoverElapsed = nil
        advancedOpen = open
        if !open {
            previousCodexSamples = nil
            selectedHistoryMeter = nil
            selectedHistoryPeriod = nil
            archivedQuotaSamples = []
            stripBodyOpen = false
            selectedCodexWindowID = nil
            selectedDiscrepancyEventID = nil
            selectedQuotaResetID = nil
            selectedClusterID = nil
        }
    }

    private var quotaResetsList: some View {
        Group {
            if midWindowQuotaResets.isEmpty {
                Text("No mid-window quota resets")
                    .foregroundStyle(Self.tertiary)
                    .padding(.vertical, 4)
            } else {
                ScrollViewReader { proxy in
                    advancedHistoryList(count: midWindowQuotaResets.count) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(midWindowQuotaResets) { event in
                                quotaResetRow(event)
                                    .id(event.id)
                            }
                        }
                    }
                    .task(id: selectedQuotaResetID) {
                        guard let id = selectedQuotaResetID else { return }
                        await Task.yield()
                        if !Task.isCancelled { proxy.scrollTo(id) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func quotaResetRow(_ event: MidWindowQuotaResetEvent) -> some View {
        let selected = selectedQuotaResetID == event.id
        return Button {
            toggleQuotaReset(event)
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(Self.quotaResetColor.opacity(selected ? 0.9 : 0.55))
                    .frame(width: 6, height: 6)
                Text(quotaResetDateLabel(event))
                    .fontWeight(selected ? .semibold : .regular)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(quotaResetSummary(event))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(selected ? Self.quotaResetColor.opacity(0.12) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(quotaResetDateLabel(event)). \(quotaResetSummary(event))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func toggleQuotaReset(_ event: MidWindowQuotaResetEvent) {
        if selectedQuotaResetID == event.id {
            selectedQuotaResetID = nil
        } else {
            selectedQuotaResetID = event.id
            selectedCodexWindowID = nil
            selectedDiscrepancyEventID = nil
            selectedClusterID = nil
            if !showsAdvancedLayer(.quotaResets) {
                toggleLayer(.quotaResets)
            }
        }
    }

    private func quotaResetDateLabel(_ event: MidWindowQuotaResetEvent) -> String {
        event.afterTimestamp.formatted(
            .dateTime.month(.abbreviated).day().hour().minute()
        )
    }

    private func quotaResetSummary(_ event: MidWindowQuotaResetEvent) -> String {
        let meter = endLabel(for: event.meterId)
        let before = String(format: "%.1f", event.beforeUsedPct)
        let after = String(format: "%.1f", event.afterUsedPct)
        return "\(meter) \(before)→\(after)%"
    }

    private func selectCluster(atElapsed elapsed: Double) {
        guard let cluster = hoverDiscCluster(at: elapsed) else { return }
        hoverElapsed = nil
        selectedClusterID = cluster.id
        selectedCodexWindowID = nil
        selectedDiscrepancyEventID = nil
        advancedTab = .discrepancies
        advancedOpen = true
        stripBodyOpen = true
    }

    /// Cluster under the cursor when the Discrepancies layer is visible.
    private func hoverDiscCluster(at elapsed: Double) -> CursorDiscrepancyCluster? {
        guard showsAdvancedLayer(.disc) else { return nil }
        let pad = 0.4
        return discrepancyClusters.first(where: {
            let span = paintedDiscSpan(for: $0)
            return elapsed >= span.lo - pad && elapsed <= span.hi + pad
        })
    }

    private func stepCluster(by delta: Int) {
        guard !discrepancyClusters.isEmpty else { return }
        let next = (selectedClusterIndex + delta + discrepancyClusters.count) % discrepancyClusters.count
        selectedClusterID = discrepancyClusters[next].id
        selectedDiscrepancyEventID = nil
        stripBodyOpen = true
    }

    /// First→last event clock span for the strip title (no "this period" / density labels).
    private func clusterPeriodRangeLabel(_ cluster: CursorDiscrepancyCluster) -> String {
        guard let first = cluster.events.map(\.timestamp).min(),
              let last = cluster.events.map(\.timestamp).max() else {
            return "—"
        }
        let firstDay = first.formatted(.dateTime.month(.abbreviated).day())
        let lastDay = last.formatted(.dateTime.month(.abbreviated).day())
        let firstTime = first.formatted(.dateTime.hour().minute())
        let lastTime = last.formatted(.dateTime.hour().minute())
        if Calendar.current.isDate(first, inSameDayAs: last) {
            if firstTime == lastTime {
                return "\(firstDay) \(firstTime)"
            }
            return "\(firstDay) \(firstTime)–\(lastTime)"
        }
        return "\(firstDay) \(firstTime) – \(lastDay) \(lastTime)"
    }

    private func discEventTimeLabel(_ date: Date) -> String {
        let day = date.formatted(.dateTime.month(.abbreviated).day())
        let time = date.formatted(.dateTime.hour().minute())
        return "\(day) \(time)"
    }

    private func kindLabel(_ kind: CursorDiscrepancyEvent.Kind) -> String {
        switch kind {
        case .unbilledActivity: return "Unbilled"
        case .unattributedQuotaChange: return "Unattributed"
        }
    }

    private func meterLabel(_ meter: CursorMeterClassification) -> String {
        switch meter {
        case .cursorModels: return "Cursor Models"
        case .otherModels: return "Other Models"
        }
    }

    private func meterDotColor(_ meter: CursorMeterClassification) -> Color {
        switch meter {
        case .cursorModels: return Self.cursorColor
        case .otherModels: return Self.otherColor
        }
    }

    private func kindMixLabel(for cluster: CursorDiscrepancyCluster) -> String {
        var counts: [CursorDiscrepancyEvent.Kind: Int] = [:]
        for event in cluster.events {
            counts[event.kind, default: 0] += 1
        }
        return CursorDiscrepancyEvent.Kind.allCases.compactMap { kind in
            guard let n = counts[kind], n > 0 else { return nil }
            return "\(n) \(kindLabel(kind))"
        }.joined(separator: " · ")
    }

    private static let advancedHistoryMaxHeight: CGFloat = 120
    private static let advancedHistoryRowHeight: CGFloat = 26

    @ViewBuilder
    private func advancedHistoryList<Rows: View>(
        count: Int,
        @ViewBuilder rows: () -> Rows
    ) -> some View {
        if CGFloat(count) * Self.advancedHistoryRowHeight > Self.advancedHistoryMaxHeight {
            // A fixed height keeps the nested scroll view visible inside the menu panel.
            if #available(macOS 15, *) {
                ScrollView { rows() }
                    .defaultScrollAnchor(.bottom, for: .initialOffset)
                    .frame(height: Self.advancedHistoryMaxHeight)
            } else {
                ScrollView { rows() }
                    .defaultScrollAnchor(.bottom)
                    .frame(height: Self.advancedHistoryMaxHeight)
            }
        } else {
            rows()
        }
    }

    // MARK: - Data

    private var plottedMeterIds: [PaceHistoryMeterId] {
        var ids: [PaceHistoryMeterId] = [.cursor, .grok]
        let selected = selectedHistoryPeriod == nil ? nil : selectedHistoryMeter
        if showOtherModels || selected == .other { ids.insert(.other, at: 1) }
        ids += plottedSeries.keys.filter { if case .codex = $0 { return true }; return false }.sorted { $0.rawValue < $1.rawValue }
        return ids.filter { !(plottedSeries[$0] ?? []).isEmpty && ($0 == selected || seriesFilter.isVisible($0)) }
    }

    private var cursorOverBoundary: [PaceHistoryChartPoint] {
        PaceHistoryChartModel.overBoundary(thresholds: cursorThresholds)
    }

    private var cursorUnderBoundary: [PaceHistoryChartPoint] {
        PaceHistoryChartModel.underBoundary(thresholds: cursorThresholds)
    }

    private var grokOverBoundary: [PaceHistoryChartPoint] {
        PaceHistoryChartModel.overBoundary(thresholds: grokThresholds)
    }

    private var grokUnderBoundary: [PaceHistoryChartPoint] {
        PaceHistoryChartModel.underBoundary(thresholds: grokThresholds)
    }

    private var evenDiagonal: [PaceHistoryChartPoint] {
        PaceHistoryChartModel.evenPaceDiagonal()
    }

    private var visibleCorridorFamilies: [PaceAlertFamily] {
        var families: [PaceAlertFamily] = []
        if showCursorCorridor { families.append(.cursor) }
        if showGrokCorridor { families.append(.grok) }
        return families
    }

    private func thresholds(for family: PaceAlertFamily) -> PaceAlertThresholds {
        family == .grok ? grokThresholds : cursorThresholds
    }

    private func familyShortName(_ family: PaceAlertFamily) -> String {
        family == .grok ? "Grok" : "Cursor"
    }

    private struct SeriesPoint: Identifiable {
        var id: String { "\(meterId.rawValue)-\(index)" }
        var index: Int
        var meterId: PaceHistoryMeterId
        var elapsedPct: Double
        var usedPct: Double
        var marked = false
    }

    private func isCompact(_ meter: PaceHistoryMeterId) -> Bool {
        guard meter == selectedHistoryMeter, let start = selectedHistoryPeriod else { return false }
        return quotaHistory?.archivedPeriods(for: meter, accountID: codexHistoryAccountID)
            .first { $0.start == start }?.fullResolution == false
    }

    /// Overview LTTB / zoom collinear-thin samples that the quota `LineMark` draws.
    private func seriesLineSamples(for meterId: PaceHistoryMeterId) -> [PaceHistorySample] {
        let samples = plottedSeries[meterId] ?? []
        // Zoom keeps one outside-domain context sample on each side for edge
        // slope; Charts still clips drawing to the plot box.
        if PaceHistoryChartZoom.isZoomed(xDomain) {
            return PaceHistoryChartDownsample.zoomSamples(samples: samples, domain: xDomain)
        }
        return PaceHistoryChartDownsample.downsample(
            samples: samples, domain: xDomain, yResolution: 0
        )
    }

    private func downsampledSeriesPoints(for meterId: PaceHistoryMeterId) -> [SeriesPoint] {
        seriesLineSamples(for: meterId).enumerated().map { index, sample in
            SeriesPoint(
                index: index,
                meterId: meterId,
                elapsedPct: sample.elapsedPct,
                usedPct: sample.usedPct
            )
        }
    }

    /// Target discs for saved readings. Overview marks the drawn (downsampled) line
    /// vertices so discs sit on the stroke. Zoom still candidates the full series
    /// (plateau points the zoomed line thins) with ~5pt spacing — marking every
    /// stored sample hung Charts on dense brush-select. Local extrema stay marked.
    private func readingMarkPoints(for meterId: PaceHistoryMeterId) -> [SeriesPoint] {
        let samples = plottedSeries[meterId] ?? []
        let zoomed = PaceHistoryChartZoom.isZoomed(xDomain)
        let source = zoomed ? samples : seriesLineSamples(for: meterId)
        let markerSpacing = PaceHistoryChartModel.readingMarkSpacing(
            domain: xDomain,
            plotWidth: Double(plotW)
        )
        let markableXs = PaceHistoryChartModel.markableElapsedPercents(
            points: source.map { (elapsed: $0.elapsedPct, used: $0.usedPct) },
            domain: xDomain,
            spacing: markerSpacing,
            includeExtrema: true
        )
        return source.enumerated().compactMap { index, sample in
            guard markableXs.contains(sample.elapsedPct) else { return nil }
            return SeriesPoint(
                index: index,
                meterId: meterId,
                elapsedPct: sample.elapsedPct,
                usedPct: sample.usedPct,
                marked: true
            )
        }
    }

    private var seriesEndPoints: [SeriesPoint] {
        plottedMeterIds.compactMap { meterId in
            guard let last = plottedSeries[meterId]?.last, xDomain.contains(last.elapsedPct) else { return nil }
            return SeriesPoint(
                index: 0,
                meterId: meterId,
                elapsedPct: last.elapsedPct,
                usedPct: last.usedPct
            )
        }
    }

    private func color(for meterId: PaceHistoryMeterId) -> Color {
        switch meterId {
        case .cursor: return Self.cursorColor
        case .other: return Self.otherColor
        case .grok: return Self.grokColor
        case .codex: return Color(nsColor: nsColor(for: meterId))
        }
    }

    private struct HoverReading: Identifiable {
        let id: PaceHistoryMeterId
        let reading: PaceHistoryReadingPresentation.Reading
        let pointerElapsed: Double
        let compact: Bool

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
            return compact
        }

    }

    private var hoverReadings: [HoverReading] {
        guard let hoverElapsed else { return [] }
        let snap = (xDomain.upperBound - xDomain.lowerBound) * 1.5 / Double(plotW)
        let series = plottedSeries
        return plottedMeterIds.compactMap { id in
            let compact = isCompact(id)
            guard let reading = PaceHistoryReadingPresentation.reading(
                series[id] ?? [], at: hoverElapsed, snap: snap
            ) else { return nil }
            return HoverReading(id: id, reading: reading, pointerElapsed: hoverElapsed, compact: compact)
        }
    }

    // MARK: - Axis / tip chrome

    /// Outer plot edge is the solid axis rect — skip dashed grid on Y 0 / 100.
    private func isPlotPerimeterTick(_ n: Double) -> Bool {
        abs(n) < 0.5 || abs(n - 100) < 0.5
    }

    /// Skip dashed X grid on the current domain ends.
    private func isXPerimeterTick(_ n: Double) -> Bool {
        abs(n - xDomain.lowerBound) < 0.5 || abs(n - xDomain.upperBound) < 0.5
    }

    @ViewBuilder
    private func xTickLabel(_ n: Double) -> some View {
        if abs(n - 83.5) < 0.5 {
            // Title strip: sits in the gap between the "75%" label and the
            // right-aligned "100%" — tune .offset(x:) to slide it.
            Text("Elapsed")
                .font(.system(size: 9))
                .foregroundStyle(Self.tertiary)
                .offset(x: -5)
        } else if abs(n - 87.5) < 0.5 {
            // "100%" rides the label line between 75 and the right edge.
            // Centered on the 87.5 tick by default; +38 slides it right so the
            // text ends ~3pt short of the right spine — tune this offset to move it.
            Text("100%")
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.tertiary)
                .offset(x: 20)
        } else if abs(n) >= 0.5 {
            // 0 has no x label — the y-axis 0 marks that corner.
            Text(tickText(n))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.tertiary)
        }
    }

    @ViewBuilder
    private func yTickLabel(_ n: Double) -> some View {
        if abs(n - 87.5) < 0.5 {
            // Title strip: the rotated text gets an exact 11×30 layout box, so
            // Charts anchors the visible column — left edge on the spine,
            // vertically centered on the 87.5 tick (midway 100↔75).
            Text("Used")
                .font(.system(size: 9))
                .foregroundStyle(Self.tertiary)
                .fixedSize()
                .rotationEffect(.degrees(90))
                .frame(width: 11, height: 30)
                // +12pt: the y numbers carry .padding(.top, 16), which shifts their
                // visible text 8pt below their ticks — nudge lower than that midpoint.
                .offset(x: 0, y: 8)
        } else {
            // Corner "0" stays bare — the % only reads on the inner ticks.
            Text(abs(n) < 0.5 ? "0" : tickText(n))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.tertiary)
                // Soft halo so ticks stay readable over corridor fills.
                .shadow(color: Color(nsColor: .windowBackgroundColor).opacity(0.55), radius: 0.75)
                .padding(.leading, 0)
                .padding(.top, 16)
        }
    }

    private func tickText(_ n: Double) -> String {
        String(Int(n.rounded())) + "%"
    }

    /// Proto tip: Elapsed line → when readings → per-series rows → disc (if any) → over / under.
    private func tipView(elapsed: Double) -> some View {
        let t = elapsed / 100
        let values = hoverReadings
        let readings = tipWhenReadings(atElapsed: elapsed, meterIDs: values.map(\.id))
        let discCluster = hoverDiscCluster(at: elapsed)
        let families = visibleCorridorFamilies
        let showBands = visibleLayers.contains(.over) || visibleLayers.contains(.under)

        return VStack(alignment: .leading, spacing: 0) {
            // Elapsed leads the tip on its own first line.
            Text("Elapsed \(Int(elapsed.rounded()))%")
                .foregroundStyle(.secondary.opacity(0.85))
                .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(readings.enumerated()), id: \.offset) { _, reading in
                    Text(formatWhenReading(reading))
                }
            }
            .foregroundStyle(.secondary)
            .padding(.bottom, 4)

            ForEach(values) { row in
                let usage = String(format: row.approximate ? "%.1f%%" : "%.2f%%", row.used)
                HStack(spacing: 6) {
                    if visibleLayers.contains(.icons) { tipAvatar(row.id) }
                    Text(shortName(row.id))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.approximate ? "\(usage)* used" : "\(usage) used")
                        .monospacedDigit()
                        .fixedSize()
                        .accessibilityLabel(row.approximate ? "\(usage) used, estimated" : "\(usage) used")
                }
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            }

            if let discCluster {
                tipDiscSection(discCluster, atElapsed: elapsed)
            }

            if showBands, !families.isEmpty {
                // Divider between the used list and the corridor bands.
                Rectangle()
                    .fill(Color.secondary.opacity(0.35))
                    .frame(height: 1)
                    .padding(.top, 6)
                    .padding(.bottom, 4)

                tipCorridorBandRows(elapsedFraction: t, families: families)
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
        .modifier(HoverTipSurface())
        .allowsHitTesting(false)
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
        // Prefer Cursor billing window — discrepancy meters live there.
        tipWhenReadings(atElapsed: elapsed)
            .first(where: { $0.family == nil || $0.family == .cursor })?
            .at
            ?? tipWhenReadings(atElapsed: elapsed).first?.at
    }

    /// Strip-style row, compressed for the tip: `unbilled · other claude-4.5-sonnet 09:18`.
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

    @ViewBuilder
    private func tipCorridorBandRows(
        elapsedFraction t: Double,
        families: [PaceAlertFamily]
    ) -> some View {
        ForEach(families, id: \.self) { family in
            tipCorridorBandRows(
                elapsedFraction: t,
                family: family,
                labelPrefix: families.count > 1 ? "\(familyShortName(family)) " : ""
            )
        }
    }

    @ViewBuilder
    private func tipCorridorBandRows(
        elapsedFraction t: Double,
        family: PaceAlertFamily,
        labelPrefix: String
    ) -> some View {
        let th = thresholds(for: family)
        if visibleLayers.contains(.over) {
            tipBandRow(
                label: "\(labelPrefix)Over ≥",
                value: String(
                    format: "%.2f%% used",
                    clampPct(PaceAlertBands.overUsed(atElapsed: t, thresholds: th) * 100)
                )
            )
        }
        if visibleLayers.contains(.under) {
            if t >= th.underAfterPct / 100 - 1e-9 {
                tipBandRow(
                    label: "\(labelPrefix)Under ≤",
                    value: String(
                        format: "%.2f%% used",
                        clampPct(PaceAlertBands.underUsed(atElapsed: t, thresholds: th) * 100)
                    )
                )
            } else {
                tipBandRow(label: "\(labelPrefix)Under", value: "n/a yet")
            }
        }
    }

    private func tipBandRow(label: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private func tipAvatar(_ id: PaceHistoryMeterId) -> some View {
        Image(nsImage: BarIcon.tintedAvatar(avatar(for: id), ink: nsColor(for: id), pointSize: 12))
            .frame(width: 12, height: 12)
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
        case .codex(let id):
            return id.hasSuffix(".primary")
                ? NSColor(calibratedRed: 0x14 / 255, green: 0xb8 / 255, blue: 0xa6 / 255, alpha: 1)
                : NSColor(calibratedRed: 0x38 / 255, green: 0xbd / 255, blue: 0xf8 / 255, alpha: 1)
        }
    }

    private func endLabel(for id: PaceHistoryMeterId) -> String {
        switch id {
        case .cursor: return PaceHistorySeriesColor.models.endLabel
        case .other: return PaceHistorySeriesColor.other.endLabel
        case .grok: return PaceHistorySeriesColor.grok.endLabel
        case .codex: return seriesNames[id] ?? "Codex"
        }
    }

    /// Plot-proximity stagger for end Icons/Labels (tip dots stay on true data).
    private var endAnnotationOffsetsY: [PaceHistoryMeterId: CGFloat] {
        guard visibleLayers.contains(.icons) || visibleLayers.contains(.names) else { return [:] }
        let ends = seriesEndPoints.map {
            PaceHistoryEndAnnotationLayout.End(
                id: $0.meterId,
                elapsedPct: $0.elapsedPct,
                usedPct: $0.usedPct
            )
        }
        let raw = PaceHistoryEndAnnotationLayout.offsetsY(
            ends: ends,
            plotWidth: Double(plotW),
            plotHeight: Double(plotH),
            xDomain: xDomain
        )
        return Dictionary(uniqueKeysWithValues: raw.map { ($0.key, CGFloat($0.value)) })
    }

    private func tipWhenReadings(atElapsed elapsed: Double, meterIDs: [PaceHistoryMeterId]? = nil) -> [PaceHistoryTipPresentation.WhenReading] {
        var anchors: [PaceHistoryTipPresentation.BillingFamily: PaceHistoryTipPresentation.PeriodAnchor] = [:]
        for id in plottedMeterIds {
            let family = PaceHistoryTipPresentation.billingFamily(for: id)
            guard anchors[family] == nil,
                  let anchor = PaceHistoryTipPresentation.periodAnchor(from: plottedSeries[id] ?? []) else {
                continue
            }
            anchors[family] = anchor
        }
        return PaceHistoryTipPresentation.whenReadings(
            elapsedPct: elapsed,
            visibleMeterIds: meterIDs ?? hoverReadings.map(\.id),
            anchorsByFamily: anchors
        )
    }

    private func formatWhenReading(_ reading: PaceHistoryTipPresentation.WhenReading) -> String {
        // Compact: "26 Oct 14:32" — date and clock time joined by a space (locale formats each part).
        let day = reading.at.formatted(.dateTime.month(.abbreviated).day())
        let time = reading.at.formatted(.dateTime.hour().minute())
        let date = "\(day) \(time)"
        let ago = PaceHistoryTipPresentation.relativeAgo(from: reading.at, to: Date())
        let body = "\(date) · \(ago)"
        if let family = reading.family {
            if case .codex(let id) = family { return "\(seriesNames[.codex(id)] ?? "Codex") \(body)" }
            return "\(family.tipPrefix) \(body)"
        }
        return body
    }

    private func clampPct(_ value: Double) -> Double {
        min(max(value, 0), 100)
    }

    private func shortName(_ id: PaceHistoryMeterId) -> String {
        switch id {
        case .cursor: return "Cursor"
        case .other: return "Other"
        case .grok: return "Grok"
        case .codex: return seriesNames[id] ?? "Codex"
        }
    }

    /// Pins the tip's near edge `gap` pt from the hover guide. Anchored by padding from
    /// the chart edge instead of a hard-coded width, so the gap is the same on both halves
    /// whatever the tip's real width (with or without the discrepancy section).
    private func placedTipView(in size: CGSize, plotOrigin: CGFloat, elapsed: Double) -> some View {
        let gap: CGFloat = 38
        let span = max(xDomain.upperBound - xDomain.lowerBound, 1e-9)
        let frac = (elapsed - xDomain.lowerBound) / span
        let guide = plotOrigin + CGFloat(frac) * plotW
        let mid = (xDomain.lowerBound + xDomain.upperBound) / 2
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
}

/// Hover tip chrome: clear Liquid Glass on macOS 26+, window-colour tint before that (deployment target is 14).
private struct HoverTipSurface: ViewModifier {
    private static let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)

    func body(content: Content) -> some View {
        // `glassEffect` only exists in the macOS 26 SDK (Swift 6.2+); CI builds with Xcode 16.4.
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content.glassEffect(.clear, in: Self.shape)
        } else {
            tinted(content)
        }
        #else
        tinted(content)
        #endif
    }

    private func tinted(_ content: Content) -> some View {
        content
            .background(
                Self.shape
                    .fill(.regularMaterial.opacity(0.75))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            )
            .overlay(
                Self.shape
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
            )
    }
}

#if PANEL_PREVIEW
// Canvas preview for the chart alone. Only compiled into the design-preview
// target (production never defines PANEL_PREVIEW). Use the QuotAIPanelPreview
// scheme to render it.
#Preview("Pace history chart") {
    let start = Date.now.addingTimeInterval(-25 * 24 * 3600)
    let span = 30 * 24 * 3600.0
    let cursor = (0..<12).map { step -> PaceHistorySample in
        let t = Double(step) / 11
        return PaceHistorySample(
            meterId: .cursor,
            usedPct: 72 * (0.2 + 0.8 * t),
            elapsedPct: t * 83,
            timestamp: start.addingTimeInterval(t * span * 0.83),
            periodStart: start
        )
    }
    let other = cursor.map { sample in
        PaceHistorySample(
            meterId: .other,
            usedPct: 45 * (0.2 + 0.8 * sample.elapsedPct / 83),
            elapsedPct: sample.elapsedPct,
            timestamp: sample.timestamp,
            periodStart: start
        )
    }
    let grok = cursor.map { sample in
        PaceHistorySample(
            meterId: .grok,
            usedPct: 104 * (0.2 + 0.8 * sample.elapsedPct / 83),
            elapsedPct: sample.elapsedPct,
            timestamp: sample.timestamp,
            periodStart: start
        )
    }
    PaceHistoryChart(
        cursorThresholds: .default,
        grokThresholds: .grokDefault,
        series: [.cursor: cursor, .other: other, .grok: grok],
        showOtherModels: true,
        xDomain: .constant(PaceHistoryChartZoom.fullDomain)
    )
    .padding()
    .frame(width: 470)
}
#endif
