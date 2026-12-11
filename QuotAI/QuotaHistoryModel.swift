import Foundation
import SwiftUI
import QuotAICore

@MainActor
final class HistoryWindow: Identifiable {
    struct ID: Hashable {
        let meter: PaceHistoryMeterId
        let start: Date
        let accountID: String?
    }

    struct Trace {
        let last: PaceHistorySample
        let readings: [PaceHistorySample]
        let plottedReadings: [PaceHistorySample]

        init?(samples: [PaceHistorySample]) {
            let ordered = samples.sorted {
                if $0.elapsedPct == $1.elapsedPct { return $0.timestamp < $1.timestamp }
                return $0.elapsedPct < $1.elapsedPct
            }
            guard let last = ordered.last else { return nil }
            self.last = last
            readings = ordered
            plottedReadings = PaceHistoryChartDownsample.downsample(samples: ordered, maxPoints: 180, yResolution: 0)
        }
    }

    let id: ID
    let end: Date?
    let current: Bool
    let compact: Bool
    let earlyReset: CodexEarlyWindowReset.Evidence?
    private let loadReadings: () -> [PaceHistorySample]
    lazy var trace = Trace(samples: loadReadings())

    init(id: ID, end: Date?, current: Bool, compact: Bool,
         earlyReset: CodexEarlyWindowReset.Evidence? = nil, loadReadings: @escaping () -> [PaceHistorySample]) {
        self.id = id
        self.end = end
        self.current = current
        self.compact = compact
        self.earlyReset = earlyReset
        self.loadReadings = loadReadings
    }

    var dateLabel: String {
        (earlyReset == nil ? "" : "Scheduled ") + QuotaHistoryDateRange.format(start: id.start, end: end)
    }

    var compactDateLabel: String {
        (earlyReset == nil ? "" : "Scheduled ") + QuotaHistoryDateRange.format(start: id.start, end: end, includeToday: false)
    }

    var meterName: String {
        switch id.meter {
        case .cursor: return "Cursor Models"
        case .other: return "Other Models"
        case .grok: return "Grok Bot · Weekly"
        case .codex(let id):
            if let kind = codexKindLabel { return "Codex · \(kind)" }
            return id == "codex.primary" ? "Codex · 5-hour"
                : id == "codex.secondary" ? "Codex · Weekly" : id
        }
    }

    /// Short kind beside the avatar (no long brand string).
    var kindLabel: String? {
        switch id.meter {
        case .cursor: return "Cursor"
        case .other: return "Other"
        case .grok: return "Weekly"
        case .codex: return codexKindLabel
        }
    }

    private var codexKindLabel: String? {
        if let end {
            let hours = end.timeIntervalSince(id.start) / 3600
            if (3.5...6.5).contains(hours) { return "5-hour" }
            if (126...210).contains(hours) { return "Weekly" }
        }
        switch id.meter {
        case .codex("codex.primary"): return "5-hour"
        case .codex("codex.secondary"): return "Weekly"
        default: return nil
        }
    }

    /// True when the saved window crosses a calendar-day boundary.
    var spansMultipleDays: Bool {
        let windowEnd = end ?? trace?.last.timestamp
        guard let windowEnd else { return false }
        return !Calendar.current.isDate(id.start, inSameDayAs: windowEnd)
    }

    var defaultColor: Color {
        switch id.meter {
        case .cursor: return .indigo
        case .other: return .pink
        case .grok: return .purple
        case .codex: return .cyan
        }
    }

    var defaultPattern: CurvePattern { .solid }

    var periodLabel: String {
        if let earlyReset { return earlyReset == .observed ? "Early reset" : "Possible reset" }
        return current ? "Current" : compact ? "Archived" : "Previous"
    }
}

enum HistoryResetEvent: Identifiable {
    case midWindow(MidWindowQuotaResetEvent)
    case earlyWindow(CodexEarlyWindowReset)

