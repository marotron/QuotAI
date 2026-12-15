import Charts
import SwiftUI
import QuotAICore

/// AppKit tracking-area hover tracker for the Rankings plot overlay.
///
/// SwiftUI `onContinuousHover` on the overlay rectangle proved fragile: the
/// state it sets (hover model, ⓘ visibility, badge expansion) rebuilds the
/// overlay and tears the tracking area down, firing `.ended` ~5 ms later and
/// clearing the hover it just reported (rc.7 traces: 215 of 218 hovers were a
/// single `active` immediately followed by `ended`). An `NSTrackingArea` on a
/// stable platform view does not rebuild with SwiftUI state, so move/exit
/// survive overlay changes. The view never accepts hits (`hitTest` returns
/// nil) — brush drags and taps stay on the SwiftUI rectangle above it.
private struct RankingsHoverTracker: NSViewRepresentable {
    var onMove: (CGPoint) -> Void
    var onExit: () -> Void

    func makeNSView(context: Context) -> RankingsHoverView {
        let view = RankingsHoverView()
        view.onMove = onMove
        view.onExit = onExit
        return view
    }

    func updateNSView(_ nsView: RankingsHoverView, context: Context) {
        nsView.onMove = onMove
        nsView.onExit = onExit
    }
}

private final class RankingsHoverView: NSView {
    var onMove: ((CGPoint) -> Void)?
    var onExit: (() -> Void)?
    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func mouseMoved(with event: NSEvent) {
        onMove?(convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        onExit?()
    }
}

/// Cursor card body: CursorBench score × cost/task scatter (cached / filtered fixture).
struct CursorBenchRankingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppearancePreferences.reduceTransparencyKey) private var reduceTransparency = false

    @AppStorage(CursorBenchFavoritesStore.storageKey) private var favoriteModelsRaw = ""
    @AppStorage(CursorBenchPreferences.maxCostPerTaskKey)
    private var maxCostPerTask = CursorBenchPreferences.defaultMaxCostPerTask
    @AppStorage(CursorBenchPreferences.modelCountKey)
    private var modelCount = CursorBenchPreferences.defaultModelCount
    @AppStorage(CursorBenchPreferences.refreshIntervalDaysKey)
    private var refreshIntervalDays = CursorBenchPreferences.defaultRefreshIntervalDays

    @State private var fixture: CursorBenchFixture?
    @State private var fullFixture: CursorBenchFixture?
    @State private var lastRefreshedAt: Date?
    /// Change summary from the last explicit (button) refresh; nil otherwise.
    @State private var refreshChanges: CursorBenchCatalogChanges?
    @State private var isRefreshingCatalog = false
    @State private var catalogLoadID: UUID?
    @State private var requestedRefresh: UUID?
    @State private var completedRefresh: UUID?
    @State private var loadFailed = false
    @State private var otherOnly = false
    @AppStorage(CursorBenchFamilyLegendStore.storageKey) private var familyLegendRaw = ""
    @State private var xDomain: ClosedRange<Double> = CursorBenchChartZoom.fullDomain
    @State private var focusedID: String?
    @State private var hoverID: String?
    @State private var hoverPoint: CGPoint?
    @State private var brush: BrushSelection?
    @State private var zoomBadgeHovered = false
    /// Pointer inside the badge approach zone — expands the ghost badge to the Reset button.
    @State private var zoomBadgeZoneHovered = false
    /// "Click a model…" hint under the chart; Dismiss hides it for the session and the
    /// chart's bottom-right ⓘ button (hover only) brings it back. Shown on every launch.
    @State private var showsDetailHint = true
    /// Continuous chart hover — sole driver of the ⓘ button's visibility. (A separate
    /// button-hover flag once stuck true and swallowed every tap; never reintroduce it.)
    @State private var isChartHovered = false
    /// Last chart tap, for double-click zoom-reset inside the SpatialTap handler.
    @State private var lastChartTapAt: Date?
    @State private var lastChartTapLocation: CGPoint = .zero
    @State private var expandedFavoriteID: String?
    @State private var isFavoritesListEditing = false
    @AppStorage(CursorBenchPreferences.showBestOverallKey) private var showBestOverall = true
    @AppStorage(CursorBenchPreferences.showFavouritesListKey) private var showFavouritesList = true
    @AppStorage(CursorBenchPreferences.showCursorModelDealsKey) private var showDealsSection = true

    /// Active Cursor picker deals (empty when detection is off); drives the
    /// Deals block and the green halo on matching chart points.
    var deals: [CursorModelDeal] = []
    /// Bright Deals button first click: outline + expand the Deals block here.
    var highlightDeals: Bool = false

    private let plotW: CGFloat = 440
    private var plotH: CGFloat { plotW / 2 }
    private let axisPadBottom: CGFloat = 22

    private static let tertiary = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
    private static var starPointSize: CGFloat { CursorBenchFavoriteRow.starPointSize }

    private var costCeiling: Double {
        CursorBenchPreferences.clampMaxCost(maxCostPerTask)
    }

    private var favoriteNames: Set<String> {
        Set(CursorBenchFavoritesStore.decode(favoriteModelsRaw).map(\.model))
    }

    private struct BrushSelection {
        var a: Double
        var b: Double
        var fullCost: Double
        var lo: Double { min(a, b) }
        var hi: Double { max(a, b) }
        var span: Double { hi - lo }
        var isValid: Bool {
            CursorBenchChartZoom.isValidSelection(span: span, fullCost: fullCost)
        }
    }

    private var chartBoxBorder: Color {
        colorScheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color(red: 0xd2 / 255, green: 0xd2 / 255, blue: 0xd7 / 255)
    }

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    var body: some View {
        let request = catalogRequest
        Group {
            if let fixture {
                rankingsContent(fixture)
            } else if loadFailed {
                emptyState
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .task(id: request) {
            await reloadCatalog(request)
        }
        .onChange(of: favoriteModelsRaw) { _, newValue in
            let encoded = CursorBenchFavoritesStore.encode(CursorBenchFavoritesStore.decode(newValue))
            if encoded != newValue {
                favoriteModelsRaw = encoded
            }
        }
        .onChange(of: costCeiling) { _, newCeiling in
            xDomain = CursorBenchChartZoom.fullDomain(fullCost: newCeiling)
            brush = nil
        }
    }

    private struct CatalogRequest: Equatable {
        let maxCostPerTask: Double
        let modelCount: Int
        let refreshIntervalDays: Int
        let explicitRefresh: UUID?
    }

    private var catalogRequest: CatalogRequest {
        CatalogRequest(
            maxCostPerTask: costCeiling,
            modelCount: CursorBenchPreferences.clampModelCount(modelCount),
            refreshIntervalDays: CursorBenchPreferences.clampRefreshIntervalDays(refreshIntervalDays),
            explicitRefresh: requestedRefresh
        )
    }

    private var emptyState: some View {
        Text("CursorBench list unavailable. Check network or run Scripts/fetch-cursorbench.py.")
            .font(.system(size: 10))
            .foregroundStyle(secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }

    private func rankingsContent(_ fixture: CursorBenchFixture) -> some View {
        let inScope = scopedModels(from: fixture)
        // Hide state: the family's models leave the chart entirely (no marks, no
        // hover, and the score domain recomputes from visible models only).
        let modes = familyModes
        let plotted = inScope.filter {
            modes[CursorBenchModelFamily.classify($0.model)] != .hide
        }
        let scores = plotted.map(\.score)
        let yDomain = CursorBenchChartZoom.scoreDomain(scores: scores)
        let xTicks = CursorBenchChartZoom.xAxisTickValues(domain: xDomain, fullCost: costCeiling)
        let yTicks = CursorBenchChartZoom.yAxisTickValues(domain: yDomain)
        let xMid = xTicks.isEmpty ? nil : xTicks[xTicks.count / 2]
        let yMid = yTicks.isEmpty ? nil : yTicks[yTicks.count / 2]
        let familiesPresent = Set(inScope.map { CursorBenchModelFamily.classify($0.model) })
        let detailModel = detailModel(from: fixture, plotted: plotted)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text("Models")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(secondaryText)
                Spacer(minLength: 8)
                rankingsMeta(fixture)
            }

            if let refreshChanges {
                refreshChangesStrip(refreshChanges)
            }

            HStack(spacing: 6) {
                legend(familiesPresent: familiesPresent)
                Spacer(minLength: 4)
                QuotaSubtleToggle(title: "Other only", isOn: otherOnly) {
                    otherOnly.toggle()
                    focusedID = nil
                    hoverID = nil
                    hoverPoint = nil
                }
            }

            chartBody(
                plotted: plotted,
                yDomain: yDomain,
                xTicks: xTicks,
                yTicks: yTicks,
                xMid: xMid,
                yMid: yMid
            )
            .frame(width: plotW, height: plotH + axisPadBottom, alignment: .top)
            .frame(maxWidth: .infinity)
            .geometryGroup()
            .transaction { $0.animation = nil }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("CursorBench score versus cost per task")

            detailStrip(detailModel)
            if let best = CursorBenchBestOverall.best(in: fullFixture ?? fixture) {
                CursorBenchBestReferenceRow(
                    model: best,
                    isExpanded: showBestOverall,
                    onToggle: { showBestOverall.toggle() }
                )
            }
            if !deals.isEmpty {
                CursorBenchDealsReferenceRow(
                    deals: deals,
                    scoreRanges: CursorModelDealMatcher.scoreRanges(
                        for: deals, in: (fullFixture ?? fixture).models
                    ),
                    isExpanded: showDealsSection,
                    isHighlighted: highlightDeals,
                    onToggle: { showDealsSection.toggle() }
                )
            }
            favoritesList(from: fixture)
        }
    }

    /// Benchmark name links to the original ranking; the rest follows the scatter scope.
    /// Trailing refresh button re-downloads the full list now; while a fetch is
    /// in flight it shows a spinner (the previous chart stays put on failure).
    private func rankingsMeta(_ fixture: CursorBenchFixture) -> some View {
        let refreshed = lastRefreshedAt.map {
            " · refreshed \(QuotaHistoryDateRange.format(start: $0, end: nil, includeToday: false))"
        } ?? ""
        return HStack(spacing: 4) {
            CursorBenchRankingLink.metaText(
                benchmark: fixture.benchmark,
                rest: " · as of \(fixture.asOf) · top \(fixture.models.count) · ≤\(CursorBenchChartZoom.moneyTickLabel(costCeiling))\(refreshed)",
                tint: Self.tertiary
            )
                .font(.system(size: 9))
                .foregroundStyle(Self.tertiary)
                .lineLimit(1)
            Button {
                requestedRefresh = UUID()
            } label: {
                if isRefreshingCatalog {
                    ProgressView()
                        .controlSize(.mini)
                        .frame(width: 12, height: 12)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Self.tertiary)
                        .frame(width: 12, height: 12)
                        .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .disabled(isRefreshingCatalog)
            .help(refreshHelpText)
            .accessibilityLabel("Refresh rankings now")
        }
    }

    /// Post-force-refresh summary vs the previous list (new / removed / changed
    /// names, capped). Session-only: any later non-forced reload clears it.
    private func refreshChangesStrip(_ changes: CursorBenchCatalogChanges) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Self.tertiary)
                .padding(.top, 1)
            Text("Refreshed · \(changes.summaryText)")
                .font(.system(size: 9))
                .foregroundStyle(secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                refreshChanges = nil
            } label: {
                Text("Dismiss")
                    .font(.system(size: 9))
                    .foregroundStyle(secondaryText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("Dismiss refresh summary")
            .accessibilityLabel("Dismiss refresh summary")
        }
        .cursorBenchSubCard(minHeight: 0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rankings refreshed. \(changes.summaryText)")
    }

    private var refreshHelpText: String {
        guard let lastRefreshedAt else { return "Refresh rankings now" }
        let now = Date()
        let refreshed = QuotaHistoryDateRange.format(start: lastRefreshedAt, end: nil, now: now)
        var text = "Refreshed \(refreshed)"
        if let next = CursorBenchCatalogStore.nextFullRefreshAt(
            lastFullRefreshAt: lastRefreshedAt,
            intervalDays: refreshIntervalDays
        ) {
            text += " · next refresh \(QuotaHistoryDateRange.format(start: next, end: nil, now: now))"
        }
        return text + " · click to refresh now"
    }


    /// Models in the current cost window and billing scope, before family legend toggles.
    private func scopedModels(from fixture: CursorBenchFixture) -> [CursorBenchModel] {
        fixture.models.filter { model in
            model.costPerTask <= costCeiling
                && model.costPerTask >= xDomain.lowerBound
                && model.costPerTask <= xDomain.upperBound
                && (!otherOnly || CursorBenchBillingLab.isOtherModelsBilling(model.model))
        }
    }

    private var familyModes: [CursorBenchModelFamily: CursorBenchLegendMode] {
        CursorBenchFamilyLegendStore.decode(familyLegendRaw)
    }

    private func familyState(for family: CursorBenchModelFamily) -> RankingFamilyState {
        switch familyModes[family] {
        case .connect: return .connect
        case .hide: return .hide
        case .off: return .off
        case nil: return .show
        }
    }

    /// One click on a vendor pill: Show → Connect → Hide → Off → Show. The state persists across relaunches.
    private func cycleFamily(_ family: CursorBenchModelFamily) {
        let next: RankingFamilyState
        switch familyState(for: family) {
        case .show: next = .connect
        case .connect: next = .hide
        case .hide: next = .off
        case .off: next = .show
        }
        var modes = familyModes
        switch next {
        case .connect: modes[family] = .connect
        case .hide: modes[family] = .hide
        case .off: modes[family] = .off
        case .show: modes[family] = nil
        }
        familyLegendRaw = CursorBenchFamilyLegendStore.encode(modes)
        focusedID = nil
        hoverID = nil
        hoverPoint = nil
    }

    private func favoriteModels(from fixture: CursorBenchFixture) -> [(model: CursorBenchModel, note: String)] {
        let lookup = fullFixture ?? fixture
        let entries = CursorBenchFavoritesStore.decode(favoriteModelsRaw)
        guard !entries.isEmpty else { return [] }
        let notes = Dictionary(uniqueKeysWithValues: entries.map { ($0.model, $0.note) })
        return lookup.models
            .filter { notes[$0.model] != nil }
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.model.localizedCaseInsensitiveCompare(rhs.model) == .orderedAscending
            }
            .map { (model: $0, note: notes[$0.model] ?? "") }
    }

    private func isFavorite(_ model: CursorBenchModel) -> Bool {
        favoriteNames.contains(model.model)
    }

    private func toggleFavorite(_ model: CursorBenchModel) {
        favoriteModelsRaw = CursorBenchFavoritesStore.toggle(model: model.model, in: favoriteModelsRaw)
    }

    private func detailModel(from fixture: CursorBenchFixture, plotted: [CursorBenchModel]) -> CursorBenchModel? {
        guard let id = focusedID else { return nil }
        if let match = plotted.first(where: { $0.id == id }) { return match }
        return fixture.models.first(where: { $0.id == id })
    }

    private func model(id: String?, in plotted: [CursorBenchModel]) -> CursorBenchModel? {
        guard let id else { return nil }
        return plotted.first(where: { $0.id == id })
    }

    // MARK: - Chart

    private func chartBody(
        plotted: [CursorBenchModel],
        yDomain: ClosedRange<Double>,
        xTicks: [Double],
        yTicks: [Double],
        xMid: Double?,
        yMid: Double?
    ) -> some View {
        let activeID = focusedID ?? hoverID
        let favorites = favoriteNames
        let modes = familyModes
        let lines = rankingLines(from: plotted)
        return Chart {
            ForEach(lines) { line in
                ForEach(Array(line.points.enumerated()), id: \.offset) { _, model in
                    LineMark(
                        x: .value("Cost", model.costPerTask),
                        y: .value("Score", model.score),
                        series: .value("Line", line.id)
                    )
                    .foregroundStyle(color(for: line.family).opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 0.8))
                }
            }
            // Deal halo: drawn first so the family dot/star stays on top.
            ForEach(plotted) { model in
                if CursorModelDealMatcher.deal(forFixtureModelName: model.model, in: deals) != nil {
                    PointMark(
                        x: .value("Cost", model.costPerTask),
                        y: .value("Score", model.score)
                    )
                    .symbolSize(130)
                    .foregroundStyle(Color(red: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255).opacity(0.32))
                }
            }
            ForEach(plotted) { model in
                let family = CursorBenchModelFamily.classify(model.model)
                let active = model.id == activeID
                let favorite = favorites.contains(model.model)
                // Off vendor: washed-out dots, no connect line (still hoverable).
                let dim: Double = modes[family] == .off ? 0.3 : 1
                if favorite {
                    PointMark(
                        x: .value("Cost", model.costPerTask),
                        y: .value("Score", model.score)
                    )
                    .symbol {
                        Image(systemName: "star.fill")
                            .font(.system(size: active ? 8 : 6.5))
                            .foregroundStyle(color(for: family).opacity(dim))
                    }
                    .symbolSize(active ? 44 : 32)
                } else {
                    PointMark(
                        x: .value("Cost", model.costPerTask),
                        y: .value("Score", model.score)
                    )
                    .symbolSize(active ? 42 : 22)
                    .foregroundStyle(color(for: family).opacity(dim))
                }
            }
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: yDomain)
        .chartXAxis {
            AxisMarks(values: xTicks) { value in
                if let n = value.as(Double.self),
                   abs(n - xDomain.lowerBound) > 0.01,
                   abs(n - xDomain.upperBound) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
                AxisValueLabel {
                    if let n = value.as(Double.self) {
                        xTickLabel(n, mid: xMid)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .chartPlotStyle { plotArea in
            plotArea
                .frame(width: plotW, height: plotH)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(chartBoxBorder.opacity(0.8), lineWidth: 0.5)
                )
        }
        .chartBackground { proxy in
            GeometryReader { geo in
                if let anchor = proxy.plotFrame {
                    let plotRect = geo[anchor]
                    Path { path in
                        for tick in yTicks where
                            abs(tick - yDomain.lowerBound) > 0.01 &&
                            abs(tick - yDomain.upperBound) > 0.01 &&
                            (yMid.map { abs(tick - $0) > 0.01 } ?? true) {
                            if let y = proxy.position(forY: tick) {
                                path.move(to: CGPoint(x: plotRect.minX, y: plotRect.minY + y))
                                path.addLine(to: CGPoint(x: plotRect.maxX, y: plotRect.minY + y))
                            }
                        }
                    }
                    .stroke(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }
            }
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
                    // Hover tracking lives on a non-hit-testing AppKit view below
                    // everything (see RankingsHoverTracker): state changes from
                    // moves below rebuild this overlay but cannot kill tracking.
                    RankingsHoverTracker(
                        onMove: { location in
                            updateChartHover(location, plotRect: plotRect, proxy: proxy, plotted: plotted)
                        },
                        onExit: { clearChartHover() }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)

                    ForEach(yTicks, id: \.self) { tick in
                        if let y = proxy.position(forY: tick) {
                            yTickLabel(tick, mid: yMid)
                                .frame(width: 50, alignment: .leading)
                                .position(
                                    x: plotRect.minX + 29,
                                    y: min(max(plotRect.minY + y, plotRect.minY + 6), plotRect.maxY - 6)
                                )
                                .allowsHitTesting(false)
                        }
                    }

                    brushOverlay(proxy: proxy, plotRect: plotRect)

                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .simultaneousGesture(brushDragGesture(proxy: proxy, plotRect: plotRect))
                        // Location-based tap: works from the click point itself, with no
                        // dependence on hover state. A brush drag is a DragGesture, so
                        // ending a zoom never reaches this handler as a tap.
                        // (SpatialTapGesture.Value has no startLocation to measure
                        // travel against, so tap recognition itself is the guard.)
                        // Double-click zoom-reset lives here too: the old
                        // `.onTapGesture(count: 2)` stopped firing alongside the
                        // simultaneous SpatialTap/Drag gestures.
                        .simultaneousGesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    guard plotRect.contains(value.location) else { return }
                                    // Double-click resets zoom. Written with explicit
                                    // bindings: the shorthand multi-condition form
                                    // crashed the Swift frontend (bisected rc.8).
                                    let now = Date()
                                    let elapsed: TimeInterval = lastChartTapAt.map { now.timeIntervalSince($0) } ?? .infinity
                                    let tapDistance = hypot(value.location.x - lastChartTapLocation.x,
                                                              value.location.y - lastChartTapLocation.y)
                                    if elapsed < 0.35, tapDistance < 24 {
                                        lastChartTapAt = nil
                                        resetZoom()
                                        return
                                    }
                                    lastChartTapAt = now
                                    lastChartTapLocation = value.location
                                    guard !zoomBadgeZoneContains(value.location, plotRect: plotRect) else { return }
                                    let inHintZone = (!showsDetailHint || focusedID != nil)
                                        && detailHintZoneContains(value.location, plotRect: plotRect)
                                    guard !inHintZone else { return }
                                    if let nearest = nearestModelID(
                                        at: value.location,
                                        plotRect: plotRect,
                                        proxy: proxy,
                                        plotted: plotted
                                    ) {
                                        focusedID = (focusedID == nearest) ? nil : nearest
                                    } else {
                                        // Empty plot click: hide the model detail card.
                                        focusedID = nil
                                    }
                                }
                        )

                    if let hoverModel = model(id: hoverID, in: plotted),
                       let hoverPoint,
                       focusedID != hoverModel.id {
                        let tip = hoverTooltipOrigin(for: hoverPoint, in: plotRect)
                        hoverTooltip(hoverModel)
                            .position(x: tip.x, y: tip.y)
                            .allowsHitTesting(false)
                    }

                    zoomBadge
                        .padding(.leading, plotRect.minX + 8)
                        .padding(.top, plotRect.minY + 8)

                    // ⓘ returns the detail area to the hint: it reopens a dismissed
                    // hint, and while a model card is showing it clears that model
                    // and brings the hint back. Shown only while hovering the chart,
                    // and never while the hint itself is already on screen unfocused.
                    if brush == nil, isChartHovered,
                       !showsDetailHint || focusedID != nil {
                        Button {
                            focusedID = nil
                            showsDetailHint = true
                            hoverID = nil
                            hoverPoint = nil
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(secondaryText)
                                .frame(width: 22, height: 22)
                                .background(
                                    Capsule()
                                        .fill(Color(nsColor: .windowBackgroundColor).opacity(reduceTransparency ? 1 : 0.92))
                                        .shadow(color: .black.opacity(0.10), radius: 5, y: 2)
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5)
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .position(x: plotRect.maxX - 19, y: plotRect.maxY - 19)
                        .onHover { hovering in
                            if hovering {
                                hoverID = nil
                                hoverPoint = nil
                            }
                        }
                        .help(focusedID == nil ? "Show chart hint" : "Clear selection and show chart hint")
                        .accessibilityLabel(focusedID == nil ? "Show chart hint" : "Clear selection and show chart hint")
                    }
                }
            }
        }
        .chartLegend(.hidden)
    }

    @ViewBuilder
    private func xTickLabel(_ n: Double, mid: Double?) -> some View {
        if let mid, abs(n - mid) < 1e-6 {
            Text("Cost / task")
                .font(.system(size: 9))
                .foregroundStyle(Self.tertiary)
        } else {
            Text(CursorBenchChartZoom.moneyTickLabel(n))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.tertiary)
        }
    }

    @ViewBuilder
    private func yTickLabel(_ n: Double, mid: Double?) -> some View {
        if let mid, abs(n - mid) < 1e-6 {
            Text("Score")
                .font(.system(size: 9))
                .foregroundStyle(Self.tertiary)
                .fixedSize()
                .rotationEffect(.degrees(90))
                .frame(width: 11, height: 30)
        } else {
            Text(CursorBenchChartZoom.scoreTickLabel(n))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(Self.tertiary)
                .shadow(color: Color(nsColor: .windowBackgroundColor).opacity(0.55), radius: 0.75)
        }
    }

    /// Hover move handler fed by `RankingsHoverTracker` (AppKit tracking area).
    /// Named out of the chart overlay closure to keep that closure thin.
    private func updateChartHover(
        _ location: CGPoint,
        plotRect: CGRect,
        proxy: ChartProxy,
        plotted: [CursorBenchModel]
    ) {
        guard brush == nil else {
            clearChartHover()
            return
        }
        guard plotRect.contains(location) else {
            clearChartHover()
            return
        }
        isChartHovered = true
        let inBadgeZone = zoomBadgeZoneContains(location, plotRect: plotRect)
        if inBadgeZone != zoomBadgeZoneHovered {
            zoomBadgeZoneHovered = inBadgeZone
        }
        let inHintZone = (!showsDetailHint || focusedID != nil)
            && detailHintZoneContains(location, plotRect: plotRect)
        guard !inBadgeZone, !inHintZone else {
            hoverID = nil
            hoverPoint = nil
            return
        }
        let nearest = nearestModelID(at: location, plotRect: plotRect, proxy: proxy, plotted: plotted)
        hoverID = nearest
        if let nearest,
           let model = plotted.first(where: { $0.id == nearest }),
           let px = proxy.position(forX: model.costPerTask),
           let py = proxy.position(forY: model.score) {
            hoverPoint = CGPoint(x: plotRect.minX + px, y: plotRect.minY + py)
        } else {
            hoverPoint = nil
        }
    }

    private func clearChartHover() {
        hoverID = nil
        hoverPoint = nil
        zoomBadgeZoneHovered = false
        isChartHovered = false
    }

    private func nearestModelID(
        at location: CGPoint,
        plotRect: CGRect,
        proxy: ChartProxy,
        plotted: [CursorBenchModel]
    ) -> String? {
        var best: (id: String, dist: CGFloat)?
        for model in plotted {
            guard let px = proxy.position(forX: model.costPerTask),
                  let py = proxy.position(forY: model.score)
            else { continue }
            let point = CGPoint(x: plotRect.minX + px, y: plotRect.minY + py)
            let dx = point.x - location.x
            let dy = point.y - location.y
            let dist = dx * dx + dy * dy
            if dist <= 14 * 14, best == nil || dist < best!.dist {
                best = (model.id, dist)
            }
        }
        return best?.id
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
                hoverID = nil
                hoverPoint = nil
                let next = BrushSelection(
                    a: clampToDomain(a),
                    b: clampToDomain(b),
                    fullCost: costCeiling
                )
                if let brush,
                   abs(brush.a - next.a) < 0.02,
                   abs(brush.b - next.b) < 0.02 {
                    return
                }
                brush = next
            }
            .onEnded { _ in
                defer { brush = nil }
                guard let brush else { return }
                guard brush.isValid else { return }
                xDomain = CursorBenchChartZoom.clamp(brush.lo...brush.hi, fullCost: costCeiling)
            }
    }

    @ViewBuilder
    private var zoomBadge: some View {
        let preview = brush
        let zoomed = CursorBenchChartZoom.isZoomed(xDomain, fullCost: costCeiling)
        if let preview {
            let factor = CursorBenchChartZoom.zoomFactor(preview.lo...preview.hi, fullCost: costCeiling)
            zoomBadgeLabel(
                text: String(format: "×%.1f", min(factor, 99.9)),
                showsReset: false,
                previewOK: preview.isValid,
                resetHovered: false
            )
        } else if zoomed {
            if zoomBadgeHovered || zoomBadgeZoneHovered {
                Button(action: resetZoom) {
                    zoomBadgeLabel(
                        text: String(format: "×%.1f", CursorBenchChartZoom.zoomFactor(xDomain, fullCost: costCeiling)),
                        showsReset: true,
                        previewOK: nil,
                        resetHovered: zoomBadgeHovered
                    )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    zoomBadgeHovered = hovering
                    if hovering {
                        hoverID = nil
                        hoverPoint = nil
                    }
                }
                .onDisappear { zoomBadgeHovered = false }
                .help("Reset zoom to full cost range")
                .accessibilityLabel("Reset zoom")
            } else {
                // Ghost monitor: ×N.N only, pointer passes through to points beneath.
                zoomBadgeLabel(
                    text: String(format: "×%.1f", CursorBenchChartZoom.zoomFactor(xDomain, fullCost: costCeiling)),
                    showsReset: false,
                    previewOK: nil,
                    resetHovered: false,
                    ghost: true
                )
                .allowsHitTesting(false)
            }
        }
    }

    private func zoomBadgeLabel(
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
        // "Reset" is the affordance: always accent blue while the expanded
        // button is shown (rc.8 made it blue only under the pointer, which
        // read as inconsistent gray/blue flicker). `resetHovered` is kept in
        // the signature so call sites stay unchanged; it no longer recolours.
        let resetInk: Color = Color.accentColor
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

    private func resetZoom() {
        brush = nil
        zoomBadgeHovered = false
        zoomBadgeZoneHovered = false
        xDomain = CursorBenchChartZoom.fullDomain(fullCost: costCeiling)
    }

    /// Approach zone around the top-leading badge (expanded frame + ~6pt margin).
    private func zoomBadgeZoneContains(_ location: CGPoint, plotRect: CGRect) -> Bool {
        CGRect(x: plotRect.minX + 2, y: plotRect.minY + 2, width: 102, height: 34).contains(location)
    }

    /// Approach zone around the bottom-trailing ⓘ button, so no model tooltip pops up over it.
    private func detailHintZoneContains(_ location: CGPoint, plotRect: CGRect) -> Bool {
        CGRect(x: plotRect.maxX - 34, y: plotRect.maxY - 34, width: 32, height: 32).contains(location)
    }

    private func clampToDomain(_ cost: Double) -> Double {
        min(max(cost, xDomain.lowerBound), xDomain.upperBound)
    }

    // MARK: - Legend / detail

    private func legend(familiesPresent: Set<CursorBenchModelFamily>) -> some View {
        HStack(spacing: 2) {
            ForEach(CursorBenchModelFamily.legendOrder, id: \.self) { family in
                if family != .other || familiesPresent.contains(.other) {
                    vendorPill(for: family, present: familiesPresent.contains(family))
                }
            }
        }
    }

    /// One pill per vendor (variant D): zig-zag motif + name (Hide drops the icon entirely).
    /// Click cycles Show → Connect → Hide → Off.
    private func vendorPill(for family: CursorBenchModelFamily, present: Bool) -> some View {
        let state = familyState(for: family)
        return Button {
            cycleFamily(family)
        } label: {
            HStack(spacing: 4) {
                if state != .hide {
                    RankingConnectIcon(lineVisible: state == .connect, tint: color(for: family), size: 10)
                }
                Text(family.label)
                    .font(.system(size: 10))
                    .foregroundStyle(color(for: family))
            }
        }
        .buttonStyle(RankingVendorPillStyle(state: state, tint: color(for: family)))
        .opacity(present ? 1 : 0.38)
        .help("\(family.label): \(state.title) (click to change)")
        .accessibilityLabel("\(family.label) models")
        .accessibilityValue(state.title)
    }

    /// Connected model lines: one series per model line (effort variants), only for connected families.
    private func rankingLines(from plotted: [CursorBenchModel]) -> [RankingLine] {
        let modes = familyModes
        var groups: [String: [(effort: Int, model: CursorBenchModel)]] = [:]
        var families: [String: CursorBenchModelFamily] = [:]
        for model in plotted {
            let family = CursorBenchModelFamily.classify(model.model)
            guard modes[family] == .connect,
                  let parsed = CursorBenchModelLine.parse(model.model) else { continue }
            groups[parsed.line, default: []].append((parsed.effort, model))
            families[parsed.line] = family
        }
        return groups
            .filter { $0.value.count > 1 }
            .sorted { $0.key < $1.key }
            .map { entry in
                RankingLine(
                    id: entry.key,
                    family: families[entry.key] ?? .other,
                    points: entry.value.sorted { $0.effort < $1.effort }.map(\.model)
                )
            }
    }

    /// Detail sub-card: same layout as the best-overall card. Line 1 star/name/family/score/price, line 2 tokens/steps.
    private func detailStrip(_ model: CursorBenchModel?) -> some View {
        Group {
            if let model {
                let family = CursorBenchModelFamily.classify(model.model)
                let favorite = isFavorite(model)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Button {
                            toggleFavorite(model)
                        } label: {
                            Image(systemName: favorite ? "star.fill" : "star")
                                .font(.system(size: Self.starPointSize, weight: .semibold))
                                .foregroundStyle(favorite ? color(for: family) : secondaryText)
                                .frame(width: 14, height: 14)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(favorite ? "Remove from favourites" : "Add to favourites")
                        .accessibilityLabel(favorite ? "Remove from favourites" : "Add to favourites")

                        Text(model.model)
                            .font(.system(size: 10, weight: .semibold))
                            .lineLimit(1)
                            .layoutPriority(-1)
                        Text(family.label)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(color(for: family))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(color(for: family).opacity(0.14)))

                        Spacer(minLength: 0)

                        detailBadge(String(format: "%.1f%%", model.score))
                            .layoutPriority(2)
                        detailBadge(CursorBenchChartZoom.moneyTickLabel(model.costPerTask))
                            .layoutPriority(2)
                    }

                    HStack(spacing: 6) {
                        if let tokens = model.tokensPerTask {
                            Text("\(tokens.formatted()) tokens")
                                .font(.system(size: 9).monospacedDigit())
                                .foregroundStyle(secondaryText)
                        }
                        if let steps = model.stepsPerTask {
                            Text("\(steps.formatted()) steps")
                                .font(.system(size: 9).monospacedDigit())
                                .foregroundStyle(secondaryText)
                        }
                        if model.tokensPerTask == nil, model.stepsPerTask == nil {
                            Text("No extra stats")
                                .font(.system(size: 9))
                                .foregroundStyle(secondaryText)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.leading, 20)
                }
                .cursorBenchSubCard()
            } else if showsDetailHint {
                HStack(spacing: 6) {
                    Text("Click a model for details · hover for tip · drag to zoom X")
                        .font(.system(size: 10))
                        .foregroundStyle(Self.tertiary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        showsDetailHint = false
                    } label: {
                        Text("Dismiss")
                            .font(.system(size: 9))
                            .foregroundStyle(secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Dismiss hint")
                    .accessibilityLabel("Dismiss hint")
                }
                .cursorBenchSubCard(minHeight: 0)
            }
            // Dismissed and no model focused: no strip at all — the ⓘ button on
            // chart hover (bottom-right of the plot) brings the hint back.
        }
        .accessibilityElement(children: .combine)
    }

    private func detailBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9).monospacedDigit())
            .lineLimit(1)
            .foregroundStyle(secondaryText)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(Color.primary.opacity(0.10)))
    }

    /// Keep tip clear of the hovered mark so the point and nearby plot stay visible.
    private func hoverTooltipOrigin(for point: CGPoint, in plotRect: CGRect) -> CGPoint {
        let halfW: CGFloat = 72
        let halfH: CGFloat = 12
        let xGap: CGFloat = 28
        let yGap: CGFloat = 26

        var x = point.x + xGap
        if x + halfW > plotRect.maxX - 4 {
            x = point.x - xGap
        }
        x = min(max(x, plotRect.minX + halfW + 4), plotRect.maxX - halfW - 4)

        var y = point.y - yGap
        if y - halfH < plotRect.minY + 4 {
            y = point.y + yGap
        }
        y = min(max(y, plotRect.minY + halfH + 4), plotRect.maxY - halfH - 4)

        return CGPoint(x: x, y: y)
    }

    private func hoverTooltip(_ model: CursorBenchModel) -> some View {
        HStack(spacing: 5) {
            Text(model.model)
                .font(.system(size: 9, weight: .semibold))
                .lineLimit(1)
            Text(String(format: "%.1f%%", model.score))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(secondaryText)
            Text(CursorBenchChartZoom.moneyTickLabel(model.costPerTask))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(secondaryText)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor).opacity(reduceTransparency ? 1 : 0.94))
                .shadow(color: .black.opacity(0.12), radius: 4, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.22), lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private func favoritesList(from fixture: CursorBenchFixture) -> some View {
        let favorites = favoriteModels(from: fixture)
        if !favorites.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Button {
                        showFavouritesList.toggle()
                    } label: {
                        HStack(spacing: 3) {
                            Text("Favourites")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(secondaryText)
                            Image(systemName: showFavouritesList ? "chevron.down" : "chevron.right")
                                .font(.system(size: 7, weight: .semibold))
                                .foregroundStyle(secondaryText)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(showFavouritesList ? "Hide favourites" : "Show favourites")
                    .accessibilityValue(showFavouritesList ? "Shown" : "Hidden")
                    Spacer(minLength: 0)
                    if showFavouritesList {
                        QuotaSubtleToggle(
                            title: isFavoritesListEditing ? "Done" : "Edit list",
                            isOn: isFavoritesListEditing
                        ) {
                            isFavoritesListEditing.toggle()
                        }
                    } else {
                        Text("\(favorites.count)")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(Self.tertiary)
                            .accessibilityLabel("\(favorites.count) favourites")
                    }
                }
                if showFavouritesList {
                ForEach(favorites, id: \.model.id) { item in
                    CursorBenchFavoriteRow(
                        model: item.model,
                        note: item.note,
                        isExpanded: expandedFavoriteID == item.model.id,
                        isListEditing: isFavoritesListEditing,
                        isHighlighted: focusedID == item.model.id,
                        showsFocusHint: true,
                        dealBadgeLabel: CursorModelDealMatcher.deal(
                            forFixtureModelName: item.model.model, in: deals
                        )?.badgeLabel,
                        onToggleExpand: {
                            let selecting = expandedFavoriteID != item.model.id
                            expandedFavoriteID = selecting ? item.model.id : nil
                            focusedID = selecting ? item.model.id : nil
                            hoverID = nil
                            hoverPoint = nil
                        },
                        onRemove: {
                            favoriteModelsRaw = CursorBenchFavoritesStore.remove(
                                model: item.model.model,
                                in: favoriteModelsRaw
                            )
                            if expandedFavoriteID == item.model.id {
                                expandedFavoriteID = nil
                            }
                            if focusedID == item.model.id {
                                focusedID = nil
                            }
                        },
                        onNoteChange: { note in
                            favoriteModelsRaw = CursorBenchFavoritesStore.setNote(
                                model: item.model.model,
                                note: note,
                                in: favoriteModelsRaw
                            )
                        }
                    )
                }
                }
            }
            .padding(.top, 2)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Favourite models")
        }
    }

    private func color(for family: CursorBenchModelFamily) -> Color {
        let rgb = family.sRGB
        return Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }

    private func reloadCatalog(_ request: CatalogRequest) async {
        guard request == catalogRequest, !Task.isCancelled else { return }
        let loadID = UUID()
        catalogLoadID = loadID
        loadFailed = false
        isRefreshingCatalog = true
        defer {
            if catalogLoadID == loadID { isRefreshingCatalog = false }
        }
        let resolved = await CursorBenchCatalogLoader.resolve(
            maxCostPerTask: request.maxCostPerTask,
            modelCount: request.modelCount,
            refreshIntervalDays: request.refreshIntervalDays,
            forceRefresh: request.explicitRefresh != completedRefresh
        )
        guard catalogLoadID == loadID, request == catalogRequest, !Task.isCancelled else { return }
        completedRefresh = request.explicitRefresh
        guard let resolved else {
            fixture = nil
            fullFixture = nil
            lastRefreshedAt = nil
            refreshChanges = nil
            loadFailed = true
            return
        }
        fixture = resolved.filtered
        fullFixture = resolved.full
        lastRefreshedAt = resolved.lastFullRefreshAt
        refreshChanges = resolved.changes
        xDomain = CursorBenchChartZoom.clamp(xDomain, fullCost: costCeiling)
        let encoded = CursorBenchFavoritesStore.encode(
            CursorBenchFavoritesStore.decode(favoriteModelsRaw)
        )
        if encoded != favoriteModelsRaw {
            favoriteModelsRaw = encoded
        }
    }
}

