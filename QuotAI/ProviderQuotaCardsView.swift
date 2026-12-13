import AppKit
import SwiftUI
import QuotAICore

/// Cards layout: Cursor → Grok → Codex provider allowance cards.
struct ProviderQuotaCardsView: View {
    @ObservedObject var store: QuotaStore
    var showOtherModels: Bool
    var corridorAlertsEnabled: Bool
    var cursorThresholds: PaceAlertThresholds
    var grokThresholds: PaceAlertThresholds
    var now: Date
    var showsBlockedNotice: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var codexHelpExpanded = false
    @State private var codexHelpHovered = false
    @AppStorage("showWeekSessions") private var showWeekSessions = true
    @AppStorage("showMonthlyBilling") private var showMonthlyBilling = false
    @AppStorage("showCursorBenchRankings") private var showCursorBenchRankings = false
    @AppStorage("showCursorBenchFavourites") private var showCursorBenchFavourites = false
    @AppStorage(CursorBenchPreferences.seenCursorModelDealsKey) private var seenDealsRaw = ""
    @AppStorage(CursorBenchPreferences.showCursorModelDealsKey) private var showDealsSection = true
    @AppStorage(CursorBenchPreferences.maxCostPerTaskKey) private var benchMaxCostPerTask = CursorBenchPreferences.defaultMaxCostPerTask
    @AppStorage(CursorBenchPreferences.modelCountKey) private var benchModelCount = CursorBenchPreferences.defaultModelCount
    @AppStorage(CursorBenchPreferences.refreshIntervalDaysKey) private var benchRefreshIntervalDays = CursorBenchPreferences.defaultRefreshIntervalDays
    @State private var highlightDeals = false
    @State private var dealButtonHovered = false
    @State private var benchFullModels: [CursorBenchModel] = []
    @AppStorage(CodexBillingCycleDates.renewalDateDefaultsKey) private var planRenewalInterval: Double = 0
    @AppStorage(RingIcon.Reading.timeRemainingKey) private var highlightTimeLeft = false
    @State private var monthlySegmented = false
    @State private var monthlyShowDays = false
    @State private var monthlyCalendar = false

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    private static let dealGreen = Color(red: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255)

    private var activeDeals: [CursorModelDeal] {
        store.cursorModelDealsEnabled ? store.cursorModelDeals : []
    }

    private var seenDealSignatures: Set<String> {
        Set(seenDealsRaw.split(separator: "\n").map(String.init))
    }

    private var unseenDeals: [CursorModelDeal] {
        CursorAvailableModels.unseenDeals(active: activeDeals, seenSignatures: seenDealSignatures)
    }

    private var seenActiveDeals: [CursorModelDeal] {
        activeDeals.filter { seenDealSignatures.contains($0.signature) }
    }

    private func markActiveDealsSeen() {
        let union = CursorAvailableModels.retainedSeenSignatures(
            active: activeDeals, seenSignatures: seenDealSignatures
        ).union(activeDeals.map(\.signature))
        seenDealsRaw = union.sorted().joined(separator: "\n")
        highlightDeals = true
    }

    /// Icon-only header toggle shared by every view: an unseen deal always
    /// opens its cards (and marks it seen); once every deal is seen, the icon
    /// toggles the one persisted show/hide state used by the meters card and
    /// the Rankings/Favourites Deals blocks alike.
    private func toggleInlineDeals() {
        if !unseenDeals.isEmpty {
            markActiveDealsSeen()
            showDealsSection = true
        } else {
            showDealsSection.toggle()
            highlightDeals = showDealsSection
        }
    }