    var id: String {
        switch self {
        case .midWindow(let event): return event.id
        case .earlyWindow(let event): return "window|\(event.id)"
        }
    }
    var meterId: PaceHistoryMeterId {
        switch self {
        case .midWindow(let event): return event.meterId
        case .earlyWindow(let event): return event.meterId
        }
    }
    var periodStart: Date {
        switch self {
        case .midWindow(let event): return event.periodStart
        case .earlyWindow(let event): return event.periodStart
        }
    }
    var sortDate: Date {
        switch self {
        case .midWindow(let event): return event.afterTimestamp
        case .earlyWindow(let event): return event.newStart
        }
    }
    /// Grey superseded remainder (early-window only): new start → old scheduled end.
    var remainderSpan: (lo: Double, hi: Double)? {
        switch self {
        case .midWindow: return nil
        case .earlyWindow(let event): return event.overlapElapsedSpan
        }
    }
}

enum CurveColor: String, CaseIterable, Identifiable {
    case automatic = "Auto", cyan = "Cyan", violet = "Violet", indigo = "Indigo"
    case teal = "Teal", orange = "Orange", rose = "Rose"
    var id: Self { self }
    @MainActor func resolved(for window: HistoryWindow) -> Color {
        switch self {
        case .automatic: return window.defaultColor
        case .cyan: return .cyan
        case .violet: return .purple
        case .indigo: return .indigo
        case .teal: return .teal
        case .orange: return .orange
        case .rose: return .pink
        }
    }
}

enum CurvePattern: String, CaseIterable, Identifiable {
    case automatic = "Window pattern", solid = "Solid", dashed = "Dashed", dotted = "Dotted", dashDot = "Dash-dot"
    var id: Self { self }
    var dash: [CGFloat] {
        switch self {
        case .automatic, .solid: return []
        case .dashed: return [8, 5]
        case .dotted: return [1, 4]
        case .dashDot: return [9, 4, 1, 4]
        }
    }
}

struct PlottedCurve: Identifiable {
    var id = UUID()
    var window: HistoryWindow.ID
    var color: CurveColor = .automatic
    var pattern: CurvePattern = .automatic
    /// Compare list can hide a curve without removing it.
    var isVisible = true
}

enum QuotaHistoryWindowID {
    /// SwiftUI `Window` id / NSWindow identifier for the detached Quota Chart.
    static let detached = "quota-history-chart"
}

@MainActor
final class QuotaHistoryModel: ObservableObject {
    static let detachedWindowID = QuotaHistoryWindowID.detached
    enum Mode: String, CaseIterable { case history = "History", compare = "Compare", events = "Events" }

    enum EventsTab: String, CaseIterable, Identifiable {
        case fiveHour = "5-hour windows"
        case discrepancies = "Discrepancies"
        case resets = "Resets"
        var id: Self { self }
    }

    enum EventsSelection: Equatable {
        case fiveHour(CodexAdvancedWindow.ID)
        case discrepancy(CursorDiscrepancyEvent.ID)
        case discrepancyCluster(String)
        case reset(MidWindowQuotaResetEvent.ID)
    }

    /// Elapsed-% highlight for the browsed Events curve (History chart well).
    struct EventsHighlight: Equatable {
        enum Kind: Equatable { case fiveHour, discrepancy, reset }
        var lo: Double
        var hi: Double
        var kind: Kind
        /// Point events also draw a rule at the true timestamp elapsed %.
        var ruleElapsed: Double? = nil
    }

    @Published private(set) var windows: [HistoryWindow] = []
    @Published var mode: Mode = .history
    @Published private(set) var browsedWindow: HistoryWindow.ID?
    @Published private(set) var browsingAllSeries = false
    private let historyCurveID = UUID()
    @Published var curves: [PlottedCurve] = []
    @Published var showsHistory = false
    @Published var detached = false
    /// True while the detached Quota Chart window is key (for the live-chart focus control).
    @Published private(set) var detachedWindowIsKey = false
    @Published var idealPace = true
    @Published var eventsTab: EventsTab = .fiveHour
    @Published private(set) var eventsSelection: EventsSelection?
    @Published private(set) var eventsCaption: String?
    @Published private(set) var eventsHighlight: EventsHighlight?