/// One connected series: all plotted effort variants of a model line, in effort order.
private struct RankingLine: Identifiable {
    let id: String
    let family: CursorBenchModelFamily
    let points: [CursorBenchModel]
}

/// Per-vendor legend state: dots only (default), dots joined by model lines, models
/// absent from the chart entirely, or washed-out dots. Cycle: Show → Connect → Hide → Off.
private enum RankingFamilyState: Equatable {
    case show
    case connect
    case hide
    case off

    var title: String {
        switch self {
        case .show: return "Show"
        case .connect: return "Connect"
        case .hide: return "Hide"
        case .off: return "Off"
        }
    }
}

/// Legend pill (variant D): Show / Connect carry a washed vendor fill; Connect adds the
/// vendor border on top; Hide and Off stay clear and fade to 0.4 (Hide: name only).
private struct RankingVendorPillStyle: ButtonStyle {
    var state: RankingFamilyState
    var tint: Color

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: PanelChrome.headerButtonRadius)
        return configuration.label
            .padding(.horizontal, 6)
            .frame(height: 16)
            .background {
                if state == .show || state == .connect {
                    shape.fill(tint.opacity(0.14))
                }
            }
            .overlay {
                if state == .connect {
                    shape.strokeBorder(tint.opacity(0.6), lineWidth: 1)
                }
            }
            .contentShape(shape)
            .opacity(state == .off || state == .hide ? 0.4 : 1)
    }
}

/// Zig-zag connect motif: four dots, joined by a line only in the connect state.
private struct RankingConnectIcon: View {
    var lineVisible: Bool
    var tint: Color
    var size: CGFloat = 12

    var body: some View {
        let scale = size / 16
        ZStack {
            RankingZigZagShape()
                .stroke(tint, style: StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round))
                .opacity(lineVisible ? 1 : 0)
            ForEach(Array(RankingZigZagShape.dots.enumerated()), id: \.offset) { _, dot in
                Circle()
                    .fill(tint)
                    .frame(width: 2.7 * size / 12, height: 2.7 * size / 12)
                    .position(x: dot.x * scale, y: dot.y * scale)
            }
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.15), value: lineVisible)
    }
}

/// Zig-zag through the four motif dots, drawn from a 16-unit grid scaled to the rect.
private struct RankingZigZagShape: Shape {
    static let dots: [CGPoint] = [
        CGPoint(x: 2.5, y: 12), CGPoint(x: 6, y: 7.5), CGPoint(x: 9.5, y: 10), CGPoint(x: 13.5, y: 4)
    ]

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / 16
        let points = Self.dots.map { CGPoint(x: rect.minX + $0.x * scale, y: rect.minY + $0.y * scale) }
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }
}