    /// Icon-only tag toggle in the Models row: solid green alert while a deal
    /// is unseen; once seen, a pale tint while its cards show and no
    /// background while hidden. Hover flips to the opposite state's colors.
    @ViewBuilder
    private var dealHeaderControl: some View {
        if !activeDeals.isEmpty {
            let allSeen = unseenDeals.isEmpty
            // Hover flips the resting colors: filled (solid/white) ↔ outline
            // (clear or pale bg, green icon).
            let background: Color = dealButtonHovered
                ? (allSeen ? Self.dealGreen : Color.clear)
                : (!allSeen ? Self.dealGreen : (showDealsSection ? Self.dealGreen.opacity(0.14) : Color.clear))
            let foreground: Color = (!dealButtonHovered && !allSeen) || (dealButtonHovered && allSeen)
                ? .white : Self.dealGreen
            Button(action: toggleInlineDeals) {
                Image(systemName: "tag.fill")
                    .font(.system(size: CursorBenchFavoriteRow.starPointSize, weight: .semibold))
                    .foregroundStyle(foreground)
                    .padding(.horizontal, 6)
                    .frame(height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(Capsule().fill(background))
            .onHover { dealButtonHovered = $0 }
            .help(showDealsSection ? "Hide deals" : "Show deals")
            .accessibilityLabel("Deals")
            .accessibilityValue(showDealsSection ? "Shown" : "Hidden")
            .accessibilityHint(allSeen ? "Show or hide active cursor model deals" : "Show active cursor model deals")
        }
    }

    private var benchCatalogTaskID: String {
        "\(CursorBenchPreferences.clampMaxCost(benchMaxCostPerTask))|\(CursorBenchPreferences.clampModelCount(benchModelCount))|\(CursorBenchPreferences.clampRefreshIntervalDays(benchRefreshIntervalDays))|\(seenActiveDeals.map(\.signature).joined(separator: ","))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            cursorCard
            grokCard
            if store.codex.enabled {
                codexCard
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quota cards")
    }

    // MARK: - Cursor

    private var cursorCard: some View {
        let models = store.cursorModels.projected(at: now)
        let other = store.otherModels.projected(at: now)
        let failed = store.authError != nil || store.refreshError != nil
        return ProviderAllowanceCard(
            title: "Cursor",
            avatar: .cursor,
            dimmed: failed
        ) {
            HStack(spacing: 4) {
                Text("Models:")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.primary.opacity(0.75))
                QuotaSubtleToggle(title: "Favourites", icon: .favourite, isOn: showCursorBenchFavourites) {
                    highlightDeals = false
                    showCursorBenchFavourites.toggle()
                    if showCursorBenchFavourites {
                        showCursorBenchRankings = false
                    }
                }
                QuotaSubtleToggle(title: "Rankings", icon: .rankings, isOn: showCursorBenchRankings) {
                    highlightDeals = false
                    showCursorBenchRankings.toggle()
                    if showCursorBenchRankings {
                        showCursorBenchFavourites = false
                    }
                }
                dealHeaderControl
            }
        } content: {
            if showCursorBenchFavourites {
                CursorBenchFavouritesView(deals: activeDeals, highlightDeals: highlightDeals)
            } else if showCursorBenchRankings {
                CursorBenchRankingsView(deals: activeDeals, highlightDeals: highlightDeals)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    if showDealsSection && !seenActiveDeals.isEmpty {
                        CursorBenchDealsReferenceRow(
                            deals: seenActiveDeals,
                            scoreRanges: CursorModelDealMatcher.scoreRanges(for: seenActiveDeals, in: benchFullModels),
                            isExpanded: true,
                            isHighlighted: true,
                            onToggle: { showDealsSection = false }
                        )
                        .padding(.bottom, 6)
                    }
                    windowUsage(
                        title: "Cursor Models",
                        meter: models,
                        thresholds: cursorThresholds,
                        stale: failed
                    )
                    if showOtherModels {
                        windowUsage(
                            title: "Other Models",
                            meter: other,
                            thresholds: cursorThresholds,
                            stale: failed
                        )
                    }
                    sharedElapsedAndTiming(for: models, thresholds: cursorThresholds)
                }
            }
        } notice: {
            EmptyView()
        }
        .onChange(of: activeDeals.map(\.signature)) {
            seenDealsRaw = CursorAvailableModels.retainedSeenSignatures(
                active: activeDeals, seenSignatures: seenDealSignatures
            ).sorted().joined(separator: "\n")
        }
        .task(id: benchCatalogTaskID) {
            guard !seenActiveDeals.isEmpty else { return }
            if let resolved = await CursorBenchCatalogLoader.resolve(
                maxCostPerTask: benchMaxCostPerTask,
                modelCount: benchModelCount,
                refreshIntervalDays: benchRefreshIntervalDays
            ) {
                benchFullModels = resolved.full.models
            }
        }
    }

    // MARK: - Grok

    private var grokCard: some View {
        let meter = store.grokBot.projected(at: now)
        let failed = store.authError != nil || store.refreshError != nil
        return ProviderAllowanceCard(
            title: "Grok Bot",
            avatar: .grok,
            dimmed: failed
        ) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: 4) {
                windowUsage(
                    title: "Weekly",
                    meter: meter,
                    thresholds: grokThresholds,
                    stale: failed
                )
                sharedElapsedAndTiming(for: meter, thresholds: grokThresholds)
            }
        } notice: {
            EmptyView()
        }
    }

    // MARK: - Codex

    @ViewBuilder
    private var codexCard: some View {
        let failed = store.codex.error != nil && !store.codex.requiresSignIn
        let pair = CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows)
        let showHelp = pair != nil

        ProviderAllowanceCard(
            title: "Codex",
            avatar: .codex,
            dimmed: failed || store.codex.requiresSignIn
        ) {
            HStack(spacing: 4) {
                if showHelp {
                    Button {
                        codexHelpExpanded.toggle()
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 10))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(PanelActionButtonStyle(
                        isHovered: codexHelpHovered,
                        idleForeground: .secondary,
                        idleBackground: codexHelpExpanded ? Color.primary.opacity(0.08) : .clear,
                        cornerRadius: PanelChrome.headerButtonRadius
                    ))
                    .onHover { codexHelpHovered = $0 }
                    .help("Included usage help")
                    .accessibilityLabel("Included usage help")
                    .accessibilityValue(codexHelpExpanded ? "Expanded" : "Collapsed")
                }
                if canShowWeekStripControl {
                    QuotaSubtleToggle(title: "5-hour in weekly", isOn: showWeekSessions) {
                        showWeekSessions.toggle()
                    }
                }
                QuotaSubtleToggle(title: "Monthly billing cycle", isOn: showMonthlyBilling) {
                    let opening = !showMonthlyBilling
                    showMonthlyBilling.toggle()
                    if opening {
                        monthlySegmented = false
                        monthlyShowDays = false
                        monthlyCalendar = false
                    }
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 4) {
                if codexHelpExpanded, showHelp {
                    Divider().padding(.bottom, 2)
                    Text("Included usage counts toward both limits.")
                        .font(.system(size: 10))
                        .foregroundStyle(secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if store.codex.requiresSignIn || store.codex.isSigningIn {
                    HStack {
                        Text(store.codex.isSigningIn
                             ? "Complete sign-in in your browser"
                             : "Sign in to see Codex quota")
                            .font(.system(size: 10))
                            .foregroundStyle(secondaryText)
                        Spacer()
                        Button(store.codex.isSigningIn ? "Cancel" : "Sign in…") {
                            if store.codex.isSigningIn {
                                store.codex.cancelSignIn()
                            } else {
                                store.codex.signIn()
                            }
                        }
                        .font(.system(size: 10))
                    }
                } else if store.codex.displayWindows.isEmpty, !store.codex.isRefreshing {
                    Text("No quota windows available")
                        .font(.system(size: 10))
                        .foregroundStyle(secondaryText)
                } else {
                    ForEach(Array(orderedCodexWindows.enumerated()), id: \.element.window.id) { _, item in
                        if item.showDividerBefore {
                            Rectangle()
                                .fill(Color.primary.opacity(0.12))
                                .frame(height: 1)
                                .padding(.vertical, 2)
                        }
                        codexWindowBlock(item.window, stale: failed)
                    }
                    if showMonthlyBilling {
                        let billingDates = CodexBillingCycleDates.resolve(
                            storedRenewalInterval: planRenewalInterval,
                            now: now
                        )
                        let plotWindows: [CodexBillingPlotWindow] = {
                            guard case .known(let start, let end) = billingDates else { return [] }
                            return CodexBillingPlotModel.windows(
                                records: store.windowObservationStore.allRecords(),
                                liveWindows: store.codex.windows,
                                cycleStart: start,
                                cycleEnd: end,
                                asOf: now
                            )
                        }()
                        CodexMonthlyBillingSection(
                            billingDates: billingDates,
                            plotWindows: plotWindows,
                            now: now,
                            segmented: $monthlySegmented,
                            showDays: $monthlyShowDays,
                            calendar: $monthlyCalendar
                        )
                    }
                }
            }
        } notice: {
            if showsBlockedNotice {
                cardNotice(
                    text: "Included usage is currently blocked by Codex.",
                    refreshTitle: "Refresh Codex"
                ) {
                    Task { await store.codex.refresh() }
                }
            } else if let notice = exhaustedCodexNotice {
                cardNotice(text: notice, refreshTitle: nil, action: nil)
            } else if failed {
                cardNotice(
                    text: "Refresh Codex to see current allowance.",
                    refreshTitle: "Refresh Codex"
                ) {
                    Task { await store.codex.refresh() }
                }
            }
        }
    }

    private var orderedCodexWindows: [(window: CodexQuotaWindow, showDividerBefore: Bool)] {
        let windows = store.codex.displayWindows
        if let pair = CodexFiveHourWeeklyRatioWindows.selectPair(from: windows) {
            var rows: [(CodexQuotaWindow, Bool)] = [(pair.short, false), (pair.long, true)]
            let paired = Set([pair.short.id, pair.long.id])
            for window in windows where !paired.contains(window.id) {
                rows.append((window, false))
            }
            return rows.map { (window: $0.0, showDividerBefore: $0.1) }
        }
        return windows.map { (window: $0, showDividerBefore: false) }
    }

    private var exhaustedCodexNotice: String? {
        let ordinary = store.codex.windows.filter { $0.id.hasPrefix("codex.") }
        let exhausted = ordinary.filter { ($0.usedPercent ?? 0) >= 100 }
        guard !exhausted.isEmpty else { return nil }
        if exhausted.count == 1, let only = exhausted.first {
            let when = only.resetsAt.map(QuotaWindowTimingCopy.resetStamp) ?? "unknown time"
            return "\(only.title) is exhausted. Resets \(when)."
        }
        let parts = exhausted.map { window -> String in
            let when = window.resetsAt.map(QuotaWindowTimingCopy.resetStamp) ?? "unknown time"
            return "\(window.title) (\(when))"
        }
        return "Exhausted: \(parts.joined(separator: " · "))."
    }

    // MARK: - Shared building blocks

    @ViewBuilder
    private func windowUsage(
        title: String,
        meter: QuotaMeter,
        thresholds: PaceAlertThresholds,
        stale: Bool,
        blockedBySiblingTitle: String? = nil
    ) -> some View {
        let hasTiming = meter.periodStart != nil && meter.periodEnd != nil
        let kind = alertKind(for: meter, thresholds: thresholds)
        let status = ProviderCardPresentation.status(
            percentUsed: meter.isUnavailable ? nil : meter.percentUsed,
            alertKind: kind,
            hasValidTiming: hasTiming
        )
        let resetPending = meter.periodEnd.map { $0 <= now } ?? false
        let elapsedFraction: Double? = {
            if resetPending { return 1 }
            guard let start = meter.periodStart, let end = meter.periodEnd else { return nil }
            return PaceCalculator.elapsedFraction(periodStart: start, periodEnd: end, now: now)
        }()
        if let blockerTitle = blockedBySiblingTitle {
            QuotaBlockedSiblingUsageBar(
                title: title,
                percentUsed: meter.isUnavailable ? nil : meter.percentUsed,
                blockerTitle: blockerTitle,
                elapsedFraction: elapsedFraction,
                corridorThresholds: thresholds
            )
        } else {
            QuotaUsageSplitBar(
                title: title,
                percentUsed: meter.isUnavailable ? nil : meter.percentUsed,
                status: status,
                awaitingRefresh: stale || resetPending,
                atLastReading: stale || resetPending,
                elapsedFraction: elapsedFraction,
                corridorThresholds: thresholds
            )
        }
    }

    @ViewBuilder
    private func sharedElapsedAndTiming(
        for meter: QuotaMeter,
        thresholds: PaceAlertThresholds,
        earlierWeeklyTiming: CodexEarlierWeeklyTiming? = nil
    ) -> some View {
        let hasTiming = meter.periodStart != nil && meter.periodEnd != nil
        let resetPending = meter.periodEnd.map { $0 <= now } ?? false
        let zeroIdle = !meter.isUnavailable
            && (meter.percentUsed ?? 0) == 0
            && meter.periodEnd == nil
            && meter.secondsRemaining == nil
        let exhaustedRemaining = !resetPending
            && (meter.percentUsed ?? 0) >= 100
            && meter.periodEnd.map { $0 > now } == true

        if hasTiming || resetPending {
            let start = meter.periodStart
            let end = meter.periodEnd
            let duration = start.flatMap { s in end.map { $0.timeIntervalSince(s) } }
            let elapsedFraction: Double = {
                if resetPending { return 1 }
                guard let start, let end else { return 0 }
                return PaceCalculator.elapsedFraction(periodStart: start, periodEnd: end, now: now) ?? 0
            }()
            let segments = ElapsedRingSegmentation.count(duration: duration) ?? 1
            QuotaElapsedSegmentBar(
                elapsedFraction: elapsedFraction,
                segmentCount: segments,
                awaitingReset: resetPending,
                exhaustedRemaining: exhaustedRemaining,
                corridorThresholds: thresholds
            )
        }

        let leading = QuotaWindowTimingCopy.leading(
            elapsedPercent: resetPending ? 100 : meter.periodElapsedPercent(now: now),
            elapsedSeconds: {
                guard let start = meter.periodStart else { return nil }
                if resetPending, let end = meter.periodEnd {
                    return end.timeIntervalSince(start)
                }
                return max(0, now.timeIntervalSince(start))
            }(),
            durationSeconds: {
                guard let start = meter.periodStart, let end = meter.periodEnd else { return nil }
                return end.timeIntervalSince(start)
            }(),
            resetPending: resetPending,
            hasTiming: hasTiming,
            zeroIdle: zeroIdle,
            highlightTimeLeft: highlightTimeLeft,
            secondsRemaining: meter.secondsRemaining(at: now)
        )
        let trailing = earlierWeeklyTiming?.cardText ?? QuotaWindowTimingCopy.trailing(
            secondsRemaining: meter.secondsRemaining(at: now),
            resetsAt: meter.periodEnd,
            resetPending: resetPending,
            hasTiming: hasTiming,
            zeroIdle: zeroIdle,
            now: now
        )
        let chip: (countdown: String, stamp: String)? = {
            guard exhaustedRemaining, earlierWeeklyTiming == nil else { return nil }
            return QuotaWindowTimingCopy.timeoutChip(
                secondsRemaining: meter.secondsRemaining(at: now),
                resetsAt: meter.periodEnd
            )
        }()
        if !leading.isEmpty || !trailing.isEmpty || chip != nil {
            QuotaWindowTimingRow(leading: leading, trailing: trailing, timeoutChip: chip)
                .help(earlierWeeklyTiming?.help ?? trailing)
        }
    }

    private var canShowWeekStripControl: Bool {
        guard let pair = CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows),
              let resetsAt = pair.long.resetsAt,
              let duration = pair.long.duration,
              duration > 0,
              resetsAt.timeIntervalSince1970.isFinite
        else { return false }
        return true
    }

    @ViewBuilder
    private func codexWindowBlock(_ window: CodexQuotaWindow, stale: Bool) -> some View {
        let end = window.resetsAt
        let resetPending = ProviderCardPresentation.isResetPending(resetsAt: end, now: now)
        let liveEnd = end.flatMap { $0 > now ? $0 : nil }
        let start = (liveEnd ?? end).flatMap { e in window.duration.map { e.addingTimeInterval(-$0) } }
        let meter = QuotaMeter(
            name: "Codex",
            percentUsed: window.usedPercent,
            periodStart: start,
            periodEnd: liveEnd ?? (resetPending ? end : nil)
        ).projected(at: now)
        let label = usageBarTitle(for: window)
        let isWeekly = CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows)
            .map { $0.long.id == window.id } ?? false
        let blocker = CodexSiblingQuotaBlock.blockingWindow(
            for: window, windows: store.codex.windows, now: now
        )
        let blockedBySiblingTitle = blocker.map { usageBarTitle(for: $0) }

        VStack(alignment: .leading, spacing: 4) {
            windowUsage(
                title: label,
                meter: meter,
                thresholds: cursorThresholds,
                stale: stale || resetPending,
                blockedBySiblingTitle: blockedBySiblingTitle
            )
            if isWeekly, showWeekSessions, let weeklyStart = start, let weeklyEnd = liveEnd ?? end {
                CodexWeekSessionsStrip(
                    weeklyStart: weeklyStart,
                    weeklyEnd: weeklyEnd,
                    sessions: weekStripSessions(weeklyStart: weeklyStart, weeklyEnd: weeklyEnd),
                    now: now,
                    averageWeeklyShare: averageFiveHourWeeklyShare(
                        weeklyStart: weeklyStart, weeklyEnd: weeklyEnd
                    )
                )
            }
            // Force reset-pending presentation when scheduled end has passed.
            let pendingMeter = QuotaMeter(
                name: meter.name,
                percentUsed: meter.percentUsed,
                secondsRemaining: resetPending ? 0 : meter.secondsRemaining,
                pace: meter.pace,
                isUnavailable: meter.isUnavailable,
                periodStart: start,
                periodEnd: resetPending ? now.addingTimeInterval(-1) : meter.periodEnd
            )
            sharedElapsedAndTiming(
                for: resetPending ? pendingMeter : meter,
                thresholds: cursorThresholds,
                earlierWeeklyTiming: CodexEarlierWeeklyTiming(window: window, windows: store.codex.windows, now: now)
            )
        }
    }

    private func weekStripSessions(
        weeklyStart: Date,
        weeklyEnd: Date
    ) -> [(start: Date, end: Date, usedPercent: Double)] {
        CodexWeeklyShortWindow.overlapping(weeklyStart: weeklyStart, weeklyEnd: weeklyEnd,
            records: store.windowObservationStore.allRecords(),
            live: CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows)?.short)
            .map { ($0.start, $0.end, $0.usedPercent) }
    }

    /// Mean 5h→7d share for ratio samples whose short window intersects this weekly bar.
    private func averageFiveHourWeeklyShare(weeklyStart: Date, weeklyEnd: Date) -> Double? {
        guard store.codex.enabled, !store.codex.requiresSignIn, store.codex.trackFiveHourWeeklyRatio
        else { return nil }
        let accountID = store.codex.activeAccountID
        let records = store.fiveHourWeeklyRatioRecords.filter { record in
            guard record.accountID == nil || record.accountID == accountID,
                  let end = record.shortResetsAt
            else { return false }
            let duration = record.shortDurationSeconds ?? CodexFiveHourWeeklyRatioWindows.shortTarget
            let start = end.addingTimeInterval(-duration)
            return start < weeklyEnd && end > weeklyStart
        }
        return CodexFiveHourWeeklyRatioRecord.meanWeeklyShare(of: records)
    }

    private func usageBarTitle(for window: CodexQuotaWindow) -> String {
        if let pair = CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows) {
            if window.id == pair.short.id { return "5-hour" }
            if window.id == pair.long.id { return "Weekly" }
        }
        return window.durationLabel.isEmpty ? window.title : window.durationLabel
    }

    private func alertKind(for meter: QuotaMeter, thresholds: PaceAlertThresholds) -> PaceAlertKind? {
        guard corridorAlertsEnabled, !meter.isUnavailable else { return .quiet }
        if let pct = meter.percentUsed,
           let start = meter.periodStart,
           let end = meter.periodEnd,
           let t = PaceCalculator.elapsedFraction(periodStart: start, periodEnd: end, now: now) {
            return PaceAlertBands.evaluate(
                percentUsed: pct,
                elapsedFraction: t,
                thresholds: thresholds,
                smart: true
            )
        }
        if (meter.percentUsed ?? 0) >= 100 { return .exhausted }
        return .quiet
    }

    @ViewBuilder
    private func cardNotice(
        text: String,
        refreshTitle: String?,
        action: (() -> Void)?
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            HStack(alignment: .center, spacing: 8) {
                Text(text)
                    .font(.system(size: 10))
                    .foregroundStyle(secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if let refreshTitle, let action {
                    Button(action: action) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .medium))
                            Text(refreshTitle)
                                .font(.system(size: 10))
                        }
                        .frame(height: 16)
                        .padding(.horizontal, 6)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(store.codex.isRefreshing)
                }
            }
        }
        .padding(.top, 4)
    }
}