    private var windowsByMeter: [PaceHistoryMeterId: [HistoryWindow]] = [:]
    private var windowsByID: [HistoryWindow.ID: HistoryWindow] = [:]
    /// Re-apply after `reload` — History mounts/reloads after Live notice deep-links.
    private var pendingEventsApply: (() -> Void)?

    private(set) var meterIDs: [PaceHistoryMeterId] = []

    /// Detached chart is open but not key — live pace shows a focus control instead of History.
    var showsFocusDetachedChartControl: Bool { detached && !detachedWindowIsKey }

    func windows(for meter: PaceHistoryMeterId) -> [HistoryWindow] { windowsByMeter[meter] ?? [] }
    func window(_ id: HistoryWindow.ID) -> HistoryWindow? { windowsByID[id] }
    func contains(_ id: HistoryWindow.ID) -> Bool { curves.contains { $0.window == id } }

    /// Open the independent Quota Chart window and return the menu panel to Live pace.
    func detachToWindow() {
        showsHistory = false
        detached = true
        detachedWindowIsKey = true
    }

    /// Close the Quota Chart window and put History back into the menu panel.
    func reattachToMenu() {
        showsHistory = true
        detached = false
        detachedWindowIsKey = false
    }

    func noteDetachedWindowKey(_ isKey: Bool) {
        guard detachedWindowIsKey != isKey else { return }
        detachedWindowIsKey = isKey
    }

    var displayedCurves: [PlottedCurve] {
        if mode == .compare { return curves.filter(\.isVisible) }
        guard let browsedWindow else { return [] }
        return [PlottedCurve(id: historyCurveID, window: browsedWindow)]
    }

    func clearEventsSelection() {
        eventsSelection = nil
        eventsCaption = nil
        eventsHighlight = nil
        pendingEventsApply = nil
    }

    /// Events tab bar: clear row/cluster selection, resolve the browsed curve for that tab, then soft-plot overview.
    func selectEventsTab(
        _ tab: EventsTab,
        browsedHostsResets: Bool = false,
        resetEvents: [HistoryResetEvent] = []
    ) {
        eventsTab = tab
        eventsSelection = nil
        eventsHighlight = nil
        eventsCaption = nil
        pendingEventsApply = nil
        switch tab {
        case .fiveHour:
            ensureCodexWeeklyBrowsed()
        case .discrepancies:
            ensureCursorFamilyBrowsed()
        case .resets:
            ensureResetBrowsed(hostsResets: browsedHostsResets, resetEvents: resetEvents)
        }
    }

    /// Prefer current Codex Weekly when the browsed curve cannot host 5-hour bands.
    func ensureCodexWeeklyBrowsed() {
        if let id = browsedWindow, let window = window(id), isCodexWeekly(window) { return }
        if let current = codexWeeklyWindows().first(where: \.current) {
            browse(current.id)
        } else if let first = codexWeeklyWindows().first {
            browse(first.id)
        }
    }

    /// Events 5-hour week header expand: browse that weekly curve and soft-plot its rows (no row highlight).
    func browseFiveHourWeek(_ id: HistoryWindow.ID) {
        eventsSelection = nil
        eventsHighlight = nil
        eventsCaption = nil
        pendingEventsApply = nil
        browse(id)
    }

    /// Prefer current Cursor Models when browsed is not Cursor Models / Other.
    func ensureCursorFamilyBrowsed() {
        if let id = browsedWindow, let window = window(id),
           window.id.meter == .cursor || window.id.meter == .other {
            return
        }
        let cursor = windows(for: .cursor)
        if let current = cursor.first(where: \.current) {
            browse(current.id)
        } else if let first = cursor.first {
            browse(first.id)
        }
    }

