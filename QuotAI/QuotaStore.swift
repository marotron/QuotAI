import AppKit
import Combine
import Foundation
import QuotAICore
import SwiftUI

@MainActor
final class QuotaStore: ObservableObject {
    enum RefreshScope: Equatable {
        case all
        case cursor
        case grok

        fileprivate var paceFamilies: [PaceAlertFamily] {
            switch self {
            case .all: return [.cursor, .grok]
            case .cursor: return [.cursor]
            case .grok: return [.grok]
            }
        }
    }

    @Published var cursorModels = QuotaMeter(name: "Cursor Models")
    @Published var otherModels = QuotaMeter(name: "Other Models", isUnavailable: true)
    @Published var grokBot = QuotaMeter(name: "Grok Bot", isUnavailable: true)
    /// Sign-in failure. Greys the Cursor/Grok menu-bar dials until re-auth works.
    @Published var authError: String?
    private(set) var authOutageID = UUID()
    /// Last fetch failed. Shown in the menu; the rings stay up with the previous meters.
    @Published var refreshError: String?
    /// Keep each family's last failed reading distinct across scoped refreshes and retries.
    @Published private(set) var failedQuotaFamilies: Set<PaceAlertFamily> = []
    @Published var isRefreshing = false
    /// True for the full coordinated Refresh All operation, including Codex.
    @Published private(set) var isRefreshingAll = false
    /// Which family (or `.all`) is mid-refresh; drives badge spin without blanking the status row.
    @Published private(set) var refreshingScope: RefreshScope?
    @Published var lastCursorRefreshed: Date?
    @Published var lastGrokRefreshed: Date?
    /// Dropdown + menu-bar reset countdown. Moves at most once a minute.
    @Published private(set) var displayClock = Date()
    /// Bumps when pace-history samples are written so the window panel can redraw.
    @Published private(set) var paceHistoryEpoch = 0
    @Published private(set) var codexHistoryError: String?
    /// Closed Codex 5h→7d ratio records (newest last); never cleared on disconnect.
    @Published private(set) var fiveHourWeeklyRatioRecords: [CodexFiveHourWeeklyRatioRecord] = []
    /// Current billing-period detector events, published for the panel.
    @Published private(set) var cursorDiscrepancyEvents: [CursorDiscrepancyEvent] = []
    /// Active Cursor catalog deal badges from the last successful check, for the panel.
    @Published private var catalogDeals: [CursorModelDeal] = []
    private var withdrawnDeals: [CursorModelDeal] = []
    var cursorModelDeals: [CursorModelDeal] {
        catalogDeals.filter { CursorModelDealMatcher.isActiveFreeDeal($0, now: displayClock) }
    }
    /// Mid-window used-% cliff events (detect → persist → surface only).
    @Published private(set) var midWindowQuotaResetEvents: [MidWindowQuotaResetEvent] = []
    /// Overlapping Codex weekly schedules, with evidence kept distinct from certainty.
    @Published private(set) var codexEarlyWindowResets: [CodexEarlyWindowReset] = []

    let paceHistoryStore: PaceHistorySampleStore
    let fiveHourWeeklyRatioStore: CodexFiveHourWeeklyRatioStore
    let windowObservationStore: CodexWindowObservationStore
    let midWindowQuotaResetStore: MidWindowQuotaResetStore
    private let fiveHourWeeklyRatioTracker = CodexFiveHourWeeklyRatioTracker()
    let codex: CodexQuotaStore
    private var codexChanges: AnyCancellable?
    let cursorActivityStore: CursorActivityStore
    private let cursorLogActivityReader: CursorLogActivityReader
    private let catalogSnapshotStore: CursorCatalogSnapshotStore

    #if PANEL_PREVIEW
        /// Set only by the design-preview initializer; short-circuits every fetch path so
        /// the preview app stays look-only. Compiled out of production builds.
        private let isPreview: Bool
    #endif

    private var pollTimer: Timer?
    private var displayClockTimer: Timer?
    private var pollActivity: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    /// Next scheduled poll fire; minute clock reschedules when the planner moves this.
    private var scheduledPollFire: Date?

    static let pollIntervalChoices = [5, 10, 15, 30, 60]
    /// Menu tag for the dynamic schedule. Not stored as `pollIntervalMinutes`.
    static let dynamicRefreshTag = 0
    private static let pollIntervalKey = "pollIntervalMinutes"
    private static let dynamicRefreshKey = "dynamicRefresh"
    private static let refreshScheduleKey = "refreshSchedule"
    private static let discrepancyDetectionKey = "detectCursorUsageDiscrepancies"
    private static let discrepancyNotificationsKey = "notifyCursorUsageDiscrepancies"
    private static let discrepancyNotificationSignatureKey = "cursorDiscrepancyNotificationSignature"
    private static let modelDealDetectionKey = "detectCursorModelDeals"
    private static let modelDealNotificationsKey = "notifyCursorModelDeals"
    private static let modelDealNotifiedSignaturesKey = "cursorModelDealNotifiedSignatures"
    private static let modelDealLastCheckKey = "cursorModelDealLastCheckAt"

    struct ThresholdRule: Codable, Equatable {
        var enabled = false
        var percent = 90
        var minutes = 1
    }

    private static let quotaHistoryRecordingKey = "recordQuotaHistory"
    private static let previousQuotaResolutionKey = "keepPreviousQuotaWindowFullResolution"
    private static let quotaHistoryResumedAtKey = "quotaHistoryRecordingResumedAt"

    @Published var recordQuotaHistory = UserDefaults.standard.object(forKey: quotaHistoryRecordingKey) as? Bool ?? true {
        didSet {
            guard recordQuotaHistory != oldValue else { return }
            UserDefaults.standard.set(recordQuotaHistory, forKey: Self.quotaHistoryRecordingKey)
            if recordQuotaHistory {
                quotaHistoryResumedAt = Date()
                UserDefaults.standard.set(quotaHistoryResumedAt, forKey: Self.quotaHistoryResumedAtKey)
            } else {
                fiveHourWeeklyRatioTracker.abandonOpenPeriod()
                discrepancyDetectorTask?.cancel()
            }
        }
    }