/// Shared card chrome: avatar + title, optional trailing header controls, content, optional notice.
struct ProviderAllowanceCard<HeaderTrailing: View, Content: View, Notice: View>: View {
    var title: String
    var avatar: BarIcon.Avatar
    var dimmed: Bool
    @ViewBuilder var headerTrailing: () -> HeaderTrailing
    @ViewBuilder var content: () -> Content
    @ViewBuilder var notice: () -> Notice

    @Environment(\.colorScheme) private var colorScheme

    private var border: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.12)
            : Color.black.opacity(0.08)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(nsImage: BarIcon.templateAvatar(avatar, pointSize: 12))
                    .renderingMode(.template)
                    .foregroundStyle(Color.primary)
                    .frame(width: 12, height: 12)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                headerTrailing()
            }
            .frame(height: 12)
            .padding(.bottom, 8)

            content()

            notice()
        }
        .padding(PanelChrome.cardPadding)
        .background {
            PanelChrome.fill(Color.primary.opacity(0.04), minimum: PanelChrome.trackMinimum)
                .overlay {
                    PanelChrome.strokeBorder(border, lineWidth: 0.5, minimum: PanelChrome.trackMinimum)
                }
        }
        .containerShape(PanelChrome.continuous(minimum: PanelChrome.trackMinimum))
        .opacity(dimmed ? 0.48 : 1)
    }
}