    /// Keep the browsed curve when it already hosts resets; else browse the newest reset’s saved window; else Cursor Models.
    func ensureResetBrowsed(hostsResets: Bool, resetEvents: [HistoryResetEvent] = []) {
        if hostsResets, browsedWindow != nil { return }
        for event in resetEvents {
            if let match = windowMatching(periodStart: event.periodStart, meter: event.meterId) {
                browse(match.id)
                return
            }
        }
        let cursor = windows(for: .cursor)
        if let current = cursor.first(where: \.current) {
            browse(current.id)
        } else if let first = cursor.first {
            browse(first.id)
        }
    }

    func toggleCurveVisibility(_ id: UUID) {
        guard let index = curves.firstIndex(where: { $0.id == id }) else { return }
        curves[index].isVisible.toggle()
    }

    func browse(_ id: HistoryWindow.ID) {
        guard window(id) != nil else { return }
        browsedWindow = id
    }

    func browseMeter(_ meter: PaceHistoryMeterId) {
        browsingAllSeries = false
        if let first = windows(for: meter).first { browse(first.id) }
    }

    func browseAllSeries() {
        browsingAllSeries = true
    }

    func addToComparison(_ id: HistoryWindow.ID) {
        guard !contains(id), window(id) != nil else { return }
        curves.append(PlottedCurve(window: id))
    }

    func removeFromComparison(_ id: UUID) {
        curves.removeAll { $0.id == id }
    }

    /// Live notice / Events list → History Events with matching selection and curve when available.
    func openEvents(discrepancy event: CursorDiscrepancyEvent) {
        showsHistory = true
        mode = .events
        eventsTab = .discrepancies
        pendingEventsApply = { [weak self] in self?.applyDiscrepancy(event) }
        applyDiscrepancy(event)
    }

    func openEvents(reset event: MidWindowQuotaResetEvent) {
        showsHistory = true
        mode = .events
        eventsTab = .resets
        pendingEventsApply = { [weak self] in self?.applyReset(.midWindow(event)) }
        applyReset(.midWindow(event))
    }

    func openEvents(fiveHour row: CodexAdvancedWindow) {
        showsHistory = true
        mode = .events
        eventsTab = .fiveHour
        pendingEventsApply = { [weak self] in self?.applyFiveHour(row) }
        applyFiveHour(row)
    }

    func selectDiscrepancy(_ event: CursorDiscrepancyEvent) {
        if eventsSelection == .discrepancy(event.id) {
            clearEventsSelection()
            return
        }
        pendingEventsApply = { [weak self] in self?.applyDiscrepancy(event) }
        applyDiscrepancy(event)
    }

    /// Cluster header: highlight the full cluster span on the browsed Cursor/Other curve.
    func selectDiscrepancyCluster(_ cluster: CursorDiscrepancyCluster, in window: HistoryWindow) {
        if eventsSelection == .discrepancyCluster(cluster.id) {
            clearEventsSelection()
            return
        }
        pendingEventsApply = nil
        eventsSelection = .discrepancyCluster(cluster.id)
        browse(window.id)
        let minWidth = 1.5
        eventsHighlight = EventsHighlight(
            lo: cluster.elapsedLo,
            hi: max(cluster.elapsedHi, cluster.elapsedLo + minWidth),
            kind: .discrepancy
        )
        let span = String(format: "%.1f–%.1f%%", cluster.elapsedLo, cluster.elapsedHi)
        let count = cluster.events.count
        let countLabel = count == 1 ? "1 event" : "\(count) events"
        eventsCaption = "\(window.meterName) · \(window.dateLabel) · Cluster · \(countLabel) · \(span) elapsed"
    }

    func selectReset(_ event: HistoryResetEvent) {
        if eventsSelection == .reset(event.id) {
            clearEventsSelection()
            return
        }
        pendingEventsApply = { [weak self] in self?.applyReset(event) }
        applyReset(event)
    }