    @Published var keepPreviousQuotaWindowFullResolution =
        UserDefaults.standard.object(forKey: previousQuotaResolutionKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(keepPreviousQuotaWindowFullResolution, forKey: Self.previousQuotaResolutionKey)
        }
    }

    private var quotaHistoryResumedAt = UserDefaults.standard.object(forKey: quotaHistoryResumedAtKey) as? Date

    @Published var quietHoursEnabled = UserDefaults.standard.bool(forKey: "quietHoursEnabled") {
        didSet { UserDefaults.standard.set(quietHoursEnabled, forKey: "quietHoursEnabled"); startPolling(refreshNow: false) }
    }
    @Published var quietStartMinute = (UserDefaults.standard.object(forKey: "quietStartMinute") as? Int) ?? 1320 {
        didSet { UserDefaults.standard.set(quietStartMinute, forKey: "quietStartMinute"); startPolling(refreshNow: false) }
    }
    @Published var quietEndMinute = (UserDefaults.standard.object(forKey: "quietEndMinute") as? Int) ?? 420 {
        didSet { UserDefaults.standard.set(quietEndMinute, forKey: "quietEndMinute"); startPolling(refreshNow: false) }
    }
    @Published var refreshOnWake = (UserDefaults.standard.object(forKey: "refreshOnWake") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(refreshOnWake, forKey: "refreshOnWake") }
    }
    @Published var thresholdRules: [ThresholdRule] = {
        guard let data = UserDefaults.standard.data(forKey: "thresholdRefreshRules"),
              let rules = try? JSONDecoder().decode([ThresholdRule].self, from: data), [2, 3].contains(rules.count),
              rules.allSatisfy({ (1...60).contains($0.minutes) })
        else { return Array(repeating: ThresholdRule(), count: 2) }
        var normalized = rules.map { rule in
            var rule = rule
            rule.percent = min(max(rule.percent, 0), 99)
            return rule
        }
        if normalized.count == 3 {
            let enabled = normalized.prefix(2).filter { $0.enabled }
            var cursor = enabled.first ?? normalized[0]
            if !enabled.isEmpty {
                cursor.percent = enabled.map(\.percent).min() ?? cursor.percent
                cursor.minutes = enabled.map(\.minutes).min() ?? cursor.minutes
            }
            normalized = [cursor, normalized[2]]
        }
        if normalized != rules {
            UserDefaults.standard.set(try? JSONEncoder().encode(normalized), forKey: "thresholdRefreshRules")
        }
        return normalized
    }() {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(thresholdRules), forKey: "thresholdRefreshRules")
            if thresholdRules[0] != oldValue[0] {
                thresholdEnds[0] = nil
                thresholdEnds[1] = nil
            }
            if thresholdRules[1] != oldValue[1] { thresholdEnds[2] = nil }
            updateThresholds(now: Date())
            startPolling(refreshNow: false)
        }
    }
    private var thresholdEnds: [Date?] = {
        let stored = UserDefaults.standard.array(forKey: "thresholdRefreshEnds") as? [Double] ?? []
        guard stored.count == 3 else { return Array(repeating: nil, count: 3) }
        return stored.map { $0 > 0 ? Date(timeIntervalSince1970: $0) : nil }
    }()
    private var lastCursorAttempt: Date?
    private var lastGrokAttempt: Date?
    private var cursorRetryAfter: Date?
    private var grokRetryAfter: Date?

    private func updateThresholds(now: Date) {
        let meters = [cursorModels, otherModels, grokBot]
        for index in meters.indices {
            let rule = thresholdRules[index == 2 ? 1 : 0]
            if !rule.enabled || (thresholdEnds[index].map { $0 <= now } ?? false) {
                thresholdEnds[index] = nil
            }
            if let knownEnd = meters[index].periodEnd, let activeEnd = thresholdEnds[index], knownEnd != activeEnd {
                thresholdEnds[index] = nil
            }
            let fetched = index == 2 ? lastGrokRefreshed : lastCursorRefreshed
            if rule.enabled, let fetched, now.timeIntervalSince(fetched) <= 3600,
               let end = AutomaticRefreshPolicy.thresholdEnd(meter: meters[index], threshold: rule.percent, now: now) {
                thresholdEnds[index] = end
            }
        }
        UserDefaults.standard.set(thresholdEnds.map { $0?.timeIntervalSince1970 ?? 0 }, forKey: "thresholdRefreshEnds")
    }

    private func thresholdInterval(for family: RefreshFamily, now: Date) -> TimeInterval? {
        let indices = family == .cursor ? [0, 1] : [2]
        return indices.compactMap { index -> TimeInterval? in
            let rule = thresholdRules[family == .cursor ? 0 : 1]
            guard rule.enabled, let end = thresholdEnds[index], end > now else { return nil }
            return TimeInterval(rule.minutes * 60)
        }.min()
    }

    private func isQuiet(at now: Date) -> Bool {
        AutomaticRefreshPolicy.isQuiet(now: now, enabled: quietHoursEnabled,
                                       startMinute: quietStartMinute, endMinute: quietEndMinute)
    }

    private var detectorHasRecentTurn: Bool {
        guard discrepancyDetectionEnabled,
              let latest = cursorActivityStore.state.turns.last(where: { !$0.isOutsideCursorBilling })?.timestamp
        else {
            return false
        }
        return Date() <= latest.addingTimeInterval(CursorDiscrepancyReconciler.graceWindow)
    }

    /// Fixed auto-refresh interval, kept so turning Dynamic off restores it.
    @Published var pollIntervalMinutes: Int {
        didSet {
            guard pollIntervalMinutes != oldValue else { return }
            UserDefaults.standard.set(pollIntervalMinutes, forKey: Self.pollIntervalKey)
            if !dynamicRefresh {
                startPolling(refreshNow: false)
            }
        }
    }

    /// When set, cadence comes from `refreshSchedule` instead of `pollIntervalMinutes`.
    @Published var dynamicRefresh: Bool {
        didSet {
            guard dynamicRefresh != oldValue else { return }
            UserDefaults.standard.set(dynamicRefresh, forKey: Self.dynamicRefreshKey)
            startPolling(refreshNow: false)
        }
    }

    @Published var refreshSchedule: RefreshSchedule {
        didSet {
            guard refreshSchedule != oldValue else { return }
            guard let data = try? JSONEncoder().encode(refreshSchedule) else { return }
            let stored = RefreshSchedule.fromStoredJSON(data)
            if stored != refreshSchedule {
                refreshSchedule = stored
                return
            }
            UserDefaults.standard.set(data, forKey: Self.refreshScheduleKey)
            if dynamicRefresh {
                startPolling(refreshNow: false)
            }
        }
    }

    @Published var discrepancyDetectionEnabled: Bool {
        didSet {
            guard discrepancyDetectionEnabled != oldValue else { return }
            UserDefaults.standard.set(discrepancyDetectionEnabled, forKey: Self.discrepancyDetectionKey)
            if discrepancyDetectionEnabled,
               UserDefaults.standard.object(forKey: Self.discrepancyNotificationsKey) == nil {
                discrepancyNotificationsEnabled = true
            }
            if discrepancyDetectionEnabled {
                Task { await refresh(.cursor) }
            }
            startPolling(refreshNow: false)
        }
    }

    @Published var discrepancyNotificationsEnabled: Bool {
        didSet {
            guard discrepancyNotificationsEnabled != oldValue else { return }
            UserDefaults.standard.set(discrepancyNotificationsEnabled, forKey: Self.discrepancyNotificationsKey)
        }
    }

    /// Opt-in hourly picker-catalog check for new models and deal badges.
    @Published var cursorModelDealsEnabled: Bool {
        didSet {
            guard cursorModelDealsEnabled != oldValue else { return }
            UserDefaults.standard.set(cursorModelDealsEnabled, forKey: Self.modelDealDetectionKey)
            if cursorModelDealsEnabled {
                requestModelDealCheckWithAuthorization()
            }
        }
    }

    @Published var cursorModelDealNotificationsEnabled: Bool {
        didSet {
            guard cursorModelDealNotificationsEnabled != oldValue else { return }
            UserDefaults.standard.set(cursorModelDealNotificationsEnabled, forKey: Self.modelDealNotificationsKey)
            if cursorModelDealNotificationsEnabled, cursorModelDealsEnabled {
                requestModelDealCheckWithAuthorization()
            }
        }
    }

    /// Ask for notification permission while Settings is frontmost (a
    /// background launch gets no prompt), then force a check so a pending
    /// deal notifies immediately after permission is granted.
    private func requestModelDealCheckWithAuthorization() {
        forceModelDealCheckOnNextRefresh = true
        Task { [weak self] in
            _ = await NotificationAlertService.requestAuthorizationIfNeeded()
            await self?.refresh(.cursor)
        }
    }

    /// Picker tag: `dynamicRefreshTag` or a fixed minute choice.
    var refreshEveryTag: Int {
        get { dynamicRefresh ? Self.dynamicRefreshTag : pollIntervalMinutes }
        set {
            if newValue == Self.dynamicRefreshTag {
                dynamicRefresh = true
            } else if Self.pollIntervalChoices.contains(newValue) {
                if pollIntervalMinutes != newValue {
                    pollIntervalMinutes = newValue
                }
                dynamicRefresh = false
            }
        }
    }

    func refreshEveryBinding() -> Binding<Int> {
        Binding(
            get: { self.refreshEveryTag },
            set: { self.refreshEveryTag = $0 }
        )
    }

    /// Menu + Settings status line (24-hour times).
    var lastRefreshStatusLine: String {
        LastRefreshStatus.line(
            cursor: lastCursorRefreshed,
            grok: lastGrokRefreshed,
            isRefreshing: isRefreshing,
            formatTime: { LastRefreshStatus.format24Hour($0) }
        )
    }

    init() {
        let preview = PreviewEnvironment.isRunningForPreviews
        let temporary = preview ? FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) : nil
        codex = CodexQuotaStore(preview: preview)
        #if PANEL_PREVIEW
            isPreview = false
        #endif
        paceHistoryStore = PaceHistorySampleStore(fileURL: temporary?.appendingPathComponent(PaceHistorySampleStore.defaultFileURL.lastPathComponent) ?? PaceHistorySampleStore.defaultFileURL)
        fiveHourWeeklyRatioStore = CodexFiveHourWeeklyRatioStore(fileURL: temporary?.appendingPathComponent(CodexFiveHourWeeklyRatioStore.defaultFileURL.lastPathComponent) ?? CodexFiveHourWeeklyRatioStore.defaultFileURL)
        windowObservationStore = CodexWindowObservationStore(fileURL: temporary?.appendingPathComponent(CodexWindowObservationStore.defaultFileURL.lastPathComponent) ?? CodexWindowObservationStore.defaultFileURL)
        midWindowQuotaResetStore = MidWindowQuotaResetStore(fileURL: temporary?.appendingPathComponent(MidWindowQuotaResetStore.defaultFileURL.lastPathComponent) ?? MidWindowQuotaResetStore.defaultFileURL)
        _ = try? fiveHourWeeklyRatioStore.purgePeakZeroArtifacts()
        fiveHourWeeklyRatioRecords = fiveHourWeeklyRatioStore.records
        _ = try? midWindowQuotaResetStore.recoverRetainedHistory(from: paceHistoryStore)
        let resetPeriods = paceHistoryStore.retainedResetPeriods(observations: windowObservationStore.allRecords())
        if let accountID = codex.activeAccountID {
            try? midWindowQuotaResetStore.adoptLegacyCodexEvents(accountID: accountID, matchingPeriods: resetPeriods)
        }
        _ = try? midWindowQuotaResetStore.mergeWindowEvents(CodexEarlyWindowResetDetector.events(in: resetPeriods))
        try? midWindowQuotaResetStore.retain(matchingPeriods: resetPeriods.map { ($0.meterId, $0.accountID, $0.start) })
        midWindowQuotaResetEvents = midWindowQuotaResetStore.allEvents()
        codexEarlyWindowResets = midWindowQuotaResetStore.allWindowEvents()
        cursorActivityStore = CursorActivityStore(fileURL: temporary?.appendingPathComponent(CursorActivityStore.defaultFileURL.lastPathComponent) ?? CursorActivityStore.defaultFileURL)
        cursorLogActivityReader = CursorLogActivityReader()
        catalogSnapshotStore = temporary.map { CursorCatalogSnapshotStore(directoryURL: $0) } ?? CursorCatalogSnapshotStore.applicationSupportStore()
        let stored = UserDefaults.standard.integer(forKey: Self.pollIntervalKey)
        pollIntervalMinutes = Self.pollIntervalChoices.contains(stored) ? stored : 10
        dynamicRefresh = UserDefaults.standard.bool(forKey: Self.dynamicRefreshKey)
        if let data = UserDefaults.standard.data(forKey: Self.refreshScheduleKey) {
            refreshSchedule = RefreshSchedule.fromStoredJSON(data)
        } else {
            refreshSchedule = .default
        }
        discrepancyDetectionEnabled = UserDefaults.standard.bool(forKey: Self.discrepancyDetectionKey)
        discrepancyNotificationsEnabled = UserDefaults.standard.object(forKey: Self.discrepancyNotificationsKey) == nil
            || UserDefaults.standard.bool(forKey: Self.discrepancyNotificationsKey)
        cursorModelDealsEnabled = UserDefaults.standard.bool(forKey: Self.modelDealDetectionKey)
        cursorModelDealNotificationsEnabled = UserDefaults.standard.object(forKey: Self.modelDealNotificationsKey) == nil
            || UserDefaults.standard.bool(forKey: Self.modelDealNotificationsKey)
        let savedCatalog = catalogSnapshotStore.loadSnapshot()
        catalogDeals = savedCatalog?.activeDeals ?? []
        withdrawnDeals = savedCatalog?.withdrawnDeals ?? []
        if discrepancyDetectionEnabled {
            cursorDiscrepancyEvents = cursorActivityStore.state.events
        }
        codexChanges = codex.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        codex.onScheduleChange = { [weak self] in self?.restartPollingIfFireChanged() }
        codex.onHistoryReset = { [weak self] in
            guard let self else { return }
            self.fiveHourWeeklyRatioTracker.abandonOpenPeriod()
            try self.paceHistoryStore.removeCodexHistory()
            try self.windowObservationStore.removeAll()
            try self.reconcileResetHistory()
            self.paceHistoryEpoch &+= 1
        }
        codex.onHistorySample = { [weak self] windows, accountID, stamp in
            self?.recordCodexHistory(windows, accountID: accountID, at: stamp)
        }
        // Canvas previews host the real app: no polling, timers, credential
        // reads or network while a preview is on screen (see PreviewEnvironment).
        if !PreviewEnvironment.isRunningForPreviews {
            startPolling(refreshNow: true)
            startDisplayClock()
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.refreshOnWake else { return }
                await self.refresh(.all)
            }
        }
    }

    #if PANEL_PREVIEW
        /// Design-preview store: believable meters and history for the panel preview app.
        /// No timers, no network, no keychain; history goes to a throwaway temp file so the
        /// real app's `pace-history.json` is never touched.
        init(previewHistoryFileURL: URL) {
            codex = CodexQuotaStore(preview: true)
            isPreview = true
            paceHistoryStore = PaceHistorySampleStore(fileURL: previewHistoryFileURL)
            fiveHourWeeklyRatioStore = CodexFiveHourWeeklyRatioStore(
                fileURL: previewHistoryFileURL.deletingLastPathComponent()
                    .appendingPathComponent("codex-5h-weekly-ratio.json")
            )
            windowObservationStore = CodexWindowObservationStore(
                fileURL: previewHistoryFileURL.deletingLastPathComponent()
                    .appendingPathComponent("codex-window-observations.json")
            )
            midWindowQuotaResetStore = MidWindowQuotaResetStore(
                fileURL: previewHistoryFileURL.deletingLastPathComponent()
                    .appendingPathComponent("mid-window-quota-resets.json")
            )
            _ = try? fiveHourWeeklyRatioStore.purgePeakZeroArtifacts()
            fiveHourWeeklyRatioRecords = fiveHourWeeklyRatioStore.records
            midWindowQuotaResetEvents = midWindowQuotaResetStore.allEvents()
            codexEarlyWindowResets = midWindowQuotaResetStore.allWindowEvents()
            cursorActivityStore = CursorActivityStore(
                fileURL: previewHistoryFileURL.deletingLastPathComponent().appendingPathComponent("cursor-activity.json")
            )
            cursorLogActivityReader = CursorLogActivityReader()
            catalogSnapshotStore = CursorCatalogSnapshotStore(
                directoryURL: previewHistoryFileURL.deletingLastPathComponent()
            )
            cursorModelDealsEnabled = false
            cursorModelDealNotificationsEnabled = true
            pollIntervalMinutes = 10
            dynamicRefresh = false
            refreshSchedule = .default
            discrepancyDetectionEnabled = false
            discrepancyNotificationsEnabled = true

            let now = Date()
            codex.seedPanelPreview(now: now)
            let periodStart = Calendar.current.date(byAdding: .day, value: -25, to: now) ?? now
            let periodEnd = Calendar.current.date(byAdding: .day, value: 5, to: now) ?? now
            // Tweak these to exercise panel states: on-corridor / under / exhausted.
            cursorModels = QuotaMeter(
                name: "Cursor Models",
                percentUsed: 72,
                periodStart: periodStart,
                periodEnd: periodEnd
            )
            otherModels = QuotaMeter(
                name: "Other Models",
                percentUsed: 45,
                periodStart: periodStart,
                periodEnd: periodEnd
            )
            grokBot = QuotaMeter(
                name: "Grok Bot",
                percentUsed: 104,
                periodStart: periodStart,
                periodEnd: periodEnd
            )
            lastCursorRefreshed = now.addingTimeInterval(-4 * 60)
            lastGrokRefreshed = now.addingTimeInterval(-4 * 60)
            Self.seedPreviewHistory(
                into: paceHistoryStore,
                periodStart: periodStart,
                periodEnd: periodEnd
            )
            let codexSamples = codex.windows.flatMap { window -> [PaceHistorySample] in
                guard let end = window.resetsAt, let duration = window.duration,
                      let used = window.usedPercent else { return [] }
                let start = end.addingTimeInterval(-duration)
                let elapsed = max(0, min(1, now.timeIntervalSince(start) / duration))
                return (0..<8).map { step in
                    let t = Double(step) / 7
                    return PaceHistorySample(meterId: .codex(window.id), usedPct: used * t,
                        elapsedPct: elapsed * t * 100,
                        timestamp: start.addingTimeInterval(duration * elapsed * t), periodStart: start, periodEnd: end)
                }
            }
            if let weekly = CodexFiveHourWeeklyRatioWindows.weeklyWindow(from: codex.windows),
               let duration = weekly.duration, let end = weekly.resetsAt {
                let boundary = end.addingTimeInterval(-duration)
                let earlyResetPreview = ProcessInfo.processInfo.arguments.contains("--early-window-reset")
                let priorEnd = earlyResetPreview ? boundary.addingTimeInterval(6 * 86_400) : boundary
                let start = priorEnd.addingTimeInterval(-duration)
                var prior = weekly
                prior.resetsAt = priorEnd
                var rollover = CodexFiveHourWeeklyRatioWindows.selectPair(from: codex.windows)?.short
                rollover?.resetsAt = boundary.addingTimeInterval(3 * 3600)
                rollover?.usedPercent = 84
                let times = earlyResetPreview
                    ? [start.addingTimeInterval(60), start.addingTimeInterval(3600),
                       boundary.addingTimeInterval(-7_800), boundary.addingTimeInterval(-120)]
                    : [start.addingTimeInterval(60), start.addingTimeInterval(duration * 0.6),
                       boundary.addingTimeInterval(-7_800), boundary.addingTimeInterval(-120)]
                let readings = zip(times, [8.0, 44.0, 62.0, 70.0]).compactMap { stamp, used in
                    var window = prior
                    window.usedPercent = used
                    return window.paceHistorySample(at: stamp)
                }
                try? paceHistoryStore.append(contentsOf: readings)
                let observed = [prior] + [rollover].compactMap { $0 }
                _ = try? windowObservationStore.observe(windows: observed, accountID: nil,
                    at: boundary.addingTimeInterval(-120))
                _ = try? windowObservationStore.observe(windows: [weekly], accountID: nil, at: now)
                let firstNewWeekSample = PaceHistorySample(meterId: .codex(weekly.id), usedPct: 4,
                    elapsedPct: 2 * 3600 / duration * 100, timestamp: boundary.addingTimeInterval(2 * 3600),
                    periodStart: boundary, periodEnd: end)
                try? paceHistoryStore.append(contentsOf: (codexSamples + [firstNewWeekSample])
                    .sorted { $0.timestamp < $1.timestamp })
                if earlyResetPreview { try? reconcileResetHistory() }
                codex.trackFiveHourWeeklyRatio = true
            } else {
                try? paceHistoryStore.append(contentsOf: codexSamples)
            }
            codexChanges = codex.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        }

        /// One gentle ramp per series so the chart well shows three trajectories.
        private static func seedPreviewHistory(
            into store: PaceHistorySampleStore,
            periodStart: Date,
            periodEnd: Date
        ) {
            let finals: [(id: PaceHistoryMeterId, usedPct: Double)] = [
                (.cursor, 72), (.other, 45), (.grok, 104)
            ]
            let duration = periodEnd.timeIntervalSince(periodStart)
            var batch: [PaceHistorySample] = []
            for (id, final) in finals {
                let count = 16
                for step in 0..<count {
                    let t = Double(step) / Double(count - 1)
                    // Ease-in ramp toward the meter's current used %.
                    let used = final * (0.15 + 0.85 * t * t)
                    batch.append(
                        PaceHistorySample(
                            meterId: id,
                            usedPct: min(used, final),
                            elapsedPct: t * 83.3, // 25 of 30 days elapsed
                            timestamp: periodStart.addingTimeInterval(t * duration * 0.83),
                            periodStart: periodStart
                        )
                    )
                }
            }
            try? store.append(contentsOf: batch)
        }
    #endif

    deinit {
        pollTimer?.invalidate()
        displayClockTimer?.invalidate()
        if let pollActivity { ProcessInfo.processInfo.endActivity(pollActivity) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    /// Align the countdown to now. Used when the menu opens, between minute ticks.
    func snapDisplayClock() {
        displayClock = Date()
    }

    /// Next fire is the following wall-clock minute, then every 60s, including while a menu is tracking.
    private func startDisplayClock() {
        displayClockTimer?.invalidate()
        let timer = Timer(fire: Self.nextMinute(), interval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.displayClock = Date()
                self?.restartPollingIfFireChanged()
            }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        displayClockTimer = timer
    }

    private static func nextMinute(after now: Date = Date()) -> Date {
        let seconds = now.timeIntervalSince1970
        let boundary = ceil(seconds / 60) * 60
        let fire = boundary <= seconds + 0.05 ? boundary + 60 : boundary
        return Date(timeIntervalSince1970: fire)
    }

    /// One-shot timer to the planner’s next fire; Dynamic may refresh only due families.
    private func startPolling(refreshNow: Bool) {
        if let pollActivity {
            ProcessInfo.processInfo.endActivity(pollActivity)
            self.pollActivity = nil
        }

        pollActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep],
            reason: "QuotAI quota polling"
        )

        scheduleNextPoll()

        if refreshNow {
            Task { await self.refresh(.all) }
        }
    }

    private func scheduleNextPoll() {
        pollTimer?.invalidate()
        let now = Date()
        let fire = plannerNextFire(now: now)
        scheduledPollFire = fire
        let delay = max(1, fire.timeIntervalSince(now))
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                await self?.handlePollTimer()
            }
        }
        timer.tolerance = min(30, delay * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func handlePollTimer() async {
        let now = Date()
        guard !isQuiet(at: now) else { scheduleNextPoll(); return }
        let codexDue = codex.nextFire(normal: codexNormalInterval(now: now), now: now) <= now
        var due = plannerDueFamilies(now: now, automatic: true)
        if !dynamicRefresh, thresholdInterval(for: .cursor, now: now) == nil,
           thresholdInterval(for: .grok, now: now) == nil, !due.isEmpty {
            due = RefreshFamily.allCases.filter { family in
                let retry = family == .cursor ? cursorRetryAfter : grokRetryAfter
                return retry.map { $0 <= now } ?? true
            }
        }
        if detectorHasRecentTurn && (cursorRetryAfter.map { $0 <= now } ?? true) && !due.contains(.cursor) {
            due.append(.cursor)
        }
        let scope: RefreshScope?
        if due.contains(.cursor) && due.contains(.grok) { scope = .all }
        else if due.contains(.cursor) { scope = .cursor }
        else if due.contains(.grok) { scope = .grok }
        else { scope = nil }
        if let scope {
            if scope != .grok { lastCursorAttempt = now }
            if scope != .cursor { lastGrokAttempt = now }
            await refresh(scope, includeCodex: false)
            let failed = refreshError != nil || authError != nil
            let retry = failed ? Date().addingTimeInterval(300) : nil
            if scope != .grok { cursorRetryAfter = retry }
            if scope != .cursor { grokRetryAfter = retry }
        }
        if codexDue { await codex.refresh(automatic: true) }
        scheduleNextPoll()
    }

    private var cursorPeriodEnds: [Date] {
        [cursorModels.periodEnd, otherModels.periodEnd].compactMap { $0 }
    }

    private var grokPeriodEnds: [Date] {
        [grokBot.periodEnd].compactMap { $0 }
    }

    private func latest(_ first: Date?, _ second: Date?) -> Date? {
        [first, second].compactMap { $0 }.max()
    }

    private func isExhaustedWaiting(_ family: RefreshFamily, now: Date) -> Bool {
        switch family {
        case .cursor:
            return ExhaustedQuotaRefresh.isWaiting(meters: [cursorModels, otherModels], now: now)
        case .grok:
            return ExhaustedQuotaRefresh.isWaiting(meters: [grokBot], now: now)
        }
    }

    private func exhaustedForcedInterval(for family: RefreshFamily, now: Date) -> TimeInterval? {
        isExhaustedWaiting(family, now: now) ? ExhaustedQuotaRefresh.intervalWhileExhausted : nil
    }

    private func plannerDueFamilies(now: Date, automatic: Bool = false) -> [RefreshFamily] {
        var due = RefreshPlanner.dueFamilies(
            dynamic: dynamicRefresh, fixedMinutes: pollIntervalMinutes, schedule: refreshSchedule,
            cursorPeriodEnds: cursorPeriodEnds, grokPeriodEnds: grokPeriodEnds,
            lastCursor: automatic ? latest(lastCursorAttempt, lastCursorRefreshed) : lastCursorRefreshed,
            lastGrok: automatic ? latest(lastGrokAttempt, lastGrokRefreshed) : lastGrokRefreshed,
            now: now, cursorOverride: thresholdInterval(for: .cursor, now: now),
            grokOverride: thresholdInterval(for: .grok, now: now),
            cursorForced: exhaustedForcedInterval(for: .cursor, now: now),
            grokForced: exhaustedForcedInterval(for: .grok, now: now)
        )
        if automatic {
            for family in RefreshFamily.allCases where !due.contains(family) {
                guard periodResetDue(family, now: now) else { continue }
                due.append(family)
            }
            due = due.filter { family in
                let retry = family == .cursor ? cursorRetryAfter : grokRetryAfter
                return retry.map { $0 <= now } ?? true
            }
        }
        return due
    }

    private func plannerNextFire(now: Date) -> Date {
        if isQuiet(at: now) { return now.addingTimeInterval(60) }
        func fire(_ family: RefreshFamily) -> Date {
            let last = family == .cursor ? latest(lastCursorAttempt, lastCursorRefreshed) : latest(lastGrokAttempt, lastGrokRefreshed)
            let retry = family == .cursor ? cursorRetryAfter : grokRetryAfter
            let interval = pollIntervalSeconds(for: family, now: now)
            let planned = last.map { max(now, $0.addingTimeInterval(interval)) } ?? now
            let cadence = max(planned, retry ?? now)
            guard let anticipated = periodResetFire(family, now: now) else { return cadence }
            // Keep failed-request backoff; still beat a slower fixed/Dynamic due time.
            return min(cadence, max(anticipated, retry ?? anticipated))
        }
        let planned = min(fire(.cursor), fire(.grok), codex.nextFire(normal: codexNormalInterval(now: now), now: now))
        guard detectorHasRecentTurn else { return planned }
        return min(planned, max(now.addingTimeInterval(60), cursorRetryAfter ?? now))
    }

    private func periodResetFire(_ family: RefreshFamily, now: Date) -> Date? {
        let ends: [Date]
        let last: Date?
        switch family {
        case .cursor:
            ends = cursorPeriodEnds
            last = lastCursorRefreshed
        case .grok:
            ends = grokPeriodEnds
            last = lastGrokRefreshed
        }
        return PeriodResetRefresh.anticipatedFire(
            periodEnds: ends, lastSuccessfulRefresh: last, now: now
        )
    }

    private func periodResetDue(_ family: RefreshFamily, now: Date) -> Bool {
        guard let fire = periodResetFire(family, now: now) else { return false }
        return fire <= now
    }

    /// Minute clock and a finished fetch retune the timer without an extra request.
    private func restartPollingIfFireChanged() {
        let fire = plannerNextFire(now: Date())
        if let scheduledPollFire, abs(scheduledPollFire.timeIntervalSince(fire)) < 0.5 {
            return
        }
        scheduleNextPoll()
    }

    /// Pull families that are stale by their own interval (or never fetched).
    func refreshIfStale() async {
        let now = Date()
        let codexDue = codex.isStale(normal: codexNormalInterval(now: now), now: now)
        let due = plannerDueFamilies(now: Date())
        if due.contains(.cursor) && due.contains(.grok) {
            await refresh(.all, includeCodex: false)
        } else if due.contains(.cursor) {
            await refresh(.cursor)
        } else if due.contains(.grok) {
            await refresh(.grok)
        }
        if codexDue { await codex.refresh() }
    }

    func refresh(_ scope: RefreshScope = .all, forceReimport: Bool = false, includeCodex: Bool = true) async {
        #if PANEL_PREVIEW
            if isPreview {
                guard !isRefreshing else { return }
                isRefreshing = true
                refreshingScope = scope
                isRefreshingAll = scope == .all && includeCodex
                if scope == .all, includeCodex {
                    async let codexPreview: Void = codex.refresh()
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    await codexPreview
                } else {
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                }
                refreshingScope = nil
                isRefreshing = false
                isRefreshingAll = false
                return
            }
        #else
            // Xcode Canvas previews (main app target): look only — never read
            // credentials or touch the network from the preview host process.
            guard !PreviewEnvironment.isRunningForPreviews else { return }
        #endif
        if scope == .all, includeCodex {
            guard !isRefreshingAll else { return }
            isRefreshingAll = true
            defer { isRefreshingAll = false }
            async let codexFetch: Void = codex.refresh()
            await refresh(scope, forceReimport: forceReimport, includeCodex: false)
            await codexFetch
            return
        }
        guard !isRefreshing else { return }
        isRefreshing = true
        refreshingScope = scope
        if authError == nil { authOutageID = UUID() }
        refreshError = nil
        defer {
            isRefreshing = false
            refreshingScope = nil
        }

        do {
            try await fetchAndApply(scope: scope, forceReimport: forceReimport)
        } catch KeychainStore.StoreError.accessDenied {
            authError = "Keychain access denied — allow the macOS prompt, then re-auth"
        } catch CursorSessionRecovery.Failure.noSession {
            authError = "No Cursor session found — re-auth or paste token"
        } catch CursorVscdbImporter.ImportError.unreadableSession {
            authError = "Could not open Cursor’s saved session — sign in again in Cursor"
        } catch CursorVscdbImporter.ImportError.databaseUnavailable {
            authError = "Could not read Cursor’s session database — re-auth or paste token"
        } catch CursorSessionRecovery.Failure.rejectedSession {
            authError = "Auth error — re-auth or paste token"
        } catch {
            refreshError = Self.refreshFailureMessage(error)
        }
        if authError != nil || refreshError != nil {
            failedQuotaFamilies.formUnion(scope.paceFamilies)
        }
    }

    private func codexNormalInterval(now: Date) -> TimeInterval {
        RefreshPlanner.interval(dynamic: dynamicRefresh, fixedMinutes: pollIntervalMinutes,
            schedule: refreshSchedule, periodEnds: codex.windows.compactMap(\.resetsAt), now: now)
    }

    func codexPollIntervalSeconds(now: Date) -> TimeInterval {
        codex.interval(normal: codexNormalInterval(now: now), now: now)
    }

    /// Current poll interval seconds for a single family (dynamic schedule or fixed minutes).
    func pollIntervalSeconds(for family: RefreshFamily, now: Date = Date()) -> TimeInterval {
        if let forced = exhaustedForcedInterval(for: family, now: now) {
            return forced
        }
        let ends: [Date]
        switch family {
        case .cursor: ends = cursorPeriodEnds
        case .grok: ends = grokPeriodEnds
        }
        return min(thresholdInterval(for: family, now: now) ?? .infinity, RefreshPlanner.interval(
            dynamic: dynamicRefresh,
            fixedMinutes: pollIntervalMinutes,
            schedule: refreshSchedule,
            periodEnds: ends,
            now: now
        ))
    }

    func isRefreshingFamily(_ family: RefreshFamily) -> Bool {
        switch refreshingScope {
        case .all: return true
        case .cursor: return family == .cursor
        case .grok: return family == .grok
        case nil: return false
        }
    }

    func reauthFromCursor() async {
        await refresh(.all, forceReimport: true)
    }

    func pasteAccessToken(_ accessToken: String, refreshToken: String?) {
        let trimmed = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let refreshTrimmed = (refreshToken ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let refreshValue = refreshTrimmed.isEmpty ? trimmed : refreshTrimmed
        if CursorSealedToken.isSealed(trimmed) || CursorSealedToken.isSealed(refreshValue) {
            authError = "Paste a JWT — not a sealed Cursor storage value"
            return
        }
        let creds = QuotAIKeychain.Credentials(
            accessToken: trimmed,
            refreshToken: refreshValue
        )
        do {
            try KeychainStore.save(creds)
            cursorSessionRecovery.discardUnsavedCredentials()
            authError = nil
            refreshError = nil
            Task { await self.refresh(.all) }
        } catch KeychainStore.StoreError.accessDenied {
            authError = "Keychain access denied — allow the macOS prompt, then re-auth"
        } catch {
            authError = "Could not save token"
        }
    }

    private func connectScope(for scope: RefreshScope) -> CursorConnectClient.FetchScope {
        switch scope {
        case .all: return .all
        case .cursor: return .cursor
        case .grok: return .grok
        }
    }

    private let cursorSessionRecovery = CursorSessionRecovery()

    private func fetchAndApply(scope: RefreshScope, forceReimport: Bool) async throws {
        let fetchScope = connectScope(for: scope)
        let result = try await cursorSessionRecovery.fetch(forceReimport: forceReimport) { credentials in
            try await CursorConnectClient.fetchMeters(credentials: credentials, scope: fetchScope)
        }
        let stamp = Date()
        var historyBatch: [PaceHistorySample] = []
        if let cursor = result.cursorModels {
            cursorModels = cursor
            lastCursorRefreshed = stamp
            if let sample = Self.paceHistorySample(meterId: .cursor, meter: cursor, now: stamp) {
                historyBatch.append(sample)
            }
        }
        if let other = result.otherModels {
            otherModels = other
            if let sample = Self.paceHistorySample(meterId: .other, meter: other, now: stamp) {
                historyBatch.append(sample)
            }
        }
        if let grok = result.grokBot {
            grokBot = grok
            lastGrokRefreshed = stamp
            if let sample = Self.paceHistorySample(meterId: .grok, meter: grok, now: stamp) {
                historyBatch.append(sample)
            }
        }
        updateThresholds(now: stamp)
        if recordQuotaHistory, !historyBatch.isEmpty {
            try? paceHistoryStore.append(
                contentsOf: historyBatch, keepPreviousFullResolution: keepPreviousQuotaWindowFullResolution
            )
            paceHistoryEpoch &+= 1
            recordMidWindowQuotaResets(for: Set(historyBatch.map(\.meterId)))
        }
        if recordQuotaHistory && (scope == .all || scope == .cursor) {
            // Do not await: Agent Host log scan must not stall meters / Keychain return.
            scheduleCursorDiscrepancyDetector(at: stamp, accessToken: result.credentials.accessToken)
        }
        if scope == .all || scope == .cursor {
            let force = forceModelDealCheckOnNextRefresh
            forceModelDealCheckOnNextRefresh = false
            scheduleCursorModelDealCheck(at: stamp, accessToken: result.credentials.accessToken, force: force)
        }
        failedQuotaFamilies.subtract(scope.paceFamilies)
        authError = nil
        refreshError = nil
        restartPollingIfFireChanged()
        schedulePaceAlertDelivery()
    }

    private var paceAlertDeliveryTask: Task<Void, Never>?

    private func schedulePaceAlertDelivery() {
        guard paceAlertDeliveryTask == nil else { return }
        let includeOther = UserDefaults.standard.object(forKey: "showOtherModels") as? Bool ?? true
        let cursor = cursorModels
        let other = includeOther ? otherModels : nil
        let grok = grokBot
        paceAlertDeliveryTask = Task { [weak self] in
            defer { self?.paceAlertDeliveryTask = nil }
            await PaceAlertOrchestrator.handleSuccessfulRefresh(cursor: cursor, other: other, grok: grok)
        }
    }

    var codexHistoryObservations: [CodexWindowObservationRecord] {
        guard codex.enabled, !codex.requiresSignIn else { return [] }
        let accountID = codex.activeAccountID
        return windowObservationStore.allRecords().filter { $0.accountID == accountID || $0.accountID == nil }
    }

    var codexCurrentWeek: CodexWeeklyHistoryPeriod? {
        guard codex.enabled, !codex.requiresSignIn,
              let weekly = CodexFiveHourWeeklyRatioWindows.weeklyWindow(from: codex.windows),
              !weekly.hasFloatingWeeklyReset(at: codex.lastRefreshed ?? Date()),
              let period = CodexWeeklyHistoryPeriod(windowID: weekly.id, duration: weekly.duration, resetsAt: weekly.resetsAt),
              period.start <= Date(), period.end > Date() else { return nil }
        return period
    }

    private enum CodexHistoryTrimError: Error {
        case weekUnavailable
    }

    func trimCodexHistory() throws {
        guard let current = codexCurrentWeek else { throw CodexHistoryTrimError.weekUnavailable }
        let weeks = CodexWeeklyHistoryPeriod.history(records: codexHistoryObservations, live: nil)
        let cutoff = current.previous(in: weeks)?.start
            ?? current.start.addingTimeInterval(-current.interval.duration)
        let accountID = codex.activeAccountID
        defer {
            fiveHourWeeklyRatioRecords = fiveHourWeeklyRatioStore.records
            try? reconcileResetHistory()
            paceHistoryEpoch &+= 1
        }
        try paceHistoryStore.trimCodexWeeklyHistory(before: cutoff, accountID: accountID)
        try windowObservationStore.trim(before: cutoff, accountID: accountID)
        try fiveHourWeeklyRatioStore.trim(before: cutoff, accountID: accountID)
    }

    func deleteQuotaReadingHistory() throws {
        try paceHistoryStore.deleteHistory()
        try midWindowQuotaResetStore.removeAll()
        midWindowQuotaResetEvents = []
        codexEarlyWindowResets = []
        fiveHourWeeklyRatioTracker.abandonOpenPeriod()
        paceHistoryEpoch &+= 1
    }

    private func recordCodexHistory(_ windows: [CodexQuotaWindow], accountID: String?, at stamp: Date) {
        guard recordQuotaHistory else { return }
        let anchoredWindows = windows.filter { !$0.hasFloatingWeeklyReset(at: stamp) }
        let weekly = CodexFiveHourWeeklyRatioWindows.weeklyWindow(from: anchoredWindows)
        let week = weekly.flatMap {
            CodexWeeklyHistoryPeriod(windowID: $0.id, duration: $0.duration, resetsAt: $0.resetsAt)
        }
        do {
            if let accountID {
                try paceHistoryStore.adoptLegacyCodexHistory(accountID: accountID)
                try midWindowQuotaResetStore.adoptLegacyCodexEvents(
                    accountID: accountID,
                    matchingPeriods: paceHistoryStore.retainedResetPeriods(observations: windowObservationStore.allRecords())
                )
            }
        } catch {
            codexHistoryError = "Could not update saved Codex history."
            return
        }
        let weeklyHistory = week.map { paceHistoryStore.weeklySeries(for: $0, accountID: accountID) } ?? []
        let samples = anchoredWindows.filter { !CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow($0, at: stamp) }
            .compactMap { window -> PaceHistorySample? in
                guard var sample = window.paceHistorySample(at: stamp) else { return nil }
                sample.accountID = accountID
                return sample
            }
        if !samples.isEmpty {
            let active = paceHistoryStore.activeSeries(accountID: accountID)
            let earlyResets = samples.compactMap { sample -> CodexEarlyWindowReset? in
                guard let previous = active[sample.meterId]?.last else { return nil }
                return CodexEarlyWindowResetDetector.event(before: previous, after: sample)
            }
            do {
                try paceHistoryStore.append(
                    contentsOf: samples, keepPreviousFullResolution: keepPreviousQuotaWindowFullResolution
                )
                codexHistoryError = nil
                do {
                    _ = try midWindowQuotaResetStore.mergeWindowEvents(earlyResets)
                } catch {
                    codexHistoryError = "Could not save Codex reset history."
                }
                paceHistoryEpoch &+= 1
                recordMidWindowQuotaResets(for: Set(samples.map(\.meterId)))
            } catch {
                codexHistoryError = "Could not save Codex history."
            }
        }
        do {
            try windowObservationStore.observe(windows: anchoredWindows, accountID: accountID, at: stamp)
        } catch {
            codexHistoryError = "Could not save Codex window observations."
        }
        guard codex.trackFiveHourWeeklyRatio else {
            fiveHourWeeklyRatioTracker.abandonOpenPeriod()
            return
        }
        if let weekly, let accountID {
            do {
                if try fiveHourWeeklyRatioStore.repairWeeklyBaselines(
                    accountID: accountID, weeklyWindow: weekly, weeklyHistory: weeklyHistory,
                    observations: windowObservationStore.records(accountID: accountID)
                ) > 0 {
                    fiveHourWeeklyRatioRecords = fiveHourWeeklyRatioStore.records
                }
            } catch {
                codexHistoryError = "Could not repair Codex 5h→7d ratio history."
            }
        }
        if let record = fiveHourWeeklyRatioTracker.observe(
            windows: anchoredWindows, accountID: accountID, at: stamp, weeklyHistory: weeklyHistory
        ) {
            do {
                try fiveHourWeeklyRatioStore.append(record)
                fiveHourWeeklyRatioRecords = fiveHourWeeklyRatioStore.records
            } catch {
                codexHistoryError = "Could not save Codex 5h→7d ratio history."
            }
        }
    }

    /// Sample for a successful meter update when used %, elapsed %, and period start are present.
    private static func paceHistorySample(
        meterId: PaceHistoryMeterId,
        meter: QuotaMeter,
        now: Date
    ) -> PaceHistorySample? {
        guard !meter.isUnavailable,
              let usedPct = meter.percentUsed,
              let elapsedPct = meter.periodElapsedPercent(now: now),
              let periodStart = meter.periodStart else {
            return nil
        }
        return PaceHistorySample(
            meterId: meterId,
            usedPct: usedPct,
            elapsedPct: elapsedPct,
            timestamp: now,
            periodStart: periodStart,
            periodEnd: meter.periodEnd
        )
    }

    private var discrepancyDetectorTask: Task<Void, Never>?
    private var isDetectingCursorActivity = false

    /// Detect mid-window used-% cliffs after a successful pace-history append (recordQuotaHistory only).
    private func recordMidWindowQuotaResets(for meterIds: Set<PaceHistoryMeterId>) {
        guard recordQuotaHistory, !meterIds.isEmpty else { return }
        let found = meterIds.flatMap { MidWindowQuotaResetDetector.events(in: paceHistoryStore.series(for: $0)) }
        _ = try? midWindowQuotaResetStore.merge(found)
        try? reconcileResetHistory()
    }

    private func reconcileResetHistory() throws {
        let periods = paceHistoryStore.retainedResetPeriods(observations: windowObservationStore.allRecords())
        _ = try midWindowQuotaResetStore.mergeWindowEvents(CodexEarlyWindowResetDetector.events(in: periods))
        try midWindowQuotaResetStore.retain(matchingPeriods: periods.map { ($0.meterId, $0.accountID, $0.start) })
        midWindowQuotaResetEvents = midWindowQuotaResetStore.allEvents()
        codexEarlyWindowResets = midWindowQuotaResetStore.allWindowEvents()
    }

    private var modelDealCheckTask: Task<Void, Never>?
    private var isCheckingCursorModels = false
    private var forceModelDealCheckOnNextRefresh = false

    private func scheduleCursorModelDealCheck(at timestamp: Date, accessToken: String, force: Bool = false) {
        modelDealCheckTask = Task { [weak self] in
            await self?.updateCursorModelDealCheck(at: timestamp, accessToken: accessToken, force: force)
        }
    }

    /// Hourly picker-catalog enrichment after a successful Cursor refresh.
    /// Any failure keeps the previous snapshot and never interrupts meters.
    private func updateCursorModelDealCheck(at timestamp: Date, accessToken: String, force: Bool = false) async {
        guard cursorModelDealsEnabled, !Task.isCancelled, !isCheckingCursorModels else { return }
        let lastAttempt = UserDefaults.standard.object(forKey: Self.modelDealLastCheckKey) as? Date
        let lastSnapshotAt = catalogSnapshotStore.loadSnapshot()?.fetchedAt
        guard force || CursorAvailableModels.needsCheck(
            lastCheckAt: [lastAttempt, lastSnapshotAt].compactMap { $0 }.max(),
            now: timestamp
        ) else { return }
        UserDefaults.standard.set(timestamp, forKey: Self.modelDealLastCheckKey)

        isCheckingCursorModels = true
        defer { isCheckingCursorModels = false }
        do {
            let models = try await Task.detached {
                try await CursorAvailableModelsClient.fetch(accessToken: accessToken)
            }.value
            guard cursorModelDealsEnabled, !Task.isCancelled else { return }
            let previous = catalogSnapshotStore.loadSnapshot()
            var snapshot = CursorCatalogSnapshot.make(models: models, fetchedAt: timestamp)
            let changes = CursorAvailableModels.changes(previous: previous, current: models)
            let priorDeals = Dictionary(catalogDeals.map { ($0.signature, $0) }, uniquingKeysWith: { first, _ in first })
            let currentDeals = snapshot.activeDeals
            let currentSignatures = Set(currentDeals.map(\.signature))
            withdrawnDeals += catalogDeals.filter { !currentSignatures.contains($0.signature) }.map {
                var deal = $0
                deal.withdrawnAt = timestamp
                return deal
            }
            let retentionStart = cursorModels.periodStart ?? otherModels.periodStart ?? timestamp.addingTimeInterval(-45 * 86_400)
            withdrawnDeals.removeAll { ($0.withdrawnAt ?? timestamp) < retentionStart }
            catalogDeals = currentDeals.map { priorDeals[$0.signature] ?? $0 }
            snapshot.dealObservations = catalogDeals
            snapshot.withdrawnDeals = withdrawnDeals
            try? catalogSnapshotStore.saveSnapshot(snapshot)
            let activeDeals = cursorModelDeals

            guard cursorModelDealNotificationsEnabled else { return }
            // Pending deals retry until delivery succeeds; the snapshot diff
            // alone would consume a deal whose first delivery failed (for
            // example, permission not yet granted at a background launch).
            var notified = Set(UserDefaults.standard.stringArray(forKey: Self.modelDealNotifiedSignaturesKey) ?? [])
            notified = CursorAvailableModels.retainedNotifiedSignatures(
                active: activeDeals, notifiedSignatures: notified
            )
            let pending = CursorAvailableModels.pendingDeals(
                active: activeDeals, notifiedSignatures: notified
            )
            let toNotify = pending.map {
                CursorCatalogChange(kind: .dealStarted, modelName: $0.modelName, displayName: $0.displayName, badgeLabel: $0.badgeLabel)
            } + changes.filter { $0.kind == .newModel }
            guard !toNotify.isEmpty else {
                UserDefaults.standard.set(Array(notified), forKey: Self.modelDealNotifiedSignaturesKey)
                return
            }
            let accepted = await NotificationAlertService.deliver(
                subject: "QuotAI: Cursor model deal",
                body: CursorAvailableModels.notificationBody(for: toNotify)
            )
            if accepted {
                notified.formUnion(pending.map(\.signature))
            }
            UserDefaults.standard.set(Array(notified), forKey: Self.modelDealNotifiedSignaturesKey)
        } catch {
            // Optional catalog enrichment never fails quota refresh.
        }
    }

    private func scheduleCursorDiscrepancyDetector(at timestamp: Date, accessToken: String) {
        discrepancyDetectorTask = Task { [weak self] in
            await self?.updateCursorDiscrepancyDetector(at: timestamp, accessToken: accessToken)
        }
    }

    /// Keeps filesystem access in the app target and matching rules in QuotAICore.
    private func updateCursorDiscrepancyDetector(at timestamp: Date, accessToken: String) async {
        let recordingStart = quotaHistoryResumedAt ?? .distantPast
        guard recordQuotaHistory, discrepancyDetectionEnabled, !Task.isCancelled,
              timestamp >= recordingStart, !isDetectingCursorActivity,
              let periodStart = cursorModels.periodStart ?? otherModels.periodStart
        else {
            return
        }
        func canContinueRecording() -> Bool {
            recordQuotaHistory && discrepancyDetectionEnabled && !Task.isCancelled
                && recordingStart == (quotaHistoryResumedAt ?? .distantPast)
                && (cursorModels.periodStart ?? otherModels.periodStart) == periodStart
        }

        isDetectingCursorActivity = true
        defer { isDetectingCursorActivity = false }
        do {
            try cursorActivityStore.replacePeriodIfNeeded(periodStart: periodStart)
            var priorOffsets = cursorActivityStore.state.logByteOffsets
            // Upgrade path: turns already on disk, offsets never persisted → mark EOF
            // consumed so the first post-fix launch does not re-parse historical logs.
            if priorOffsets.isEmpty, !cursorActivityStore.state.turns.isEmpty {
                let reader = cursorLogActivityReader
                priorOffsets = await Task.detached {
                    reader.currentFileSizes()
                }.value
                guard canContinueRecording() else { return }
                try cursorActivityStore.replaceLogByteOffsets(priorOffsets)
            }
            // Rescan once for stale activity ends and for routing reasons omitted by
            // older caches, even if an earlier format backfill already ran.
            if cursorActivityStore.state.needsTurnActivityBackfill || cursorActivityStore.state.needsBillingRoutingBackfill {
                priorOffsets = [:]
            }
            let knownTurns = cursorActivityStore.state.turns
            let reader = cursorLogActivityReader
            let read = await Task.detached {
                reader.readNewTurns(priorOffsets: priorOffsets, knownTurns: knownTurns)
            }.value
            guard canContinueRecording() else { return }
            let turns = read.turns.filter { $0.timestamp >= max(periodStart, recordingStart) }
            try cursorActivityStore.append(turns: turns)
            // Persist the activity before advancing cursors so an interrupted save can
            // safely replay records rather than permanently skipping them.
            try cursorActivityStore.replaceLogByteOffsets(read.offsets)
            try cursorActivityStore.markTurnEndedAtBackfilled()
            if read.isComplete {
                try cursorActivityStore.markBillingRoutingBackfilled()
            }
            let paceSamples =
                paceHistoryStore.series(for: .cursor) + paceHistoryStore.series(for: .other)
            let backfilled = CursorDiscrepancySnapshotBackfill.snapshots(
                from: paceSamples,
                periodStart: periodStart
            )
            try cursorActivityStore.append(snapshots: backfilled)
            try cursorActivityStore.append(
                snapshots: [
                    CursorMeterSnapshot(
                        timestamp: timestamp,
                        cursorModelsPercentUsed: cursorModels.percentUsed,
                        otherModelsPercentUsed: otherModels.percentUsed
                    )
                ]
            )

            var state = cursorActivityStore.state
            // A pause has no meter readings. Start a new baseline when recording resumes.
            let recordedTurns = state.turns.filter { $0.timestamp >= recordingStart }
            let recordedSnapshots = state.snapshots.filter { $0.timestamp >= recordingStart }
            let candidates = CursorDiscrepancyReconciler.reconcile(
                turns: recordedTurns,
                snapshots: recordedSnapshots,
                billingChecks: state.billingChecks,
                freeDeals: cursorModelDealsEnabled ? catalogDeals + withdrawnDeals : [],
                now: timestamp
            )
            let windows = CursorUsageBilling.windows(
                events: candidates, turns: recordedTurns, checks: state.billingChecks,
                lastLookup: state.lastBillingLookupAt, now: timestamp
            )
            if !windows.isEmpty {
                try cursorActivityStore.recordBillingLookup(at: timestamp)
                let lookupTurns = recordedTurns
                for window in windows {
                    guard canContinueRecording() else { return }
                    do {
                        let checks = try await Task.detached {
                            let result = try await CursorUsageBillingClient.fetch(window: window, accessToken: accessToken)
                            return CursorUsageBilling.checks(
                                for: window, records: result.records, complete: result.complete,
                                turns: lookupTurns, now: timestamp
                            )
                        }.value
                        guard canContinueRecording() else { return }
                        try cursorActivityStore.merge(billingChecks: checks)
                    } catch {
                        // Optional billing enrichment never fails quota refresh or invents Free status.
                        break
                    }
                }
            }
            guard canContinueRecording() else { return }
            state = cursorActivityStore.state
            let events = CursorDiscrepancyReconciler.reconcile(
                turns: recordedTurns, snapshots: recordedSnapshots, billingChecks: state.billingChecks,
                freeDeals: cursorModelDealsEnabled ? catalogDeals + withdrawnDeals : [], now: timestamp
            )
            let known = Set(state.events.map(\.notificationSignature))
            let newEvents = events.filter { !known.contains($0.notificationSignature) }
            let earlierEvents = state.events.filter { $0.timestamp < recordingStart }
            try cursorActivityStore.replace(events: earlierEvents + events)
            cursorDiscrepancyEvents = cursorActivityStore.state.events

            guard discrepancyNotificationsEnabled, !newEvents.isEmpty else { return }
            let signature = newEvents.map(\.notificationSignature).sorted().joined(separator: "\n")
            guard UserDefaults.standard.string(forKey: Self.discrepancyNotificationSignatureKey) != signature else {
                return
            }
            let accepted = await NotificationAlertService.deliver(
                subject: "QuotAI: Cursor usage discrepancy",
                body: discrepancyNotificationBody(for: newEvents[newEvents.count - 1])
            )
            if accepted {
                UserDefaults.standard.set(signature, forKey: Self.discrepancyNotificationSignatureKey)
            }
        } catch {
            // A local detector-cache failure must never interrupt quota refresh.
        }
    }

    private func discrepancyNotificationBody(for event: CursorDiscrepancyEvent) -> String {
        let meter = event.meter == .cursorModels ? "Cursor Models" : "Other Models"
        switch event.kind {
        case .unbilledActivity:
            let models = event.displayModelLabel
            let modelsSuffix = models == "—" ? "" : " Models: \(models)."
            return "Observed activity did not raise \(meter) within five minutes." + modelsSuffix
        case .unattributedQuotaChange:
            return "\(meter) increased without a matching local activity record."
        }
    }

    private static func refreshFailureMessage(_ error: Error) -> String {
        if let url = error as? URLError {
            switch url.code {
            case .timedOut: return "Refresh failed — timed out"
            case .notConnectedToInternet, .networkConnectionLost: return "Refresh failed — offline"
            default: break
            }
        }
        if case CursorConnectClient.ClientError.httpStatus(let code) = error {
            return "Refresh failed — HTTP \(code)"
        }
        return "Refresh failed"
    }
}
