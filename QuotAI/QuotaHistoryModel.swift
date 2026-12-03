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
    private let loadReadings: () -> [PaceHistorySample]
    lazy var trace = Trace(samples: loadReadings())

    init(id: ID, end: Date?, current: Bool, compact: Bool, loadReadings: @escaping () -> [PaceHistorySample]) {
        self.id = id
        self.end = end
        self.current = current
        self.compact = compact
        self.loadReadings = loadReadings
    }

    var dateLabel: String {
        let format = Date.FormatStyle.dateTime.day().month(.abbreviated)
        let start = id.start.formatted(format.hour().minute())
        guard let end else { return id.start.formatted(format.year().hour().minute()) }
        let endFormat = end.timeIntervalSince(id.start) > 24 * 3600 ? format.year() : format.year().hour().minute()
        return start + " – " + end.formatted(endFormat)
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

    var periodLabel: String { current ? "Current" : compact ? "Archived" : "Previous" }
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
    enum Mode: String, CaseIterable { case history = "History", compare = "Compare" }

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

    private var windowsByMeter: [PaceHistoryMeterId: [HistoryWindow]] = [:]
    private var windowsByID: [HistoryWindow.ID: HistoryWindow] = [:]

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

    func reload(from store: PaceHistorySampleStore, accountID: String?, includesCodex: Bool) {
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
                periods.append(HistoryWindow(
                    id: .init(meter: meter, start: period.start, accountID: owner),
                    end: period.end, current: false, compact: !period.fullResolution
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

        if let selection = browsedWindow, window(selection) != nil { return }
        browsedWindow = loaded.first { $0.meterName == "Codex · Weekly" && $0.current }?.id ?? loaded.first?.id
    }
}