    func selectFiveHour(_ row: CodexAdvancedWindow) {
        if eventsSelection == .fiveHour(row.id) {
            clearEventsSelection()
            return
        }
        pendingEventsApply = { [weak self] in self?.applyFiveHour(row) }
        applyFiveHour(row)
    }

    private func applyDiscrepancy(_ event: CursorDiscrepancyEvent) {
        eventsSelection = .discrepancy(event.id)
        let meter: PaceHistoryMeterId = event.meter == .cursorModels ? .cursor : .other
        let meterName = event.meter == .cursorModels ? "Cursor Models" : "Other Models"
        let kind: String = {
            switch event.kind {
            case .unbilledActivity: return "Unbilled activity"
            case .unattributedQuotaChange: return "Unattributed quota change"
            }
        }()
        let when = event.timestamp.formatted(.dateTime.day().month(.abbreviated).hour().minute())
        let models = event.displayModelLabel
        let modelsSuffix = models == "—" ? "" : " · \(models)"
        if let match = windowContaining(event.timestamp, meter: meter) {
            browse(match.id)
            if let elapsed = elapsedPercent(at: event.timestamp, in: match) {
                let half = 1.2
                eventsHighlight = EventsHighlight(
                    lo: max(0, elapsed - half),
                    hi: min(100, elapsed + half),
                    kind: .discrepancy,
                    ruleElapsed: elapsed
                )
            } else {
                eventsHighlight = nil
            }
            eventsCaption = "\(meterName) · \(match.dateLabel) · \(kind)\(modelsSuffix) · \(when)"
        } else {
            eventsHighlight = nil
            eventsCaption = "\(meterName) · \(kind)\(modelsSuffix) · \(when) · No saved curve for this window"
        }
    }

    private func applyReset(_ event: HistoryResetEvent) {
        eventsSelection = .reset(event.id)
        let meterName: String
        let detail: String
        switch event {
        case .midWindow(let reset):
            meterName = meterDisplayName(event.meterId)
            let when = QuotaHistoryDateRange.format(start: reset.beforeTimestamp, end: reset.afterTimestamp, includeTimeAcrossDays: true)
            detail = "Mid-window reset \(String(format: "%.1f→%.1f%%", reset.beforeUsedPct, reset.afterUsedPct)) · \(when)"
        case .earlyWindow(let reset):
            meterName = "Codex · Weekly"
            let start = reset.newStart.formatted(.dateTime.day().month(.abbreviated).hour().minute())
            let end = reset.scheduledEnd.formatted(.dateTime.day().month(.abbreviated).hour().minute())
            let kind = reset.evidence == .observed ? "Early window reset" : "Possible early window reset"
            detail = "\(kind) · New window starts \(start) · Old scheduled end \(end)"
        }
        if let match = windowMatching(periodStart: event.periodStart, meter: event.meterId) {
            browse(match.id)
            if let span = resetBoundaryDisplaySpan(event, in: match) {
                let ruleElapsed: Double? = switch event {
                case .midWindow: nil
                case .earlyWindow(let reset): reset.newStartElapsed
                }
                eventsHighlight = EventsHighlight(
                    lo: span.lo, hi: span.hi, kind: .reset, ruleElapsed: ruleElapsed
                )
            } else {
                eventsHighlight = nil
            }
            eventsCaption = "\(meterName) · \(match.dateLabel) · \(detail)"
        } else {
            eventsHighlight = nil
            eventsCaption = "\(meterName) · \(detail) · No saved curve for this window"
        }
    }

