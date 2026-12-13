import AppKit
import SwiftUI
import QuotAICore

/// MenuBarExtra `.window` content: status, meters, pace history chart, actions.
struct MenuBarWindowPanel: View {
    @ObservedObject var store: QuotaStore
    @ObservedObject var historyBrowser: QuotaHistoryModel
    var showOtherModels: Bool
    var corridorAlertsEnabled: Bool
    /// Cursor Models + Other corridor (also painted on menu pace history this PR).
    var cursorThresholds: PaceAlertThresholds
    var grokThresholds: PaceAlertThresholds

    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.ownedMenuActions) private var ownedMenuActions
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("menuPinDensity") private var menuPinDensity: MenuPinDensity = .compact
    @AppStorage("quotaView") private var quotaView: QuotaViewLayout = .cards
    @AppStorage("showPaceChart") private var showPaceChart = true
    @AppStorage(PanelNoticeDismissals.storageKey) private var dismissedPanelNoticesRaw = ""
    /// Meter-avatar chart filter (solo → hide → all). Lives on the panel so chart remounts keep it.
    @State private var refreshAllHovered = false
    @State private var refreshAllVisualSpinning = false
    @FocusState private var refreshAllFocused: Bool
    @State private var seriesFilter = PaceHistorySeriesFilter.all
    /// Pace chart X zoom (elapsed %). Session state — survives history remounts; clears with the panel.
    @State private var paceChartXDomain: ClosedRange<Double> = PaceHistoryChartZoom.fullDomain
    /// Live Advanced / 5-hour disclosure — hides below-chart notices while open.
    @State private var paceFiveHourOpen = false
    #if DEBUG
    @State private var menuOpenStart: Date?
    #endif

    private let panelShape = PanelChrome.continuous(minimum: PanelChrome.windowRadius)

    private var now: Date { store.displayClock }

    var body: some View {
        Group {
            if historyBrowser.showsHistory {
                historyPanel
            } else {
                livePanel
            }
        }
        .padding(.vertical, historyBrowser.showsHistory ? 0 : PanelChrome.edgeInset)
        .frame(width: 470)
        .environment(\.menuRowMetrics, MenuRowMetrics(density: menuPinDensity))
        .containerShape(panelShape)
        .onAppear {
            #if DEBUG
            menuOpenStart = Date()
            #endif
            store.snapDisplayClock()
            Task { await store.refreshIfStale() }
        }
    }

    /// History mode: chart + History/Compare controls only (no meters, pins, or menu chrome).
    private var historyPanel: some View {
        historyWell
            .padding(PanelChrome.contentInset)
    }

    private var livePanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            statusRow

            panelSeparator

            Group {
                switch quotaView {
                case .list:
                    metersGrid
                case .cards:
                    ProviderQuotaCardsView(
                        store: store,
                        showOtherModels: showOtherModels,
                        corridorAlertsEnabled: corridorAlertsEnabled,
                        cursorThresholds: cursorThresholds,
                        grokThresholds: grokThresholds,
                        now: now,
                        showsBlockedNotice: showsBlockedNotice
                    )
                    .padding(.horizontal, PanelChrome.contentInset)
                }
            }

            if quotaView == .list {
                CodexPanelSection(store: store.codex)
                    .padding(.horizontal, PanelChrome.contentInset)
            }
            if let error = store.codexHistoryError {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, PanelChrome.contentInset)
            }

            if showPaceChart {
                chartWell
                    .padding(.top, 4)
                    .padding(.bottom, 6)
                    .padding(.horizontal, PanelChrome.contentInset)
            }

            if showsNoticeStack, !paceFiveHourOpen {
                noticeStack
                    .padding(.horizontal, PanelChrome.warningInset)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
            }

            MenuPinsView(store: store)

            panelSeparator

            settingsAndAboutRows
                .padding(.horizontal, PanelChrome.edgeInset)

            panelSeparator

            actionRow("Quit QuotAI", shortcut: "⌘Q") {
                #if !PANEL_PREVIEW
                    NSApplication.shared.terminate(nil)
                #endif
            }
            #if !PANEL_PREVIEW
                .keyboardShortcut("q", modifiers: .command)
            #endif
            .padding(.horizontal, PanelChrome.edgeInset)
        }
    }

    // MARK: - Status

    private var cursorGrokRefreshFailed: Bool {
        store.authError != nil || store.refreshError != nil
    }

    private var codexRefreshFailed: Bool {
        store.codex.enabled && store.codex.error != nil && !store.codex.requiresSignIn
    }

    private var anyRefreshFailed: Bool {
        cursorGrokRefreshFailed || codexRefreshFailed
    }

    private var failedRefreshProviders: [RefreshFailureNotice.Provider] {
        RefreshFailureNotice.providers(
            cursorGrokFailed: cursorGrokRefreshFailed,
            codexFailed: codexRefreshFailed
        )
    }

    private var statusRow: some View {
        // One spacing for refresh · freshness · layout icons · version (dividers are bare 1pt).
        HStack(spacing: Self.statusToolbarSpacing) {
            Button {
                guard !store.isRefreshingAll, !store.isRefreshing, !store.codex.isRefreshing else { return }
                Task { await store.refresh(.all) }
            } label: {
                RefreshArrow(isSpinning: refreshAllVisualSpinning,
                             color: refreshAllHovered || refreshAllFocused || refreshAllVisualSpinning
                             ? .white
                             : (anyRefreshFailed ? FreshnessBadgeView.warningAmber(colorScheme) : secondaryText))
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(PanelActionButtonStyle(
                isHovered: refreshAllHovered || refreshAllFocused,
                idleForeground: anyRefreshFailed ? FreshnessBadgeView.warningAmber(colorScheme) : secondaryText,
                highlightWhileDisabled: refreshAllVisualSpinning,
                idleBackground: anyRefreshFailed ? FreshnessBadgeView.warningFill : .clear,
                cornerRadius: PanelChrome.headerRefreshRadius
            ))
            .focused($refreshAllFocused)
            .task(id: store.isRefreshingAll) {
                if store.isRefreshingAll {
                    refreshAllVisualSpinning = true
                } else if refreshAllVisualSpinning {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    guard !Task.isCancelled else { return }
                    refreshAllVisualSpinning = false
                }
            }
            .onHover { refreshAllHovered = $0 }
            .disabled(!store.isRefreshingAll && (store.isRefreshing || store.codex.isRefreshing))
            .help(anyRefreshFailed
                  ? "Refresh all quotas · \(RefreshFailureNotice.joinNames(failedRefreshProviders)) failed · check connection"
                  : "Refresh all quotas")
            .accessibilityLabel(anyRefreshFailed ? "Refresh all quotas, some refreshes failed" : "Refresh all quotas")
            statusDivider
            TimelineView(.periodic(from: .now, by: 1)) { context in
                // Prefer clock times; if the row is tight (layout toggles + 3 providers),
                // drop times rather than wrapping "16:27" onto two lines.
                ViewThatFits(in: .horizontal) {
                    freshnessCluster(now: context.date, showTimes: true)
                    freshnessCluster(now: context.date, showTimes: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 4)
            statusDivider
            quotaLayoutControls
            statusDivider
            VersionChangelogButton(idleForeground: secondaryText)
        }
        .font(.system(size: 10))
        .foregroundStyle(secondaryText)
        .padding(.horizontal, PanelChrome.contentInset)
        .padding(.vertical, 2)
        .frame(minHeight: 20)
    }

    /// Gap between header toolbar peers (icons, dividers, version chip).
    private static let statusToolbarSpacing: CGFloat = 6

    private var statusDivider: some View {
        Rectangle().fill(divider).frame(width: 1, height: 12)
            .accessibilityHidden(true)
    }

    /// List / Cards / Pace chart / History — between freshness and version; display-only (no refresh).
    private var quotaLayoutControls: some View {
        HStack(spacing: Self.statusToolbarSpacing) {
            HStack(spacing: Self.statusToolbarSpacing) {
                quotaLayoutButton(
                    layout: .list,
                    icon: .system("list.bullet"),
                    accessibilityName: "List view"
                )
                quotaLayoutButton(
                    layout: .cards,
                    icon: .cardsLayout,
                    accessibilityName: "Card view"
                )
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Quota layout")

            quotaChartToggleButton
            quotaHistoryHeaderButton
        }
    }

    private func quotaLayoutButton(
        layout: QuotaViewLayout,
        icon: QuotaHeaderIconKind,
        accessibilityName: String
    ) -> some View {
        let selected = quotaView == layout
        return QuotaHeaderIconButton(
            icon: icon,
            selected: selected,
            idleForeground: secondaryText,
            help: accessibilityName,
            accessibilityLabel: accessibilityName,
            accessibilityValue: selected ? "Selected" : "Not selected"
        ) {
            quotaView = layout
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var quotaChartToggleButton: some View {
        QuotaHeaderIconButton(
            icon: .system("chart.xyaxis.line"),
            selected: showPaceChart,
            idleForeground: secondaryText,
            help: showPaceChart ? "Hide pace chart" : "Show pace chart",
            accessibilityLabel: "Pace chart",
            accessibilityValue: showPaceChart ? "Shown" : "Hidden"
        ) {
            showPaceChart.toggle()
        }
        .accessibilityAddTraits(showPaceChart ? .isSelected : [])
    }

    private var quotaHistoryHeaderButton: some View {
        QuotaHeaderIconButton(
            icon: .system("clock.arrow.circlepath"),
            selected: historyBrowser.showsHistory,
            idleForeground: secondaryText,
            help: "Quota history",
            accessibilityLabel: "Quota history",
            accessibilityValue: historyBrowser.showsHistory ? "Shown" : "Hidden"
        ) {
            historyBrowser.showsHistory = true
        }
        .accessibilityIdentifier("openQuotaHistory")
        .accessibilityAddTraits(historyBrowser.showsHistory ? .isSelected : [])
    }

    private func freshnessCluster(now: Date, showTimes: Bool) -> some View {
        HStack(spacing: 3) {
            refreshFamily(.cursor, date: store.lastCursorRefreshed, now: now, showTime: showTimes)
            Text("·")
            refreshFamily(.grok, date: store.lastGrokRefreshed, now: now, showTime: showTimes)
            if store.codex.enabled {
                Text("·")
                Image(nsImage: BarIcon.tintedAvatar(.codex, ink: NSColor(secondaryText), pointSize: 11))
                    .frame(width: 11, height: 11)
                if showTimes {
                    Text(timeText(store.codex.lastRefreshed))
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                if let date = store.codex.lastRefreshed {
                    FreshnessBadgeView(lastAt: date, now: now,
                        interval: store.codexPollIntervalSeconds(now: now),
                        isSpinning: store.codex.isRefreshing, accessibilityName: "Codex", compact: true,
                        refreshFailed: codexRefreshFailed) {
                        Task { await store.codex.refresh() }
                    }
                }
            }
        }
    }

    private func refreshFamily(_ family: RefreshFamily, date: Date?, now: Date, showTime: Bool = true) -> some View {
        HStack(spacing: 3) {
            Image(nsImage: BarIcon.tintedAvatar(family == .cursor ? .cursor : .grok,
                ink: NSColor(secondaryText), pointSize: 11)).frame(width: 11, height: 11)
            if showTime {
                Text(timeText(date))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if let date {
                FreshnessBadgeView(lastAt: date, now: now,
                    interval: store.pollIntervalSeconds(for: family, now: now),
                    isSpinning: store.isRefreshingFamily(family),
                    accessibilityName: family == .cursor ? "Cursor" : "Grok", compact: true,
                    refreshFailed: cursorGrokRefreshFailed) {
                    Task { await store.refresh(family == .cursor ? .cursor : .grok) }
                }
            }
        }
    }

    // MARK: - Meters

    /// Avatar + name left; formula metrics (used → reset) flush right.
    private var metersGrid: some View {
        VStack(alignment: .leading, spacing: 2) {
            meterRow(
                title: "Cursor Models",
                meter: store.cursorModels.projected(at: now),
                avatar: .cursor,
                series: .models,
                meterId: .cursor
            )
            .opacity(cursorGrokRefreshFailed ? 0.48 : 1)
            if showOtherModels {
                meterRow(
                    title: "Other Models",
                    meter: store.otherModels.projected(at: now),
                    avatar: .cursor,
                    series: .other,
                    meterId: .other
                )
                .opacity(cursorGrokRefreshFailed ? 0.48 : 1)
            }
            meterRow(
                title: "Grok Bot",
                meter: store.grokBot.projected(at: now),
                avatar: .grok,
                series: .grok,
                meterId: .grok
            )
            .opacity(cursorGrokRefreshFailed ? 0.48 : 1)
            if store.codex.enabled {
                ForEach(store.codex.displayWindows) { window in
                    codexMeterRow(window)
                }
            }
        }
        .padding(.horizontal, PanelChrome.contentInset)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quota meters")
    }

    @ViewBuilder
    private func meterRow(
        title: String,
        meter: QuotaMeter,
        avatar: BarIcon.Avatar,
        series: PaceHistorySeriesColor? = nil,
        meterId: PaceHistoryMeterId? = nil,
        expired: Bool = false,
        earlierWeeklyTiming: CodexEarlierWeeklyTiming? = nil
    ) -> some View {
        HStack(alignment: .center, spacing: 6) {
            if let series, let meterId {
                seriesAvatarButton(avatar, series: series, meterId: meterId)
            } else {
                Image(nsImage: BarIcon.tintedAvatar(avatar, ink: NSColor(secondaryText), pointSize: 14))
                    .frame(width: 14, height: 14)
            }

            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(primaryText)
                .lineLimit(1)
                .help(title)
                // Never squeeze the meter name into "Cursor Mod…" — the metric
                // cluster below absorbs row pressure instead.
                .fixedSize()

            if meter.isUnavailable {
                Text("unavailable")
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryText)
                Spacer(minLength: 8)
            } else {
                // Fixed trailing columns so used / elapsed / pace / reset line up
                // across rows; maxWidth:.infinity keeps the cluster flush right
                // regardless of title width (a collapsed Spacer used to drift it).
                HStack(spacing: 4) {
                    fact(icon: "sparkles", value: usedText(meter))
                        .frame(width: Self.pctColumnWidth, alignment: .trailing)
                        .help(usedHelp(meter))
                    op("÷")
                    fact(icon: "hourglass.bottomhalf.filled", value: elapsedText(meter))
                        .frame(width: Self.pctColumnWidth, alignment: .trailing)
                        .help(elapsedHelp(meter))
                    op("=")
                    paceFact(meter)
                        .frame(width: Self.pctColumnWidth, alignment: .trailing)
                        .help(paceHelp(meter))
                    if meter.percentUsed == nil || (meter.periodStart == nil && !meter.isUnavailable && (meter.percentUsed ?? 0) < 100) {
                        Text("—").foregroundStyle(secondaryText).frame(width: 14, height: 14)
                    } else {
                        alertSlot(for: meter)
                    }
                    op("→")
                    fact(icon: "timer", value: earlierWeeklyTiming?.listText ?? (expired ? "Reset passed" : resetText(meter)))
                        .frame(width: Self.resetColumnWidth, alignment: .trailing)
                        .help(earlierWeeklyTiming?.help ?? (expired ? "Reset passed · awaiting refresh" : resetHelp(meter)))
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(minHeight: 20)
    }

    private func codexMeterRow(_ window: CodexQuotaWindow) -> some View {
        let end = window.resetsAt.flatMap { $0 > now ? $0 : nil }
        let start = end.flatMap { end in window.duration.map { end.addingTimeInterval(-$0) } }
        let meter = QuotaMeter(name: "Codex", percentUsed: window.usedPercent,
            periodStart: start, periodEnd: end).projected(at: now)
        let blocker = CodexSiblingQuotaBlock.blockingWindow(
            for: window, windows: store.codex.windows, now: now
        )
        let blockedBySibling = blocker != nil
        let failed = store.codex.error != nil || store.codex.requiresSignIn
        let blockHint: String = {
            guard let blocker else { return "" }
            let name = CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow(blocker)
                ? "5-hour"
                : (blocker.durationLabel.isEmpty ? blocker.title : blocker.durationLabel)
            return "Blocked · waits on \(name)"
        }()
        return meterRow(title: window.title, meter: meter, avatar: .codex,
                        series: window.slot == "primary" ? .codex : .codexSecondary,
                        meterId: CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow(window) ? nil : .codex(window.id),
                        expired: window.resetsAt.map { $0 <= now } ?? false,
                        earlierWeeklyTiming: CodexEarlierWeeklyTiming(window: window, windows: store.codex.windows, now: now))
            .opacity(failed ? 0.48 : (blockedBySibling ? 0.72 : 1))
            .saturation(failed ? 1 : (blockedBySibling ? 0.85 : 1))
            .accessibilityHint(blockHint)
    }

    private static let pctColumnWidth: CGFloat = 46
    private static let resetColumnWidth: CGFloat = 98

    private func seriesAvatarButton(
        _ avatar: BarIcon.Avatar,
        series: PaceHistorySeriesColor,
        meterId: PaceHistoryMeterId
    ) -> some View {
        let cycle = seriesFilter.avatarCycle(for: meterId)
        let ink = Self.nsColor(hex: series.hex)
        return Button {
            seriesFilter = seriesFilter.cycling(tapped: meterId)
        } label: {
            Image(nsImage: BarIcon.tintedAvatar(avatar, ink: ink, pointSize: 14))
                .frame(width: 14, height: 14)
                .opacity(cycle == .dim || cycle == .hide ? 0.32 : 1)
                .saturation(cycle == .hide ? 0.65 : 1)
                .overlay {
                    if cycle == .solo {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .strokeBorder(Color(nsColor: ink).opacity(0.55), lineWidth: 1.5)
                            .frame(width: 16, height: 16)
                    }
                }
        }
        .buttonStyle(.plain)
        .help(seriesFilterHelp(cycle: cycle))
        .accessibilityLabel("\(titleForMeter(meterId)) chart filter")
        .accessibilityValue(seriesFilterAccessibilityValue(cycle: cycle, meterId: meterId))
        .accessibilityHint("Cycles chart: solo, hide, all")
    }

    private func titleForMeter(_ id: PaceHistoryMeterId) -> String {
        switch id {
        case .cursor: return "Cursor Models"
        case .other: return "Other Models"
        case .grok: return "Grok Bot"
        case .codex(let id): return store.codex.windows.first(where: { $0.id == id })?.title ?? "Codex"
        }
    }

    private func seriesFilterHelp(cycle: PaceHistorySeriesAvatarCycle) -> String {
        switch cycle {
        case .solo: return "Chart: showing only this · click to hide"
        case .hide: return "Chart: hidden · click to show all"
        case .dim, .all: return "Chart: solo → hide → all"
        }
    }

    private func seriesFilterAccessibilityValue(
        cycle: PaceHistorySeriesAvatarCycle,
        meterId: PaceHistoryMeterId
    ) -> String {
        switch seriesFilter.mode {
        case .all:
            return "all series"
        case .solo:
            return cycle == .solo ? "solo" : "dimmed"
        case .hide:
            return seriesFilter.focus == meterId ? "hidden" : "shown"
        }
    }

    private static func nsColor(hex: String) -> NSColor {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard h.count == 6, let n = UInt32(h, radix: 16) else {
            return NSColor.secondaryLabelColor
        }
        return NSColor(
            calibratedRed: CGFloat((n >> 16) & 0xff) / 255,
            green: CGFloat((n >> 8) & 0xff) / 255,
            blue: CGFloat(n & 0xff) / 255,
            alpha: 1
        )
    }

    private func alertSlot(for meter: QuotaMeter) -> some View {
        let kind = alertKind(for: meter)
        let symbol = PaceMeterPresentation.alertSymbolName(kind: kind)
        let tint = PaceMeterPresentation.alertTint(kind: kind)
        return Image(systemName: symbol)
            .font(.system(size: 12))
            .foregroundStyle(alertColor(tint))
            .frame(width: 14, height: 14)
            .accessibilityLabel(alertAccessibility(kind))
    }

    private func fact(icon: String, value: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(secondaryText.opacity(0.9))
                .frame(width: 11, height: 11)
            Text(value)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(secondaryText)
        }
    }

    private func paceFact(_ meter: QuotaMeter) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 10))
                .foregroundStyle(secondaryText.opacity(0.9))
                .frame(width: 11, height: 11)
            Text(paceLabel(meter))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(secondaryText)
        }
    }

    private func op(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255))
            .frame(minWidth: 9)
    }

    // MARK: - Chart well

    private var historyWell: some View {
        VStack(alignment: .leading, spacing: 6) {
            HistoryToolbarRow(
                onLivePace: { historyBrowser.showsHistory = false },
                onOpenChart: {
                    historyBrowser.detachToWindow()
                    ownedMenuActions.openChart()
                }
            )
            LiveQuotaHistoryChart(store: store, history: historyBrowser, detached: false)
        }
    }

    private var chartWell: some View {
        let weekly = CodexFiveHourWeeklyRatioWindows.weeklyWindow(from: chartCodexWindows)
        let observations = store.codexHistoryObservations
        let weeks = CodexWeeklyHistoryPeriod.history(records: observations, live: weekly)
        let currentWeek = store.codexCurrentWeek
        let accountID = store.codex.activeAccountID
        return VStack(alignment: .leading, spacing: 0) {
            PaceHistoryChart(
                cursorThresholds: cursorThresholds,
                grokThresholds: grokThresholds,
                series: historySeries,
                showOtherModels: showOtherModels,
                // Detached → Focus chart only while the Quota Chart is not key.
                focusDetachedQuotaHistory: historyBrowser.showsFocusDetachedChartControl
                    ? { MenuBarActivationPolicy.focusQuotaChartWindow() }
                    : nil,
                fiveHourWeeklyRatioRecords: store.codex.enabled && !store.codex.requiresSignIn
                    ? store.fiveHourWeeklyRatioRecords.filter { $0.accountID == nil || $0.accountID == accountID }
                    : [],
                fiveHourWeeklyRatioTrackingEnabled: store.codex.trackFiveHourWeeklyRatio,
                codexCurrentWeek: currentWeek,
                codexWeeks: weeks,
                codexWeeklyShortWindows: CodexWeeklyShortWindow.history(
                    records: observations,
                    live: CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows)?.short,
                    liveAccountID: accountID
                ),
                codexWeeklySamples: { store.paceHistoryStore.weeklySeries(for: $0, accountID: accountID) },
                seriesNames: Dictionary(uniqueKeysWithValues: chartCodexWindows.map { (.codex($0.id), $0.title) }),
                seriesFilter: seriesFilter,
                xDomain: $paceChartXDomain,
                fiveHourOpen: $paceFiveHourOpen
            )
            .id(store.paceHistoryEpoch)
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background {
            PanelChrome.fill(Color.primary.opacity(0.045), minimum: PanelChrome.trackMinimum)
                .overlay {
                    PanelChrome.strokeBorder(divider.opacity(0.8), lineWidth: 0.5, minimum: PanelChrome.trackMinimum)
                }
        }
        // No zoom side-veil: Swift Charts clips marks to the plot box, so the
        // well pad never receives spilled ink. Washing empty pads read as white
        // strips that covered the quota line and inset Y labels.
        .clipShape(PanelChrome.continuous(minimum: PanelChrome.trackMinimum))
        .containerShape(PanelChrome.continuous(minimum: PanelChrome.trackMinimum))
        #if DEBUG
        // A GeometryReader is laid out with the chart well, so this records the
        // first panel layout after the menu's `onAppear` timestamp.
        .background {
            GeometryReader { _ in
                Color.clear
                    .onChange(of: menuOpenStart, initial: true) { _, start in
                        guard let start else { return }
                        let elapsed = Date().timeIntervalSince(start) * 1_000
                        print(
                            String(
                                format: "QuotAI menu panel first layout: %.1f ms",
                                elapsed
                            )
                        )
                        menuOpenStart = nil
                    }
            }
        }
        #endif
    }

    private var historySeries: [PaceHistoryMeterId: [PaceHistorySample]] {
        _ = store.paceHistoryEpoch
        var map: [PaceHistoryMeterId: [PaceHistorySample]] = [:]
        for id in PaceHistoryMeterId.allCases {
            map[id] = store.paceHistoryStore.series(for: id)
        }
        for window in chartCodexWindows {
            let id = PaceHistoryMeterId.codex(window.id)
            map[id] = store.paceHistoryStore.series(for: id)
        }
        return map
    }

    private var chartCodexWindows: [CodexQuotaWindow] {
        guard store.codex.enabled else { return [] }
        return store.codex.displayWindows.filter { !CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow($0) }
    }

    private var cursorChartPeriod: ClosedRange<Date>? {
        guard let start = store.cursorModels.periodStart ?? store.otherModels.periodStart,
              let end = store.cursorModels.periodEnd ?? store.otherModels.periodEnd,
              start < end else { return nil }
        return start...end
    }

    /// Live Cards/list windows: meter id + billing `periodStart` for notice relevance.
    private var liveQuotaPeriods: [(meterId: PaceHistoryMeterId, periodStart: Date)] {
        var periods: [(meterId: PaceHistoryMeterId, periodStart: Date)] = []
        if let start = store.cursorModels.periodStart {
            periods.append((.cursor, start))
        }
        if let start = store.otherModels.periodStart {
            periods.append((.other, start))
        }
        if let start = store.grokBot.periodStart {
            periods.append((.grok, start))
        }
        guard store.codex.enabled else { return periods }
        for window in store.codex.windows {
            guard let reset = window.resetsAt,
                  let duration = window.duration,
                  duration > 0 else { continue }
            periods.append((.codex(window.id), reset.addingTimeInterval(-duration)))
        }
        return periods
    }

    private var latestLiveDiscrepancy: CursorDiscrepancyEvent? {
        guard store.discrepancyDetectionEnabled else { return nil }
        return LiveQuotaPanelNotices.latestDiscrepancy(
            events: store.cursorDiscrepancyEvents,
            cursorPeriod: cursorChartPeriod
        )
    }

    private var latestLiveMidWindowReset: MidWindowQuotaResetEvent? {
        LiveQuotaPanelNotices.latestMidWindowReset(
            events: store.midWindowQuotaResetEvents.filter { event in
                guard case .codex = event.meterId else { return true }
                return store.codex.enabled && !store.codex.requiresSignIn
                    && event.accountID == store.codex.activeAccountID
            },
            livePeriods: liveQuotaPeriods
        )
    }

    private var showsBlockedNotice: Bool {
        store.codex.enabled
            && CodexQuotaSnapshot.shouldShowBlockedNotice(
                allowed: store.codex.ordinaryUsageAllowed,
                windows: store.codex.windows
            )
    }

    // MARK: - Notice dismissal

    private var dismissedPanelNotices: Set<String> {
        Set(dismissedPanelNoticesRaw.split(separator: "\n").map(String.init))
    }

    private func isDismissed(_ signature: String) -> Bool {
        PanelNoticeDismissals.isDismissed(signature, dismissed: dismissedPanelNotices)
    }

    private func dismissPanelNotice(_ signature: String) {
        dismissedPanelNoticesRaw = PanelNoticeDismissals.adding(signature, to: dismissedPanelNotices)
            .sorted()
            .joined(separator: "\n")
    }

    private var authNoticeSignature: String? {
        store.authError.map {
            PanelNoticeDismissals.textNotice(
                kind: "auth-\(store.authOutageID)",
                title: $0,
                body: "Sign in again or paste a token in Settings."
            )
        }
    }

    private var refreshFailureNoticeSignature: String? {
        failedRefreshProviders.isEmpty ? nil : PanelNoticeDismissals.textNotice(
            kind: "refreshFailure",
            title: RefreshFailureNotice.title(cursorGrokMessage: store.refreshError),
            body: RefreshFailureNotice.body(providers: failedRefreshProviders)
        )
    }

    private var modelDealNoticeSignature: String {
        PanelNoticeDismissals.modelDeals(signatures: store.cursorModelDeals.map(\.signature))
    }

    private var blockedNoticeSignature: String {
        PanelNoticeDismissals.textNotice(
            kind: "blocked",
            title: "Included usage blocked",
            body: "Included usage is currently blocked by Codex."
        )
    }

    private var showsAuthNotice: Bool {
        guard let signature = authNoticeSignature else { return false }
        return !isDismissed(signature)
    }

    private var showsRefreshFailureNotice: Bool {
        guard store.authError == nil,
              let signature = refreshFailureNoticeSignature else { return false }
        return !isDismissed(signature)
    }

    private var showsDiscrepancyNotice: Bool {
        guard let event = latestLiveDiscrepancy else { return false }
        return !isDismissed(PanelNoticeDismissals.discrepancy(event))
    }

    private var showsMidWindowResetNotice: Bool {
        guard let reset = latestLiveMidWindowReset else { return false }
        return !isDismissed(PanelNoticeDismissals.midWindowReset(eventID: reset.id))
    }

    private var showsModelDealNotice: Bool {
        store.cursorModelDealsEnabled && !store.cursorModelDeals.isEmpty
            && !isDismissed(modelDealNoticeSignature)
    }

    private var showsBlockedNoticeVisible: Bool {
        showsBlockedNotice && !isDismissed(blockedNoticeSignature)
    }

    private var showsNoticeStack: Bool {
        showsAuthNotice
            || showsRefreshFailureNotice
            || showsDiscrepancyNotice
            || showsModelDealNotice
            || showsMidWindowResetNotice
            || (showsBlockedNoticeVisible && quotaView == .list)
    }

    @ViewBuilder
    private var noticeStack: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let auth = store.authError, showsAuthNotice, let signature = authNoticeSignature {
                panelNotice(
                    title: auth,
                    when: "just now",
                    body: "Sign in again or paste a token in Settings.",
                    dismissalSignature: signature,
                    auxButtonTitle: "Re-auth",
                    auxButtonAction: { Task { await store.reauthFromCursor() } },
                    auxButtonHelp: "Re-auth from Cursor"
                )
            } else if showsRefreshFailureNotice, let signature = refreshFailureNoticeSignature {
                panelNotice(
                    title: RefreshFailureNotice.title(cursorGrokMessage: store.refreshError),
                    when: "just now",
                    body: RefreshFailureNotice.body(providers: failedRefreshProviders),
                    dismissalSignature: signature
                )
            }

            if let event = latestLiveDiscrepancy, showsDiscrepancyNotice {
                panelNotice(
                    title: "Cursor usage discrepancy",
                    when: discrepancyWhen(for: event),
                    body: discrepancyText(for: event),
                    action: { historyBrowser.openEvents(discrepancy: event) },
                    accessibilityHint: "Opens History Events for this discrepancy",
                    dismissalSignature: PanelNoticeDismissals.discrepancy(event)
                )
            }

            if showsModelDealNotice {
                panelNotice(
                    title: "Cursor model deal",
                    when: "now",
                    body: store.cursorModelDeals
                        .map { "\($0.displayName) — \($0.badgeLabel)" }
                        .joined(separator: "\n"),
                    icon: "tag.fill",
                    iconColor: Color(red: 0x2d / 255, green: 0xb8 / 255, blue: 0x4e / 255),
                    dismissalSignature: modelDealNoticeSignature
                )
            }

            if let reset = latestLiveMidWindowReset, showsMidWindowResetNotice {
                panelNotice(
                    title: "Mid-window quota reset",
                    when: midWindowResetWhen(for: reset),
                    body: midWindowResetText(for: reset),
                    action: { historyBrowser.openEvents(reset: reset) },
                    accessibilityHint: "Opens History Events for this mid-window reset",
                    dismissalSignature: PanelNoticeDismissals.midWindowReset(eventID: reset.id)
                )
            }

            if showsBlockedNoticeVisible {
                panelNotice(
                    title: "Included usage blocked",
                    when: "just now",
                    body: "Included usage is currently blocked by Codex.",
                    dismissalSignature: blockedNoticeSignature
                )
            }
        }
    }

    private func panelNotice(
        title: String,
        when: String,
        body: String,
        action: (() -> Void)? = nil,
        accessibilityHint: String? = nil,
        icon: String = "exclamationmark.triangle.fill",
        iconColor: Color = .orange,
        dismissalSignature: String,
        auxButtonTitle: String? = nil,
        auxButtonAction: (() -> Void)? = nil,
        auxButtonHelp: String? = nil
    ) -> some View {
        let header = HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
            Spacer(minLength: 8)
            Text(when)
                .font(.system(size: 10))
                .foregroundStyle(secondaryText)
                .multilineTextAlignment(.trailing)
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(secondaryText)
            }
        }
        let bodyText = Text(body)
            .font(.system(size: 10))
            .foregroundStyle(secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        // Dismiss shares the body's line (trailing); the body yields width
        // and wraps beside it. The History action therefore sits on the
        // header and body separately — one wrapped button would nest the
        // Dismiss button inside a button. The header button carries the
        // combined accessibility label; the body button is mouse-only.
        let headerContent = Group {
            if let action {
                Button(action: action) { header }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(title). \(when). \(body)")
                    .accessibilityHint(accessibilityHint ?? "Opens History Events")
                    .accessibilityAddTraits(.isButton)
            } else {
                header
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(title). \(when). \(body)")
            }
        }
        let bodyRow = HStack(alignment: .top, spacing: 8) {
            Group {
                if let action {
                    Button(action: action) { bodyText }
                        .buttonStyle(.plain)
                        .accessibilityHidden(true)
                } else {
                    bodyText
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let auxButtonTitle, let auxButtonAction {
                Button(action: auxButtonAction) {
                    Text(auxButtonTitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(secondaryText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(auxButtonHelp ?? auxButtonTitle)
                .accessibilityLabel(auxButtonHelp ?? auxButtonTitle)
            }
            PanelNoticeDismissButton(noticeTitle: title, secondaryText: secondaryText) {
                dismissPanelNotice(dismissalSignature)
            }
        }

        return HStack(alignment: .top, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                headerContent
                bodyRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// "Dismiss" affordance on a panel notice's text line: hides this notice
    /// instance for good; future notices with a different signature still appear.
    struct PanelNoticeDismissButton: View {
        let noticeTitle: String
        let secondaryText: Color
        let action: () -> Void

        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                Text("Dismiss")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(isHovered ? Color.primary : secondaryText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(isHovered ? 0.08 : 0)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .help("Dismiss this notice")
            .accessibilityLabel("Dismiss \(noticeTitle) notice")
        }
    }

    private func discrepancyWhen(for event: CursorDiscrepancyEvent) -> String {
        event.timestamp.formatted(
            .dateTime.day().month(.abbreviated).year().hour().minute()
        )
    }

    private func discrepancyText(for event: CursorDiscrepancyEvent) -> String {
        let meter = event.meter == .cursorModels ? "Cursor Models" : "Other Models"
        let direction: String
        switch event.kind {
        case .unbilledActivity:
            direction = "\(meter): activity was not reflected in the meter"
        case .unattributedQuotaChange:
            direction = "\(meter): meter increased without local activity"
        }
        let models = event.displayModelLabel
        let modelsSuffix = models == "—" ? "" : " · \(models)"
        return "\(direction)\(modelsSuffix)"
    }

    private func midWindowResetWhen(for event: MidWindowQuotaResetEvent) -> String {
        event.afterTimestamp.formatted(
            .dateTime.day().month(.abbreviated).year().hour().minute()
        )
    }

    private func midWindowResetText(for event: MidWindowQuotaResetEvent) -> String {
        let meter: String
        switch event.meterId {
        case .cursor: meter = "Cursor Models"
        case .other: meter = "Other Models"
        case .grok: meter = "Grok Bot"
        case .codex(let id):
            meter = store.codex.displayWindows.first(where: { $0.id == id })?.title ?? "Codex"
        }
        let before = String(format: "%.1f", event.beforeUsedPct)
        let after = String(format: "%.1f", event.afterUsedPct)
        return "\(meter): \(before)% → \(after)% used"
    }

    // MARK: - Actions

    private func actionRow(_ title: String, shortcut: String? = nil, action: @escaping () -> Void) -> some View {
        PanelActionRow(title: title, shortcut: shortcut, action: action)
    }

    @ViewBuilder
    private var settingsRow: some View {
        actionRow("Settings…", shortcut: "⌘,") {
            #if !PANEL_PREVIEW
                ownedMenuActions.openSettings()
            #endif
        }
        #if !PANEL_PREVIEW
            .keyboardShortcut(",", modifiers: .command)
        #endif
    }

    @ViewBuilder
    private var aboutRow: some View {
        actionRow("About") {
            #if !PANEL_PREVIEW
                ownedMenuActions.dismiss()
                AboutWindowHost.shared.showAbout()
            #endif
        }
    }

    /// Compact: Settings and About share one line, split by the same gutter and divider as the pinned columns.
    /// Normal: one row each.
    @ViewBuilder
    private var settingsAndAboutRows: some View {
        if MenuRowMetrics(density: menuPinDensity).columns > 1 {
            HStack(spacing: 0) {
                settingsRow
                    .frame(maxWidth: .infinity)
                    .padding(.trailing, 6)
                aboutRow
                    .frame(maxWidth: .infinity)
                    .padding(.leading, 6)
            }
            .overlay(alignment: .center) {
                PanelColumnDivider()
            }
        } else {
            settingsRow
            aboutRow
        }
    }

    private var panelSeparator: some View {
        PanelRule()
    }

    // MARK: - Copy helpers

    private func usedText(_ meter: QuotaMeter) -> String {
        guard let pct = meter.percentUsed else { return "—" }
        return QuotaPercent.format(pct)
    }

    private func elapsedText(_ meter: QuotaMeter) -> String {
        guard let elapsed = meter.periodElapsedPercent(now: now) else { return "—" }
        return QuotaPercent.format(elapsed)
    }

    private func resetText(_ meter: QuotaMeter) -> String {
        guard let seconds = meter.secondsRemaining(at: now) else { return "—" }
        return RemainingTime.formatDetailed(seconds: seconds) + " left"
    }

    private func paceLabel(_ meter: QuotaMeter) -> String {
        let exhausted = meter.pace?.daysToExhaustion == 0 || (meter.percentUsed ?? 0) >= 100
        return PaceMeterPresentation.pacePercentText(ratio: meter.pace?.ratio, exhausted: exhausted)
    }

    // MARK: - Hover tooltips (meter-row fact columns)

    /// `Used quota: 72.34%`
    private func usedHelp(_ meter: QuotaMeter) -> String {
        guard let pct = meter.percentUsed else { return "Used quota" }
        return "Used quota: \(String(format: "%.2f", pct))%"
    }

    /// `Elapsed billing period: 24d 21h of 30d → 79.17%`
    private func elapsedHelp(_ meter: QuotaMeter) -> String {
        guard let start = meter.periodStart, let end = meter.periodEnd,
              end.timeIntervalSince(start) > 0 else {
            return "Elapsed share of the billing period"
        }
        let total = end.timeIntervalSince(start)
        let gone = max(0, now.timeIntervalSince(start))
        let base = "Elapsed billing period: "
            + "\(RemainingTime.formatDetailed(seconds: gone)) of \(RemainingTime.formatDetailed(seconds: total))"
        guard let pct = meter.periodElapsedPercent(now: now) else { return base }
        return base + " → \(String(format: "%.2f", pct))%"
    }

    /// `Pace (used ÷ elapsed): 86.12%`
    private func paceHelp(_ meter: QuotaMeter) -> String {
        guard let ratio = meter.pace?.ratio else { return "Pace: used ÷ elapsed" }
        return "Pace (used ÷ elapsed): \(String(format: "%.2f", ratio * 100))%"
    }

    /// `Quota resets: 7 Nov 14:32` (absolute date when the period end is known)
    private func resetHelp(_ meter: QuotaMeter) -> String {
        if let end = meter.periodEnd {
            let day = end.formatted(.dateTime.month(.abbreviated).day())
            let time = end.formatted(.dateTime.hour().minute())
            return "Quota resets: \(day) \(time)"
        }
        guard let seconds = meter.secondsRemaining(at: now) else { return "Time until quota reset" }
        return "Time until quota reset: \(RemainingTime.formatDetailed(seconds: seconds))"
    }

    private func alertKind(for meter: QuotaMeter) -> PaceAlertKind {
        guard corridorAlertsEnabled, !meter.isUnavailable else { return .quiet }
        if let pct = meter.percentUsed,
           let start = meter.periodStart,
           let end = meter.periodEnd,
           let t = PaceCalculator.elapsedFraction(periodStart: start, periodEnd: end, now: now) {
            let thresholds = PaceAlertFamily.resolve(meterName: meter.name) == .grok
                ? grokThresholds
                : cursorThresholds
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

    private func alertColor(_ tint: SymbolTint) -> Color {
        switch tint {
        case .under: return Color(red: 0x0a / 255, green: 0x84 / 255, blue: 1)
        case .warning: return Color(red: 1, green: 0x9f / 255, blue: 0x0a / 255)
        case .critical: return Color(red: 1, green: 0x45 / 255, blue: 0x3a / 255)
        case .neutral, .ok: return secondaryText.opacity(0.45)
        }
    }

    private func alertAccessibility(_ kind: PaceAlertKind) -> String {
        switch kind {
        case .under: return "Under corridor"
        case .over: return "Over corridor"
        case .exhausted: return "Exhausted"
        case .quiet: return "On corridor"
        }
    }

    private func timeText(_ date: Date?) -> String {
        guard let date else { return "—" }
        return LastRefreshStatus.format24Hour(date)
    }

    static func relativeAgo(from: Date, to: Date) -> String {
        let ms = max(0, to.timeIntervalSince(from) * 1000)
        if ms < 45_000 { return "just now" }
        let mins = Int((ms / 60_000).rounded())
        if mins < 60 { return "\(mins)m ago" }
        let hrs = Int((Double(mins) / 60).rounded())
        if hrs < 36 { return "\(hrs)h ago" }
        let days = Int((Double(hrs) / 24).rounded())
        return "\(days)d ago"
    }

    // MARK: - Tokens

    private var primaryText: Color {
        colorScheme == .dark
            ? Color(red: 0xf5 / 255, green: 0xf5 / 255, blue: 0xf7 / 255)
            : Color(red: 0x1d / 255, green: 0x1d / 255, blue: 0x1f / 255)
    }

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(red: 0xa1 / 255, green: 0xa1 / 255, blue: 0xa6 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    private var divider: Color {
        colorScheme == .dark
            ? Color(red: 0x3a / 255, green: 0x3a / 255, blue: 0x3c / 255)
            : Color(red: 0xd2 / 255, green: 0xd2 / 255, blue: 0xd7 / 255)
    }

}

/// Proto action row: hover/press → `--menu-hover` fill + white label (incl. shortcut).
/// Hover state lives on the row (not inside `ButtonStyle`) so MenuBarExtra windows get
/// `onContinuousHover` the same way the chart overlay does.
struct PanelActionRow: View {
    let title: String
    var shortcut: String? = nil
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.menuRowMetrics) private var metrics

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .opacity(0.55)
                        .padding(.leading, 16)
                }
            }
            .font(.system(size: metrics.fontSize))
            .padding(.horizontal, metrics.inset)
            .padding(.vertical, 2)
            .frame(minHeight: metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelActionButtonStyle(isHovered: isEnabled && isHovered))
        .onContinuousHover { phase in
            switch phase {
            case .active:
                isHovered = true
            case .ended:
                isHovered = false
            }
        }
    }
}

private enum QuotaHeaderIconKind {
    case system(String)
    /// Two stacked rounded cards — matches the Cards prototype header glyph.
    case cardsLayout
}

/// Compact 16 pt header icon control (List / Cards / Pace chart / History).
private struct QuotaHeaderIconButton: View {
    var icon: QuotaHeaderIconKind
    var selected: Bool
    var idleForeground: Color
    var help: String
    var accessibilityLabel: String
    var accessibilityValue: String
    var action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            iconContent
                .frame(width: 12, height: 12)
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(
            PanelActionButtonStyle(
                isHovered: isHovered,
                idleForeground: idleForeground,
                idleBackground: selected
                    ? Color.primary.opacity(0.08)
                    : .clear,
                cornerRadius: PanelChrome.headerButtonRadius
            )
        )
        .help(help)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
        .onContinuousHover { phase in
            switch phase {
            case .active:
                isHovered = true
            case .ended:
                isHovered = false
            }
        }
    }

    @ViewBuilder
    private var iconContent: some View {
        switch icon {
        case .system(let name):
            Image(systemName: name)
                .font(.system(size: 10, weight: .regular))
        case .cardsLayout:
            QuotaCardsLayoutGlyph()
        }
    }
}

/// Prototype Card-view glyph: two stacked 11×4 rounded rects in a 16×16 viewBox.
private struct QuotaCardsLayoutGlyph: View {
    var body: some View {
        Canvas { context, size in
            let s = size.width / 16
            let style = StrokeStyle(lineWidth: 1.2 * s, lineCap: .round, lineJoin: .round)
            let t = CGAffineTransform(scaleX: s, y: s)
            for rect in [
                CGRect(x: 2.5, y: 2.5, width: 11, height: 4),
                CGRect(x: 2.5, y: 9.5, width: 11, height: 4),
            ] {
                var path = Path(roundedRect: rect, cornerRadius: 1)
                path = path.applying(t)
                context.stroke(path, with: .foreground, style: style)
            }
        }
    }
}

/// Header version chip: same white-on-blue hover/press as action rows; opens changelog.
private struct VersionChangelogButton: View {
    var idleForeground: Color
    @Environment(\.ownedMenuActions) private var ownedMenuActions

    @State private var isHovered = false

    var body: some View {
        Button {
            #if !PANEL_PREVIEW
                ownedMenuActions.dismiss()
                AboutWindowHost.shared.showChangelog()
            #endif
        } label: {
            Text("v\(QuotAIAboutInfo.versionLabel)")
                .monospacedDigit()
                .padding(.horizontal, 5)
                .frame(height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(
            PanelActionButtonStyle(
                isHovered: isHovered,
                idleForeground: idleForeground.opacity(0.72),
                cornerRadius: PanelChrome.headerButtonRadius
            )
        )
        .help("Release notes")
        .accessibilityLabel("Version \(QuotAIAboutInfo.versionLabel)")
        .accessibilityHint("Opens release notes")
        .onContinuousHover { phase in
            switch phase {
            case .active:
                isHovered = true
            case .ended:
                isHovered = false
            }
        }
    }
}

/// Shapes the actual MenuBarExtra frame, including the material behind the hosted view.
struct MenuBarWindowChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay {
                PanelChrome.continuous(minimum: PanelChrome.windowRadius)
                    .strokeBorder(.white.opacity(0.36), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .background {
                MenuBarWindowMask()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

private struct MenuBarWindowMask: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { FrameView() }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? FrameView)?.scheduleCornerUpdate()
    }

    private final class FrameView: NSView {
        private var cornerUpdatePending = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleCornerUpdate()
        }

        func scheduleCornerUpdate() {
            guard !cornerUpdatePending else { return }
            cornerUpdatePending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.cornerUpdatePending = false
                self.updateWindowCorners()
            }
        }

        private func updateWindowCorners() {
            guard let window, var frameView = window.contentView else { return }
            while let superview = frameView.superview {
                frameView = superview
            }
            frameView.wantsLayer = true
            guard let frameLayer = frameView.layer else { return }
            let radius = PanelChrome.windowRadius
            guard frameLayer.cornerRadius != radius
                    || frameLayer.cornerCurve != .continuous
                    || !frameLayer.masksToBounds else { return }

            window.isOpaque = false
            window.backgroundColor = .clear

            // A layer corner follows the window during Live Pace and History resizing.
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            frameLayer.cornerCurve = .continuous
            frameLayer.cornerRadius = radius
            frameLayer.masksToBounds = true
            CATransaction.commit()

            window.invalidateShadow()
        }
    }
}

/// Shared panel control chrome. Explicit continuous radii — `ConcentricRectangle` resolves
/// to sharp corners inside MenuBarExtra (containerShape does not propagate reliably there).
enum PanelChrome {
    static let windowRadius: CGFloat = 12
    static let edgeInset: CGFloat = 5
    static let contentInset: CGFloat = 7
    static let cardPadding: CGFloat = 8
    static let warningInset: CGFloat = 14

    static let buttonRadius: CGFloat = 8
    static let headerButtonRadius: CGFloat = 6
    static let headerRefreshRadius: CGFloat = 6
    static let trackMinimum: CGFloat = 8
    static let badgeMinimum: CGFloat = 6

    static func quotaTextInset(for layout: QuotaViewLayout) -> CGFloat {
        contentInset + (layout == .cards ? cardPadding : 0)
    }

    static func continuous(minimum: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: minimum, style: .continuous)
    }

    @ViewBuilder
    static func fill<S: ShapeStyle>(_ style: S, minimum: CGFloat) -> some View {
        continuous(minimum: minimum).fill(style)
    }

    @ViewBuilder
    static func strokeBorder<S: ShapeStyle>(_ style: S, lineWidth: CGFloat, minimum: CGFloat) -> some View {
        continuous(minimum: minimum).strokeBorder(style, lineWidth: lineWidth)
    }
}

/// Hover/press → menu-blue fill + white label. Hover state is passed in so MenuBarExtra gets continuous hover.
struct PanelActionButtonStyle: ButtonStyle {
    var isHovered: Bool
    var idleForeground: Color? = nil
    var highlightWhileDisabled = false
    var idleBackground: Color = .clear
    var cornerRadius: CGFloat = PanelChrome.buttonRadius
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    private var normalText: Color {
        colorScheme == .dark
            ? Color(red: 0xf5 / 255, green: 0xf5 / 255, blue: 0xf7 / 255)
            : Color(red: 0x1d / 255, green: 0x1d / 255, blue: 0x1f / 255)
    }

    /// Menu blue highlight (`--menu-hover` in the proto) with a white label.
    private var highlightFill: Color {
        Color(red: 0x0a / 255, green: 0x82 / 255, blue: 1)
    }

    func makeBody(configuration: Configuration) -> some View {
        let highlighted = (isEnabled && (configuration.isPressed || isHovered)) || highlightWhileDisabled
        let fill = highlighted ? highlightFill : idleBackground
        return configuration.label
            .foregroundStyle(highlighted ? Color.white : (idleForeground ?? normalText))
            .background {
                PanelChrome.fill(fill, minimum: cornerRadius)
            }
    }
}