    private func applyFiveHour(_ row: CodexAdvancedWindow) {
        eventsSelection = .fiveHour(row.id)
        let when: String = {
            if let interval = row.interval {
                return QuotaHistoryDateRange.format(start: interval.start, end: interval.end)
            }
            if let closed = row.ratio?.closedAt {
                return "Closed \(closed.formatted(.dateTime.day().month(.abbreviated).hour().minute()))"
            }
            return "5-hour window"
        }()
        if let interval = row.interval, let match = weeklyWindowOverlapping(interval) {
            browse(match.id)
            if let span = CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
                start: interval.start,
                end: interval.end,
                periodStart: match.id.start,
                periodEnd: match.end ?? match.id.start.addingTimeInterval(7 * 24 * 3600)
            ) {
                eventsHighlight = EventsHighlight(lo: span.lo, hi: span.hi, kind: .fiveHour)
            } else {
                eventsHighlight = nil
            }
            let used = row.observed.map { " · \(QuotaPercent.format($0.usedPercent)) used" } ?? ""
            eventsCaption = "Codex · Weekly · \(match.dateLabel) · 5-hour \(when)\(used)"
        } else {
            eventsHighlight = nil
            eventsCaption = "Codex · 5-hour \(when) · No saved weekly curve for this window"
        }
    }

    func windowContaining(_ date: Date, meter: PaceHistoryMeterId) -> HistoryWindow? {
        windows(for: meter).first { window in
            let end = window.end ?? .distantFuture
            return window.id.start <= date && date <= end
        }
    }

    func windowMatching(periodStart: Date, meter: PaceHistoryMeterId) -> HistoryWindow? {
        windows(for: meter).first {
            CodexWindowObservationClassifier.anchorsMatch($0.id.start, periodStart)
        } ?? windows(for: meter).first {
            abs($0.id.start.timeIntervalSince(periodStart)) < 120
        }
    }

    /// Codex weekly history windows newest-first (Events 5h grouping + soft bands).
    func codexWeeklyWindows() -> [HistoryWindow] {
        windows.filter { isCodexWeekly($0) }
    }

    func weeklyWindowOverlapping(_ interval: DateInterval) -> HistoryWindow? {
        codexWeeklyWindows().first { window in
            let end = window.end ?? .distantFuture
            return window.id.start < interval.end && end > interval.start
        }
    }

    private func isCodexWeekly(_ window: HistoryWindow) -> Bool {
        guard case .codex = window.id.meter else { return false }
        return window.kindLabel == "Weekly" || window.meterName.contains("Weekly")
    }

    /// True when the browsed Events curve is a Codex weekly period that can host 5h bands.
    var browsedCodexWeekly: HistoryWindow? {
        guard mode == .events, let id = browsedWindow, let window = window(id) else { return nil }
        return isCodexWeekly(window) ? window : nil
    }

    /// Cursor Models / Other window under Events (discrepancy soft bands + grouping).
    var browsedCursorFamily: HistoryWindow? {
        guard mode == .events, let id = browsedWindow, let window = window(id) else { return nil }
        switch window.id.meter {
        case .cursor, .other: return window
        default: return nil
        }
    }

    /// Cursor Models then Other windows newest-first (Events discrepancy grouping).
    func cursorFamilyWindows() -> [HistoryWindow] {
        windows(for: .cursor) + windows(for: .other)
    }

    /// Display span for the amber reset band on `window` (elapsed %).
    /// Mid-window: bracketing-reading uncertainty, minimum-width floored.
    /// Early-window: last plotted reading of the old window → first plotted reading
    /// of the successor window, unfloored (compact traces contribute their
    /// grid-reconstructed plotted timestamps — display only, evidence unchanged);
    /// falls back to the event's recorded boundary when a trace is unavailable.
    func resetBoundaryDisplaySpan(_ event: HistoryResetEvent, in window: HistoryWindow) -> (lo: Double, hi: Double)? {
        switch event {
        case .midWindow(let reset):
            let span = reset.uncertaintyElapsedSpan
            return (span.lo, max(span.hi, span.lo + 1.5))
        case .earlyWindow(let reset):
            if let gap = earlyWindowReadingGapSpan(reset, in: window) {
                return gap.hi > gap.lo ? gap : (gap.lo, gap.lo + 1.5)
            }
            guard let span = reset.boundaryElapsedSpan else { return nil }
            return (span.lo, max(span.hi, span.lo + 1.5))
        }
    }

    private func earlyWindowReadingGapSpan(_ reset: CodexEarlyWindowReset, in window: HistoryWindow) -> (lo: Double, hi: Double)? {
        guard let lastOld = window.trace?.last,
              let successor = windowMatching(periodStart: reset.newStart, meter: reset.meterId),
              successor.id != window.id,
              let firstNew = successor.trace?.readings.first else { return nil }
        return reset.readingGapElapsedSpan(
            lastOldReading: lastOld.timestamp, firstNewReading: firstNew.timestamp
        )
    }

    private func elapsedPercent(at date: Date, in window: HistoryWindow) -> Double? {
        let end = window.end ?? window.trace?.last.timestamp
        guard let end, end > window.id.start else { return nil }
        let fraction = date.timeIntervalSince(window.id.start) / end.timeIntervalSince(window.id.start)
        guard fraction.isFinite else { return nil }
        return min(100, max(0, fraction * 100))
    }

    private func meterDisplayName(_ meter: PaceHistoryMeterId) -> String {
        switch meter {
        case .cursor: return "Cursor Models"
        case .other: return "Other Models"
        case .grok: return "Grok Bot"
        case .codex(let id):
            return id == "codex.primary" ? "Codex · 5-hour"
                : id == "codex.secondary" ? "Codex · Weekly" : id
        }
    }

    func reload(from store: PaceHistorySampleStore, accountID: String?, includesCodex: Bool,
                codexWindowResets: [CodexEarlyWindowReset] = []) {
        let active = store.activeSeries(accountID: accountID)
        let defaultOrder: [PaceHistoryMeterId] = [.cursor, .other, .grok, .codex("codex.secondary"), .codex("codex.primary")]
        let additional = Set(active.keys).union(store.archivedMeters(accountID: accountID))
            .subtracting(defaultOrder).sorted { $0.rawValue < $1.rawValue }
        let loaded = (defaultOrder + additional).flatMap { meter -> [HistoryWindow] in
            let owner: String?
            if case .codex = meter {
                guard includesCodex else { return [] }
                owner = accountID
            } else {
                owner = nil
            }

            var periods: [HistoryWindow] = []
            if let samples = active[meter], let last = samples.last {
                let end = last.periodEnd ?? PaceHistoryTipPresentation.periodAnchor(from: samples).map {
                    $0.periodStart.addingTimeInterval($0.periodDuration)
                }
                periods.append(HistoryWindow(
                    id: .init(meter: meter, start: last.periodStart, accountID: owner),
                    end: end, current: true, compact: false, loadReadings: { samples }
                ))
            }
            for period in store.archivedPeriods(for: meter, accountID: owner) {
                let matches = codexWindowResets.filter {
                    $0.meterId == meter && $0.accountID == owner
                        && CodexWindowObservationClassifier.anchorsMatch($0.periodStart, period.start)
                }
                let reset = matches.first(where: { $0.evidence == .observed }) ?? matches.first
                periods.append(HistoryWindow(
                    id: .init(meter: meter, start: period.start, accountID: owner),
                    end: reset?.scheduledEnd ?? period.end, current: false,
                    compact: !period.fullResolution, earlyReset: reset?.evidence
                ) {
                    store.archivedSeries(for: meter, startingAt: period.start, accountID: owner)
                })
            }
            return periods
        }
        windowsByMeter = Dictionary(grouping: loaded, by: { $0.id.meter })
        meterIDs = (defaultOrder + additional).filter { windowsByMeter[$0] != nil }
        windowsByID = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
        curves.removeAll { window($0.window) == nil }
        windows = loaded

        if let pendingEventsApply {
            pendingEventsApply()
            return
        }
        if let selection = browsedWindow, window(selection) != nil { return }
        browsedWindow = loaded.first { $0.meterName == "Codex · Weekly" && $0.current }?.id ?? loaded.first?.id
    }
}
