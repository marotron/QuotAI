import AppKit
import SwiftUI
import QuotAICore

struct SettingsView: View {
    @ObservedObject var store: QuotaStore

    @AppStorage("iconColorMode") private var iconColorMode: IconColorMode = .byLevel
    @AppStorage(IconLook.storageKey) private var iconLook: IconLook = .rings
    @AppStorage("showRemaining") private var showRemaining = false
    @AppStorage("showPercent") private var showUsedPercent = false
    @AppStorage("showElapsedPercent") private var showElapsedPercent = false
    @AppStorage("alternateElapsedRemaining") private var alternateElapsedRemaining = false
    @AppStorage("showAvatars") private var showAvatars = false
    @AppStorage("segmentElapsedRing") private var segmentElapsedRing = true
    @AppStorage(RingIcon.Reading.quotaRemainingKey) private var ringQuotaShowsRemaining = true
    @AppStorage(RingIcon.Reading.timeRemainingKey) private var ringTimeShowsRemaining = false
    @AppStorage("ringCenterContent") private var ringCenterContent: RingCenterContent = .icon
    @AppStorage("showOtherModels") private var showOtherModels = true
    @AppStorage(AppearancePreferences.reduceTransparencyKey) private var reduceTransparency = false
    @AppStorage(IconLook.nestCursorRingsKey) private var nestCursorRings = true
    @AppStorage(RingIcon.DealBesideStyle.storageKey) private var dealBesideStyle: RingIcon.DealBesideStyle = .verticalTag
    @AppStorage(MenuBarTextSize.storageKey) private var menuBarTextSize: MenuBarTextSize = .small
    @AppStorage(CursorBenchPreferences.maxCostPerTaskKey)
    private var cursorBenchMaxCostPerTask = CursorBenchPreferences.defaultMaxCostPerTask
    @AppStorage(CursorBenchPreferences.modelCountKey)
    private var cursorBenchModelCount = CursorBenchPreferences.defaultModelCount
    @AppStorage(CursorBenchPreferences.refreshIntervalDaysKey)
    private var cursorBenchRefreshIntervalDays = CursorBenchPreferences.defaultRefreshIntervalDays
    @AppStorage("quotaView") private var quotaView: QuotaViewLayout = .cards
    @AppStorage("blinkIncompleteElapsedSegments") private var blinkIncompleteElapsedSegments = false
    @AppStorage("colorElapsedByCorridor") private var colorElapsedByCorridor = false
    @AppStorage("showCorridorBorderLines") private var showCorridorBorderLines = false
    @AppStorage("corridorMarkerStyle") private var corridorMarkerStyle = "dots"
    @AppStorage("washUnusedUsageTrack") private var washUnusedUsageTrack = true
    @AppStorage(CardsBarMarkerMetrics.showCurrentElapsedKey) private var showCurrentElapsedMark = true
    @AppStorage("blinkSignificantPace") private var blinkSignificantPace = false

    @AppStorage("useSmartPaceAlerts") private var useSmartPaceAlerts = true
    @AppStorage("overMaxStartPct") private var overMaxStartPct = 40
    @AppStorage("overEmptyBeforePct") private var overEmptyBeforePct = 99
    @AppStorage("underAfterPct") private var underAfterPct = 40
    @AppStorage("underMinEndPct") private var underMinEndPct = 99
    @AppStorage("overCurvePct") private var overCurvePct = 35
    @AppStorage("underCurvePct") private var underCurvePct = 35
    @AppStorage("grokOverMaxStartPct") private var grokOverMaxStartPct = 35
    @AppStorage("grokOverEmptyBeforePct") private var grokOverEmptyBeforePct = 85
    @AppStorage("grokUnderAfterPct") private var grokUnderAfterPct = 40
    @AppStorage("grokUnderMinEndPct") private var grokUnderMinEndPct = 90
    @AppStorage("grokOverCurvePct") private var grokOverCurvePct = 20
    @AppStorage("grokUnderCurvePct") private var grokUnderCurvePct = 20
    @AppStorage("notifySignificantPace") private var notifySignificantPace = false
    @AppStorage("emailSignificantPace") private var emailSignificantPace = false

    @AppStorage("smtpHost") private var smtpHost = ""
    @AppStorage("smtpPort") private var smtpPort = 465
    @AppStorage("smtpUsername") private var smtpUsername = ""
    @AppStorage("smtpFrom") private var smtpFrom = ""
    @AppStorage("smtpTo") private var smtpTo = ""
    @AppStorage("smtpUseTLS") private var smtpUseTLS = true

    @AppStorage("pinRefreshAll") private var pinRefreshAll = true
    @AppStorage("pinRefreshCursor") private var pinRefreshCursor = false
    @AppStorage("pinRefreshGrok") private var pinRefreshGrok = false
    @AppStorage("pinRefreshInterval") private var pinRefreshInterval = false
    @AppStorage("pinColorMode") private var pinColorMode = false
    @AppStorage("pinIconLook") private var pinIconLook = false
    @AppStorage("pinShowOtherModels") private var pinShowOtherModels = false
    @AppStorage("pinShowAvatars") private var pinShowAvatars = false
    @AppStorage("pinShowPercent") private var pinShowUsedPercent = false
    @AppStorage("pinShowElapsedPercent") private var pinShowElapsedPercent = false
    @AppStorage("pinShowRemaining") private var pinShowRemaining = false
    @AppStorage("pinAlternateElapsedRemaining") private var pinAlternateElapsedRemaining = false
    @AppStorage("pinRingCenterContent") private var pinRingCenterContent = false
    @AppStorage("pinBlink") private var pinBlink = false
    @AppStorage("pinOpenCursorSpending") private var pinOpenCursorSpending = true
    @AppStorage("pinShowQuotaViewSwitch") private var pinShowQuotaViewSwitch = false
    @AppStorage("menuPinDensity") private var menuPinDensity: MenuPinDensity = .compact

    @State private var smtpPassword = ""
    @State private var emailStatus: String?
    @State private var notifyStatus = ""
    @State private var dialAlertTask: Task<Void, Never>?
    /// Ephemeral Settings focus — Cursor | Grok Bot corridor profile.
    @State private var alertFamilyFocus: PaceAlertFamily = .cursor

    /// Shared width for menu pickers so every dropdown control aligns on the right.
    private static let menuControlWidth: CGFloat = 180

    private var focusedThresholds: PaceAlertThresholds {
        PaceAlertThresholds(
            overMaxStartPct: Double(focusedOverMaxStartPct.wrappedValue),
            overEmptyBeforePct: Double(focusedOverEmptyBeforePct.wrappedValue),
            underAfterPct: Double(focusedUnderAfterPct.wrappedValue),
            underMinEndPct: Double(focusedUnderMinEndPct.wrappedValue),
            overCurvePct: Double(focusedOverCurvePct.wrappedValue),
            underCurvePct: Double(focusedUnderCurvePct.wrappedValue)
        )
    }

    private var focusedOverMaxStartPct: Binding<Int> {
        alertFamilyFocus == .grok ? $grokOverMaxStartPct : $overMaxStartPct
    }

    private var focusedOverEmptyBeforePct: Binding<Int> {
        alertFamilyFocus == .grok ? $grokOverEmptyBeforePct : $overEmptyBeforePct
    }

    private var focusedUnderAfterPct: Binding<Int> {
        alertFamilyFocus == .grok ? $grokUnderAfterPct : $underAfterPct
    }

    private var focusedUnderMinEndPct: Binding<Int> {
        alertFamilyFocus == .grok ? $grokUnderMinEndPct : $underMinEndPct
    }

    private var focusedOverCurvePct: Binding<Int> {
        alertFamilyFocus == .grok ? $grokOverCurvePct : $overCurvePct
    }

    private var focusedUnderCurvePct: Binding<Int> {
        alertFamilyFocus == .grok ? $grokUnderCurvePct : $underCurvePct
    }

    private var focusedMeter: QuotaMeter {
        alertFamilyFocus == .grok ? store.grokBot : store.cursorModels
    }

    private var focusedPeriodLength: TimeInterval? {
        PeriodDuration.length(
            periodStart: focusedMeter.periodStart,
            periodEnd: focusedMeter.periodEnd
        )
    }

    private var focusedPeriodBadge: String? {
        focusedPeriodLength.map(PeriodDuration.badgeLabel(seconds:))
    }

    private var chartMeters: [PaceAlertBandChartMeter] {
        var rows: [PaceAlertBandChartMeter] = []
        appendChartMeter(name: "Cursor", meter: store.cursorModels, family: .cursor, into: &rows)
        if showOtherModels {
            appendChartMeter(name: "Other", meter: store.otherModels, family: .cursor, into: &rows)
        }
        appendChartMeter(name: "Grok Bot", meter: store.grokBot, family: .grok, into: &rows)
        return rows
    }

    private var iconHelp: String {
        if iconLook == .bars {
            return "Show icons beside the tracks. In Color mode, the Cursor icon can alternate when Models and Other Models have opposing pace alerts."
        }
        return "Show icons beside the dials or inside them when Center is set to Icon."
    }

    private var showsRingReadings: Bool {
        iconLook == .rings
    }

    var body: some View {
        TabView {
            displayTab.tabItem { Label("Display", systemImage: "paintpalette") }
            accountTab.tabItem { Label("Account", systemImage: "person.crop.circle") }
            refreshTab.tabItem { Label("Refresh", systemImage: "arrow.clockwise") }
            alertsTab.tabItem { Label("Alerts", systemImage: "bell") }
            emailTab.tabItem { Label("Email", systemImage: "envelope") }
            pinsTab.tabItem { Label("Menu pins", systemImage: "pin") }
        }
        .frame(width: 460, height: 620)
        .modifier(QuotAIWindowSurface())
        .onAppear {
            SettingsWindowElevator.raise()
            SettingsWindowElevator.fitSettingsWindowToContent()
            smtpPassword = EmailAlertService.loadPassword() ?? ""
        }
        .onDisappear {
            MenuBarActivationPolicy.restoreAccessoryIfIdle()
        }
    }

    private var displayTab: some View {
        settingsForm {
            Section {
                menuPicker("Menu bar style", selection: $iconLook) {
                    ForEach(IconLook.allCases, id: \.self) { look in
                        Text(look.pickerTitle).tag(look)
                    }
                }
                menuPicker("Color mode", selection: $iconColorMode) {
                    ForEach(IconColorMode.allCases, id: \.self) { mode in
                        Text(mode.pickerTitle).tag(mode)
                    }
                }
                settingsRow(help: "Size of the text beside the dials and motifs in the menu bar (Rings only). Small is 10pt and Large is 12pt.") {
                    menuPicker("Menu bar text size", selection: $menuBarTextSize) {
                        ForEach(MenuBarTextSize.allCases, id: \.self) { size in
                            Text(size.pickerTitle).tag(size)
                        }
                    }
                }
                settingsRow(help: "Use solid backgrounds throughout QuotAI.") {
                    Toggle("Reduce transparency", isOn: $reduceTransparency)
                }
            }

            Section {
                Toggle("Show Other Models", isOn: $showOtherModels)
                settingsRow(help: "With Rings selected and Other Models visible, show both Cursor quotas in one dial.") {
                    Toggle("Nest Cursor rings", isOn: $nestCursorRings)
                }
                settingsRow(help: "How an active model deal's timeout renders beside the Cursor dials (Rings only; needs a dated deal). Beside Other Models when the Cursor dials are separate, otherwise beside the combined dial.") {
                    menuPicker("Deal countdown", selection: $dealBesideStyle) {
                        ForEach(RingIcon.DealBesideStyle.allCases, id: \.self) { style in
                            Text(style.pickerTitle).tag(style)
                        }
                    }
                }
            } header: {
                Text("Cursor")
            }

            Section {
                settingsRow(help: "Rankings keeps models at or under this cost per task, then takes the best scores.") {
                    HStack {
                        Text("Max cost / task")
                        Spacer()
                        Text(CursorBenchChartZoom.moneyTickLabel(cursorBenchMaxCostPerTask))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Stepper(
                            "",
                            value: $cursorBenchMaxCostPerTask,
                            in: CursorBenchPreferences.maxCostRange,
                            step: 1
                        )
                        .labelsHidden()
                    }
                }
                settingsRow(help: "After applying the cost ceiling, plot at most this many models (from the cached top \(CursorBenchPreferences.fullListLimit)).") {
                    HStack {
                        Text("Model count")
                        Spacer()
                        Text("\(cursorBenchModelCount)")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Stepper(
                            "",
                            value: $cursorBenchModelCount,
                            in: CursorBenchPreferences.modelCountRange
                        )
                        .labelsHidden()
                    }
                }
                settingsRow(help: "How often QuotAI re-downloads the full CursorBench top \(CursorBenchPreferences.fullListLimit) list. The filtered chart cache rebuilds when this refresh lands or when the settings above change.") {
                    menuPicker("Full list refresh", selection: $cursorBenchRefreshIntervalDays) {
                        ForEach(CursorBenchPreferences.refreshIntervalDayChoices, id: \.self) { days in
                            Text(days == 1 ? "Every day" : "Every \(days) days").tag(days)
                        }
                    }
                }
            } header: {
                Text("CursorBench")
            } footer: {
                settingsInfo("Cards → Cursor → Rankings uses these filters. Offline or failed refreshes keep the last good cache, then the bundled list.")
            }
            .onChange(of: cursorBenchMaxCostPerTask) { _, value in
                let clamped = CursorBenchPreferences.clampMaxCost(value)
                if clamped != value { cursorBenchMaxCostPerTask = clamped }
            }
            .onChange(of: cursorBenchModelCount) { _, value in
                let clamped = CursorBenchPreferences.clampModelCount(value)
                if clamped != value { cursorBenchModelCount = clamped }
            }
            .onChange(of: cursorBenchRefreshIntervalDays) { _, value in
                let clamped = CursorBenchPreferences.clampRefreshIntervalDays(value)
                if clamped != value { cursorBenchRefreshIntervalDays = clamped }
            }

            CodexDisplaySettings(store: store.codex, showsRings: showsRingReadings)

            Section {
                Toggle("Highlight quota left", isOn: $ringQuotaShowsRemaining)
                Toggle("Highlight time left", isOn: $ringTimeShowsRemaining)
            } header: {
                Text("Highlight remaining")
            } footer: {
                settingsInfo("On dials, each highlight starts full and recedes clockwise with a beside % for what is left. On Cards, the bright usage/elapsed fill and timing labels emphasize the remainder; the used/elapsed boundary stays put.")
            }

            Section {
                settingsRow(help: "Choose the meter list or provider cards. The panel header also switches views, and Menu pins can add the switch under Actions.") {
                    menuPicker("Quota view", selection: $quotaView) {
                        ForEach(QuotaViewLayout.allCases, id: \.self) { layout in
                            Text(layout.pickerTitle).tag(layout)
                        }
                    }
                }
                settingsRow(help: "Blink the current partial elapsed segment on Cards.") {
                    Toggle("Blink incomplete elapsed segments", isOn: $blinkIncompleteElapsedSegments)
                }
                settingsRow(help: "Show the under- and over-pace thresholds on the Cards elapsed track. The scale runs from 0% used on the left to 100% on the right.") {
                    Toggle("Color elapsed by corridor", isOn: $colorElapsedByCorridor)
                }
                settingsRow(help: "Mark the under-pace, over-pace and 100% thresholds on Cards usage bars. Dots appear above the bar.") {
                    menuPicker("Corridor markers", selection: Binding(
                        get: { corridorMarkerStyle.isEmpty ? (showCorridorBorderLines ? "lines" : "none") : corridorMarkerStyle },
                        set: { corridorMarkerStyle = $0 }
                    )) {
                        Text("None").tag("none")
                        Text("Border lines").tag("lines")
                        Text("Dots").tag("dots")
                    }
                }
                settingsRow(help: "Tint the unused portion of Cards usage bars with a lighter shade of the current pace color.") {
                    Toggle("Wash unused usage track", isOn: $washUnusedUsageTrack)
                }
                settingsRow(help: "Mark the elapsed position on Cards usage, elapsed, 5-hour-in-weekly and monthly bars. The mark is dashed on usage bars.") {
                    Toggle("Current elapsed mark", isOn: $showCurrentElapsedMark)
                }
            } header: {
                Text("Window panel")
            }

            Section {
                settingsRow(help: iconHelp) {
                    Toggle("Show icons", isOn: $showAvatars)
                }
                Toggle(showsRingReadings && ringQuotaShowsRemaining ? "Show quota %" : "Show used %", isOn: $showUsedPercent)
                if iconLook == .bars {
                    Toggle("Show time to reset", isOn: $showRemaining)
                } else {
                    if !alternateElapsedRemaining {
                        Toggle(showsRingReadings && ringTimeShowsRemaining ? "Show time %" : "Show elapsed %", isOn: $showElapsedPercent)
                        Toggle("Show time to reset", isOn: $showRemaining)
                    }
                    settingsRow(help: "Show the time percentage and time to reset in the same spot, switching about every five seconds.") {
                        Toggle(ringTimeShowsRemaining ? "Alternate time % / time to reset" : "Alternate elapsed % / time to reset", isOn: $alternateElapsedRemaining)
                    }
                }
            } header: {
                Text("Beside meter")
            }

            if showsRingReadings {
                Section {
                    settingsRow(help: "Show one segment per hour or day in the quota window.") {
                        Toggle("Segment elapsed ring", isOn: $segmentElapsedRing)
                    }
                } header: {
                    Text("Elapsed ring")
                }

                Section {
                    settingsRow(help: "In Color mode, the nested Cursor icon can alternate when Models and Other Models have opposing pace alerts.") {
                        menuPicker("Center", selection: $ringCenterContent) {
                            ForEach(RingCenterContent.allCases, id: \.self) { content in
                                Text(content.pickerTitle).tag(content)
                            }
                        }
                    }
                } header: {
                    Text("Ring center")
                }
            }
        }
    }

    private func clockComponent(_ time: Binding<Int>, hours: Bool) -> Binding<Int> {
        Binding(
            get: { hours ? time.wrappedValue / 60 : time.wrappedValue % 60 },
            set: { value in
                time.wrappedValue = hours
                    ? value * 60 + time.wrappedValue % 60
                    : time.wrappedValue / 60 * 60 + value
            }
        )
    }

    @State private var confirmsQuotaHistoryDeletion = false
    @State private var quotaHistoryDeletionError: String?

    private var quotaHistorySettings: some View {
        Section("Quota history") {
            settingsRow(help: "Save readings for quota charts and tracking. Turning this off pauses Codex window tracking and Cursor discrepancy tracking. Live quotas still refresh.") {
                Toggle("Record quota history", isOn: $store.recordQuotaHistory)
            }
            settingsRow(help: "Applies when a window completes. Completed windows still get a compact 100×100 summary.") {
                Toggle("Keep previous window at full resolution", isOn: $store.keepPreviousQuotaWindowFullResolution)
                    .disabled(!store.recordQuotaHistory)
            }
            LabeledContent("Storage used", value: ByteCountFormatter.string(
                fromByteCount: store.paceHistoryStore.storedBytes, countStyle: .file
            ))
            settingsRow(help: quotaHistoryDeletionError
                ?? "Deletes saved quota chart readings for all accounts.") {
                Button("Delete quota reading history…") { confirmsQuotaHistoryDeletion = true }
            }
            .confirmationDialog("Delete quota reading history?", isPresented: $confirmsQuotaHistoryDeletion, titleVisibility: .visible) {
                Button("Delete history", role: .destructive) {
                    do {
                        try store.deleteQuotaReadingHistory()
                        quotaHistoryDeletionError = nil
                    } catch {
                        quotaHistoryDeletionError = "Could not finish deleting saved readings. You can try again."
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes current and archived quota chart readings.")
            }
        }
    }

    private var accountTab: some View {
        settingsForm {
            quotaHistorySettings
            CodexAccountSettings(
                store: store.codex,
                recordQuotaHistory: store.recordQuotaHistory,
                canTrimHistory: store.codexCurrentWeek != nil,
                trimHistory: store.trimCodexHistory
            )
            Section {
                if let authError = store.authError {
                    Text(authError)
                        .foregroundStyle(.red)
                }
                settingsRow(help: "Reads the signed-in Cursor app session when possible.") {
                    Button("Re-auth from Cursor") {
                        Task { await store.reauthFromCursor() }
                    }
                }
                Button("Paste token…") {
                    CursorAuthActions.promptPasteToken(into: store)
                }
                Button("Open Cursor Spending") {
                    NSWorkspace.shared.open(MenuPresenter.spendingURL)
                }
            } header: {
                Text("Cursor & Grok Bot")
            } footer: {
                settingsInfo("Tokens stay in Keychain.")
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    settingsRow(help: "Compare local Cursor Agent Host activity with the Models and Other Models quotas. QuotAI keeps deduplicated activity from the current billing period.") {
                        Toggle("Detect Cursor usage discrepancies", isOn: $store.discrepancyDetectionEnabled)
                            .disabled(!store.recordQuotaHistory)
                    }
                    if store.discrepancyDetectionEnabled {
                        Toggle(
                            "Notify about discrepancies",
                            isOn: $store.discrepancyNotificationsEnabled
                        )
                        .disabled(!store.recordQuotaHistory)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    settingsRow(help: "Check the Cursor model picker about once an hour for new models and temporary free offers. QuotAI only reads picker metadata; it never runs a model.") {
                        Toggle("Detect Cursor model deals", isOn: $store.cursorModelDealsEnabled)
                    }
                    if store.cursorModelDealsEnabled {
                        Toggle(
                            "Notify about model deals",
                            isOn: $store.cursorModelDealNotificationsEnabled
                        )
                    }
                }
            } header: {
                Text("Cursor activity")
            }

        }
    }

    private var refreshTab: some View {
        settingsForm {
            Section {
                settingsInfo(store.lastRefreshStatusLine)
                if let authError = store.authError {
                    Text(authError)
                        .foregroundStyle(.red)
                } else if let refreshError = store.refreshError {
                    Text(refreshError)
                        .foregroundStyle(.red)
                }
                VStack(alignment: .leading, spacing: 8) {
                    menuPicker("Refresh rate", selection: store.refreshEveryBinding()) {
                        ForEach(QuotaStore.pollIntervalChoices, id: \.self) { minutes in
                            Text(RefreshChoiceTitle.title(minutes: minutes)).tag(minutes)
                        }
                        Text("Dynamic").tag(QuotaStore.dynamicRefreshTag)
                    }
                    if store.codex.enabled {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) {
                                refreshAllButton
                                refreshCursorButton
                                refreshGrokButton
                                refreshCodexButton
                            }.fixedSize(horizontal: true, vertical: false)
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) { refreshAllButton; refreshCursorButton }
                                HStack(spacing: 8) { refreshGrokButton; refreshCodexButton }
                            }
                        }
                        HStack {
                            if store.codex.isRefreshing { ProgressView().controlSize(.small) }
                            if let refreshed = store.codex.lastRefreshed {
                                settingsInfo("Codex updated \(LastRefreshStatus.format24Hour(refreshed))")
                            }
                        }
                        if let error = store.codex.error { Text(error).foregroundStyle(.orange) }
                    } else {
                        HStack(spacing: 8) { refreshAllButton; refreshCursorButton; refreshGrokButton }
                    }
                }
            }

            if store.dynamicRefresh {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(store.refreshSchedule.steps.indices, id: \.self) { index in
                            ScheduleRuleRow {
                                scheduleHoursChip(
                                    title: "time to reset under",
                                    minutes: scheduleUnderBinding(index)
                                )
                                Text("→")
                                    .foregroundStyle(.secondary)
                                scheduleMinutesChip(
                                    title: "refresh every",
                                    minutes: scheduleEveryBinding(index)
                                )
                            }
                            .frame(maxWidth: .infinity)
                        }
                        scheduleMinutesChip(
                            title: "otherwise refresh every",
                            minutes: scheduleOtherwiseBinding
                        )
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Dynamic refresh")
                        Spacer(minLength: 8)
                        Button("Reset to default") {
                            store.refreshSchedule = .default
                        }
                        .font(.body.weight(.regular))
                        .disabled(store.refreshSchedule == .default)
                    }
                    .textCase(nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } footer: {
                    SettingsNotes(lines: [
                        "Cursor, Grok Bot and enabled Codex use this schedule, counted from their reported reset times.",
                        "QuotAI checks rows from the top. The time to reset must be below a row’s threshold.",
                        "The minimum interval is one minute. Duplicate thresholds restore the default schedule."
                    ])
                }
            }

            Section("Automatic refresh") {
                settingsRow(help: "Refresh Cursor, Grok Bot and enabled Codex when your Mac wakes, even during quiet hours.") {
                    Toggle("Refresh on wake", isOn: $store.refreshOnWake)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    settingsRow(help: "Pause scheduled refreshes during these hours. Manual refresh, opening a stale panel, app launch and Refresh on wake can still refresh.") {
                        Toggle("Quiet hours", isOn: $store.quietHoursEnabled)
                    }
                    if store.quietHoursEnabled {
                        settingsRow(help: "Uses your Mac’s local time and can cross midnight. Equal start and end times disable the quiet window.") {
                            ScheduleRuleRow {
                                clockChip(title: "from", time: $store.quietStartMinute)
                                clockChip(title: "until", time: $store.quietEndMinute)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            Section {
                ForEach(0..<2, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(["Cursor Models + Other Models", "Grok Bot"][index], isOn: $store.thresholdRules[index].enabled)
                        if index == 0 {
                            settingsInfo("Either Cursor meter can trigger the shared threshold.")
                        }
                        if store.thresholdRules[index].enabled {
                            ScheduleRuleRow {
                                numberChip(title: "usage at or above", value: $store.thresholdRules[index].percent, range: 0...99, unit: "%")
                                Text("→").foregroundStyle(.secondary)
                                numberChip(title: "refresh every", value: $store.thresholdRules[index].minutes, range: 1...60, unit: "min")
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                if store.codex.enabled {
                    if store.codex.windows.isEmpty {
                        settingsInfo("Sign in under Account to configure rules for the available Codex windows.")
                    }
                    ForEach(store.codex.windows) { window in
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle(window.title, isOn: codexRuleField(window.id, \.enabled, fallback: false))
                            if store.codex.rules[window.id]?.enabled == true {
                                ScheduleRuleRow {
                                    numberChip(title: "usage at or above", value: codexRuleField(window.id, \.percent, fallback: 90), range: 0...99, unit: "%")
                                    Text("→").foregroundStyle(.secondary)
                                    numberChip(title: "refresh every", value: codexRuleField(window.id, \.minutes, fallback: 1), range: 1...60, unit: "min")
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            } header: {
                Text("Refresh faster at high usage")
            } footer: {
                SettingsNotes(lines: [
                    "A rule needs a current reading and reset time. It stays active until its quota resets.",
                    "The fastest active rule or normal schedule wins. One request refreshes all Codex windows.",
                    "Quiet hours pause automatic polling. Failed automatic requests wait at least five minutes before retrying."
                ])
            }

        }
    }

    private var refreshAllButton: some View {
        Button("Refresh all") { Task { await store.refresh(.all) } }
            .disabled(store.isRefreshing || store.codex.isRefreshing)
    }

    private var refreshCursorButton: some View {
        Button("Refresh Cursor") { Task { await store.refresh(.cursor) } }
            .disabled(store.isRefreshing)
    }

    private var refreshGrokButton: some View {
        Button("Refresh Grok Bot") { Task { await store.refresh(.grok) } }
            .disabled(store.isRefreshing)
    }

    private var refreshCodexButton: some View {
        Button("Refresh Codex") { Task { await store.codex.refresh() } }
            .disabled(store.codex.isRefreshing || store.codex.requiresSignIn || store.codex.isSigningIn)
    }

    private var alertsTab: some View {
        settingsForm {
            Section {
                settingsRow(help: "Pulse the quota fill for under pace, over pace or exhausted usage in either color mode.") {
                    Toggle("Blink on significant pace", isOn: $blinkSignificantPace)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("macOS notifications", isOn: $notifySignificantPace)
                        .onChange(of: notifySignificantPace) { _, enabled in
                            if enabled {
                                Task { await enableNotificationsAndDeliverIfNeeded() }
                            }
                        }
                    Button("Send test notification") {
                        Task {
                            let ok = await NotificationAlertService.deliver(
                                subject: "QuotAI: test alert",
                                body: "Notifications are working."
                            )
                            notifyStatus = ok
                                ? "Test notification sent."
                                : "Notification blocked — allow QuotAI in System Settings → Notifications."
                        }
                    }
                    if !notifyStatus.isEmpty {
                        settingsInfo(notifyStatus)
                    }
                }
                Toggle("Email alerts", isOn: $emailSignificantPace)
                    .onChange(of: emailSignificantPace) { _, enabled in
                        if enabled {
                            Task { await deliverAlertsNow(resetCooldown: true) }
                        }
                    }
            }

            Section {
                settingsRow(help: "In Color mode, on-pace quotas are green, under pace is blue, over pace is orange, and exhausted is red. Failed or unavailable readings are grey.") {
                    Toggle("Use corridor alerts", isOn: $useSmartPaceAlerts)
                }

                if useSmartPaceAlerts {
                    corridorFamilyChrome

                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Over-pace")
                                .font(.caption.weight(.semibold))
                                .padding(.bottom, 4)
                            HStack(alignment: .top, spacing: 2) {
                                PercentDial(
                                    title: "Max usage at period start",
                                    value: focusedOverMaxStartPct,
                                    range: 0...50,
                                    tint: .orange,
                                    size: 32,
                                    periodLength: focusedPeriodLength
                                )
                                PercentDial(
                                    title: "Full quota before",
                                    value: focusedOverEmptyBeforePct,
                                    range: 50...100,
                                    tint: .orange,
                                    size: 32,
                                    periodLength: focusedPeriodLength,
                                    showsTimelineTip: true
                                )
                                PercentDial(
                                    title: "Curve (linear→parabolic)",
                                    value: focusedOverCurvePct,
                                    range: 0...100,
                                    tint: .orange,
                                    size: 32,
                                    periodLength: focusedPeriodLength
                                )
                            }

                            Text("Under-pace")
                                .font(.caption.weight(.semibold))
                                .padding(.top, 6)
                                .padding(.bottom, 4)
                            HStack(alignment: .top, spacing: 2) {
                                PercentDial(
                                    title: "Under alerts after",
                                    value: focusedUnderAfterPct,
                                    range: 0...50,
                                    tint: .blue,
                                    size: 32,
                                    periodLength: focusedPeriodLength,
                                    showsTimelineTip: true
                                )
                                PercentDial(
                                    title: "Min usage by period end",
                                    value: focusedUnderMinEndPct,
                                    range: 50...100,
                                    tint: .blue,
                                    size: 32,
                                    periodLength: focusedPeriodLength
                                )
                                PercentDial(
                                    title: "Curve (linear→parabolic)",
                                    value: focusedUnderCurvePct,
                                    range: 0...100,
                                    tint: .blue,
                                    size: 32,
                                    periodLength: focusedPeriodLength
                                )
                            }
                        }
                        .fixedSize(horizontal: true, vertical: true)

                        Spacer(minLength: 0)

                        PaceAlertBandChart(
                            thresholds: focusedThresholds,
                            meters: chartMeters,
                            focusPeriodLength: focusedPeriodLength,
                            focusFamily: alertFamilyFocus
                        )
                        .padding(.top, 7)
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                    .onChange(of: overMaxStartPct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: overEmptyBeforePct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: overCurvePct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: underAfterPct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: underMinEndPct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: underCurvePct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: grokOverMaxStartPct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: grokOverEmptyBeforePct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: grokOverCurvePct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: grokUnderAfterPct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: grokUnderMinEndPct) { _, _ in scheduleCorridorAlertRecheck() }
                    .onChange(of: grokUnderCurvePct) { _, _ in scheduleCorridorAlertRecheck() }
                }
            } footer: {
                if useSmartPaceAlerts {
                    SettingsNotes(lines: [
                        "Over alert when usage is above the over line. The line starts at “Max usage at period start” and reaches 100% at “Full quota before”.",
                        "Exhausted when usage reaches 100%, at any point in the period.",
                        "Wait until “Under alerts after” share of the period has elapsed before considering an under alert.",
                        "Under alert if usage would finish the period below “Min usage by period end”.",
                        "Curve dials bend each corridor (0% linear → 100% parabolic). Under mirrors over across even pace; curves stay on the near side of parallels through Full quota before / Min usage by period end.",
                        alertFamilyFocus == .cursor
                            ? "Editing Cursor profile (Models + Other). Switch to Grok Bot for the short window."
                            : "Editing Grok Bot profile. Cursor dials are unchanged.",
                        "Period length (the days badge) comes from each family’s live usage API window — Cursor billing cycle start→end, Grok Bot period start→reset. Cursor months can be 28–31 days; do not assume a fixed 31. Dial and chart day/hour tips use that same duration.",
                        "Drag any dial: tooltip shows the %. “Full quota before” / “Under alerts after” also show elapsed + time left to reset (days, or hours on short periods).",
                        "Hover the preview chart: Used % stays; elapsed becomes time left to reset (days, or hours when under a day) for the focused family."
                    ])
                }
            }
        }
        .onAppear {
            guard notifySignificantPace || emailSignificantPace else { return }
            Task { await deliverAlertsNow(resetCooldown: false) }
        }
    }

    private var emailTab: some View {
        settingsForm {
            Section {
                TextField("SMTP host", text: $smtpHost)
                TextField("Port", value: $smtpPort, format: .number)
                settingsRow(help: "Use implicit TLS on port 465. STARTTLS on 587 is unavailable.") {
                    Toggle("TLS (port 465)", isOn: $smtpUseTLS)
                }
                TextField("Username", text: $smtpUsername)
                SecureField("Password", text: $smtpPassword)
                TextField("From", text: $smtpFrom)
                TextField("To", text: $smtpTo)
            }
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Button("Save password & send test") {
                        Task { await sendTestEmail() }
                    }
                    if let emailStatus {
                        settingsInfo(emailStatus)
                    }
                }
            }
        }
    }

    private var pinsTab: some View {
        settingsForm {
            Section {
                settingsRow(help: "Compact uses smaller text and two columns. Normal uses regular text and one column.") {
                    menuPicker("Dropdown layout", selection: $menuPinDensity) {
                        ForEach(MenuPinDensity.allCases, id: \.self) { density in
                            Text(density.pickerTitle).tag(density)
                        }
                    }
                }
            }
            Section {
                Toggle("Refresh all", isOn: $pinRefreshAll)
                Toggle("Refresh Cursor", isOn: $pinRefreshCursor)
                Toggle("Refresh Grok Bot", isOn: $pinRefreshGrok)
                Toggle("Refresh interval", isOn: $pinRefreshInterval)
                Toggle("Open Cursor Spending", isOn: $pinOpenCursorSpending)
                settingsRow(help: "Add Show List View or Show Card View under Actions. The panel header also switches views.") {
                    Toggle("Show quota view switch", isOn: $pinShowQuotaViewSwitch)
                }
            } header: {
                Text("Actions")
            }
            Section {
                Toggle("Style", isOn: $pinIconLook)
                Toggle("Color mode", isOn: $pinColorMode)
                Toggle("Show Other Models", isOn: $pinShowOtherModels)
                settingsRow(help: "Available when Menu bar style is set to Rings.") {
                    Toggle("Ring center", isOn: $pinRingCenterContent)
                }
            } header: {
                Text("Menu bar · Display")
            }
            Section {
                Toggle("Show icons", isOn: $pinShowAvatars)
                Toggle("Show used %", isOn: $pinShowUsedPercent)
                settingsRow(help: "Available when Menu bar style is set to Rings.") {
                    Toggle("Show elapsed %", isOn: $pinShowElapsedPercent)
                }
                Toggle("Show time to reset", isOn: $pinShowRemaining)
                settingsRow(help: "In Rings, the time percentage and time to reset share one spot.") {
                    Toggle("Alternate elapsed % / time to reset", isOn: $pinAlternateElapsedRemaining)
                }
            } header: {
                Text("Menu bar · Beside meter")
            }
            Section {
                Toggle("Blink on significant pace", isOn: $pinBlink)
            } header: {
                Text("Alerts")
            } footer: {
                settingsInfo("Pinned controls appear in the menu bar dropdown.")
            }
        }
    }

    /// Grouped form, switch toggles, content pinned to the top of the tab.
    private func settingsForm<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        Form {
            content()
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Label on the left; fixed-width menu control on the right.
    private func menuPicker<Selection: Hashable, Options: View>(
        _ title: String,
        selection: Binding<Selection>,
        @ViewBuilder options: () -> Options
    ) -> some View {
        LabeledContent(title) {
            Picker(title, selection: selection) {
                options()
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: Self.menuControlWidth, alignment: .trailing)
        }
    }


    private func clockChip(title: String, time: Binding<Int>) -> some View {
        HStack(spacing: 8) {
            Text(title).settingsChipLabel()
            HStack(spacing: 3) {
                DragNumberField(value: clockComponent(time, hours: true), range: 0...23, label: "Quiet hours \(title) hour", padded: true)
                Text(":").foregroundStyle(.secondary)
                DragNumberField(value: clockComponent(time, hours: false), range: 0...59, label: "Quiet hours \(title) minute", padded: true)
            }
        }
        .padding(.horizontal, 4)
        .scheduleChipStyle()
    }

    private func codexRuleField<T>(_ id: String, _ key: WritableKeyPath<CodexRefreshRule, T>, fallback: T) -> Binding<T> {
        Binding(get: { store.codex.rules[id]?[keyPath: key] ?? fallback }, set: { value in
            var rule = store.codex.rules[id] ?? CodexRefreshRule()
            rule[keyPath: key] = value
            store.codex.setRule(rule, for: id)
        })
    }

    private func numberChip(title: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String) -> some View {
        HStack(spacing: 4) {
            Text(title).settingsChipLabel().lineLimit(1)
            DragNumberField(value: value, range: range, label: title)
            Text(unit).settingsChipLabel()
        }
        .scheduleChipStyle()
    }

    private func scheduleHoursChip(title: String, minutes: Binding<Int>) -> some View {
        let hours = Binding(
            get: { max(1, (minutes.wrappedValue + 59) / 60) },
            set: { minutes.wrappedValue = max(1, $0) * 60 }
        )
        return HStack(spacing: 4) {
            Text(title)
                .settingsChipLabel()
                .lineLimit(1)
            compactNumberField(value: hours, range: 1...100_000, label: "\(title) amount")
            Text(hours.wrappedValue == 1 ? "hr" : "hrs")
                .settingsChipLabel()
        }
        .scheduleChipStyle()
    }

    private func scheduleMinutesChip(title: String, minutes: Binding<Int>) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .settingsChipLabel()
                .lineLimit(1)
            compactNumberField(value: minutes, range: 1...100_000, label: "\(title) amount")
            Text("min")
                .settingsChipLabel()
        }
        .scheduleChipStyle()
    }

    private func compactNumberField(value: Binding<Int>, range: ClosedRange<Int>, label: String) -> some View {
        NativeDragNumberField(value: value, range: range, label: label)
            .frame(width: max(42, CGFloat(String(max(1, value.wrappedValue)).count) * 9 + 18), height: 22)
    }

    private func scheduleUnderBinding(_ index: Int) -> Binding<Int> {
        scheduleStepBinding(index, keyPath: \.underMinutes)
    }

    private func scheduleEveryBinding(_ index: Int) -> Binding<Int> {
        scheduleStepBinding(index, keyPath: \.everyMinutes)
    }

    private func scheduleStepBinding(
        _ index: Int,
        keyPath: WritableKeyPath<RefreshSchedule.Step, Int>
    ) -> Binding<Int> {
        Binding(
            get: {
                guard store.refreshSchedule.steps.indices.contains(index) else { return 1 }
                return store.refreshSchedule.steps[index][keyPath: keyPath]
            },
            set: { newValue in
                var schedule = store.refreshSchedule
                guard schedule.steps.indices.contains(index) else { return }
                let clamped = max(1, newValue)
                guard schedule.steps[index][keyPath: keyPath] != clamped else { return }
                schedule.steps[index][keyPath: keyPath] = clamped
                store.refreshSchedule = schedule
            }
        )
    }

    private var scheduleOtherwiseBinding: Binding<Int> {
        Binding(
            get: { store.refreshSchedule.otherwiseMinutes },
            set: { newValue in
                var schedule = store.refreshSchedule
                let clamped = max(1, newValue)
                guard schedule.otherwiseMinutes != clamped else { return }
                schedule.otherwiseMinutes = clamped
                store.refreshSchedule = schedule
            }
        )
    }

    private var corridorFamilyChrome: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Corridor family", selection: $alertFamilyFocus) {
                Label {
                    Text("Cursor")
                } icon: {
                    Image(nsImage: BarIcon.tintedAvatar(
                        .cursor,
                        ink: NSColor.labelColor,
                        pointSize: 12
                    ))
                }
                .tag(PaceAlertFamily.cursor)

                Label {
                    Text("Grok Bot")
                } icon: {
                    Image(nsImage: BarIcon.tintedAvatar(
                        .grok,
                        ink: NSColor.labelColor,
                        pointSize: 12
                    ))
                }
                .tag(PaceAlertFamily.grok)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Corridor family")

            HStack(spacing: 6) {
                Text("Period")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let focusedPeriodBadge {
                    Text(focusedPeriodBadge)
                        .font(.caption2.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 1)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.secondary.opacity(0.12))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.18), lineWidth: 0.5)
                        )
                } else {
                    Text("—")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                if alertFamilyFocus == .cursor {
                    Text("· Models + Other share this profile")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.top, 2)
    }

    private func appendChartMeter(
        name: String,
        meter: QuotaMeter,
        family: PaceAlertFamily,
        into rows: inout [PaceAlertBandChartMeter]
    ) {
        guard !meter.isUnavailable,
              let used = meter.percentUsed,
              let start = meter.periodStart,
              let end = meter.periodEnd,
              let t = PaceCalculator.elapsedFraction(periodStart: start, periodEnd: end)
        else { return }
        rows.append(PaceAlertBandChartMeter(
            name: name,
            usedPct: used,
            elapsedPct: t * 100,
            family: family
        ))
    }

    private func enableNotificationsAndDeliverIfNeeded() async {
        let granted = await NotificationAlertService.requestAuthorizationIfNeeded()
        if !granted {
            notifyStatus = "Notification blocked — allow QuotAI in System Settings → Notifications."
            return
        }
        await deliverAlertsNow(resetCooldown: true)
        if notifyStatus.isEmpty {
            notifyStatus = "Notifications enabled. Alerts fire on refresh when pace is significant."
        }
    }

    /// Dial drags update blink live; notify/email only run through the orchestrator.
    /// Debounce + clear cooldown so corridor simulation can fire a real alert.
    private func scheduleCorridorAlertRecheck() {
        guard notifySignificantPace || emailSignificantPace else { return }
        dialAlertTask?.cancel()
        dialAlertTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            await deliverAlertsNow(resetCooldown: true)
        }
    }

    private func deliverAlertsNow(resetCooldown: Bool) async {
        if resetCooldown {
            UserDefaults.standard.removeObject(forKey: "paceAlertLastSignature")
            UserDefaults.standard.removeObject(forKey: "paceAlertLastDeliveredAt")
        }
        let result = await PaceAlertOrchestrator.handleSuccessfulRefresh(
            cursor: store.cursorModels,
            other: showOtherModels ? store.otherModels : nil,
            grok: store.grokBot
        )
        guard notifySignificantPace else { return }
        switch result {
        case .delivered:
            notifyStatus = "Pace alert notification sent."
        case .suppressedByCooldown:
            notifyStatus = "Pace alert on hold (same alert within the last hour)."
        case .quiet:
            break
        case .channelsOff:
            break
        case .failed:
            notifyStatus = "Pace alert notify failed — check System Settings → Notifications."
        }
    }

    private func sendTestEmail() async {
        do {
            try EmailAlertService.savePassword(smtpPassword)
            try await EmailAlertService.send(
                config: EmailAlertService.Config(
                    host: smtpHost,
                    port: smtpPort,
                    username: smtpUsername,
                    fromAddress: smtpFrom,
                    toAddress: smtpTo,
                    useTLS: smtpUseTLS
                ),
                subject: "QuotAI: test alert",
                body: "This is a QuotAI SMTP test message."
            )
            emailStatus = "Test email sent."
        } catch {
            emailStatus = error.localizedDescription
        }
    }
}

/// Left chip at the leading edge, right chip at the trailing edge, arrow in the middle of the gap.
private struct ScheduleRuleRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let height = sizes.map(\.height).max() ?? 0
        let minWidth = sizes.map(\.width).reduce(0, +)
        return CGSize(width: max(proposal.width ?? minWidth, minWidth), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        let left = subviews[0].sizeThatFits(.unspecified)
        let arrow = subviews[1].sizeThatFits(.unspecified)
        let right = subviews[2].sizeThatFits(.unspecified)

        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(left)
        )
        subviews[2].place(
            at: CGPoint(x: bounds.maxX, y: bounds.midY),
            anchor: .trailing,
            proposal: ProposedViewSize(right)
        )
        let gapMidX = bounds.minX + left.width + (bounds.width - left.width - right.width) / 2
        subviews[1].place(
            at: CGPoint(x: gapMidX, y: bounds.midY),
            anchor: .center,
            proposal: ProposedViewSize(arrow)
        )
    }
}

/// Keep help belonging to one control within that control's grouped form row.
func settingsRow<Control: View>(
    help: String,
    @ViewBuilder control: () -> Control
) -> some View {
    VStack(alignment: .leading, spacing: 4) {
        control()
        settingsInfo(help)
    }
}

func settingsInfo(_ text: String) -> some View {
    Text(text)
        .font(.system(size: NSFont.smallSystemFontSize))
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
}

/// Bulleted help shared by multiple controls in a grouped form section.
private struct SettingsNotes: View {
    var lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(lines, id: \.self) { line in
                settingsInfo("• \(line)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Minute span edited as a number plus min / hr / day. Writes through on commit, not each keystroke.
private struct ScheduleDurationField: View {
    @Binding var minutes: Int
    var label: String

    @State private var unit: RefreshUnit
    @State private var draft: String
    @State private var focused = false
    @State private var dragging = false

    init(minutes: Binding<Int>, label: String) {
        _minutes = minutes
        self.label = label
        let fitted = RefreshDuration.fitting(minutes.wrappedValue)
        _unit = State(initialValue: fitted.unit)
        _draft = State(initialValue: String(fitted.count))
    }

    var body: some View {
        HStack(spacing: 2) {
            NativeDragNumberField(
                value: Binding(
                    get: { Self.parse(draft) ?? 1 },
                    set: { count in draft = String(count); commitDraft() }
                ),
                range: 1...100_000, label: "\(label) amount",
                onFocus: { focused = $0 }, onDrag: { dragging = $0 }
            )
            .frame(width: max(42, CGFloat(String(Self.parse(draft) ?? 1).count) * 9 + 18), height: 22)
            Picker("\(label) unit", selection: unitSelection) {
                ForEach(RefreshUnit.allCases, id: \.self) { choice in
                    Text(choice.title(count: Self.parse(draft) ?? 1)).tag(choice)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        }
        .fixedSize(horizontal: true, vertical: false)
        .onChange(of: minutes) { _, newValue in
            guard !focused, !dragging else { return }
            let shown = RefreshDuration(count: Self.parse(draft) ?? 1, unit: unit).minutes
            guard shown != newValue else { return }
            apply(RefreshDuration.fitting(newValue))
        }
    }

    private var unitSelection: Binding<RefreshUnit> {
        Binding(
            get: { unit },
            set: { newUnit in
                guard newUnit != unit else { return }
                let base = Self.parse(draft).map { RefreshDuration(count: $0, unit: unit) }
                    ?? RefreshDuration.fitting(minutes)
                let converted = base.converted(to: newUnit)
                apply(converted)
                if minutes != converted.minutes { minutes = converted.minutes }
            }
        )
    }

    private func apply(_ duration: RefreshDuration) {
        unit = duration.unit
        draft = String(duration.count)
    }

    private func commitDraft() {
        guard let count = Self.parse(draft) else {
            apply(RefreshDuration.fitting(minutes))
            return
        }
        draft = String(count)
        let next = RefreshDuration(count: count, unit: unit).minutes
        if minutes != next { minutes = next }
    }

    private static func parse(_ draft: String) -> Int? {
        guard let value = Int(draft.trimmingCharacters(in: .whitespaces)), value >= 1 else {
            return nil
        }
        return min(value, 100_000)
    }
}

private extension View {
    /// Match Settings help / footer notes (11 pt secondary).
    func settingsChipLabel() -> some View {
        self
            .font(.system(size: NSFont.smallSystemFontSize))
            .foregroundStyle(.secondary)
    }

    func scheduleChipStyle() -> some View {
        self.padding(.leading, 8)
            .padding(.trailing, 6)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            }
            .fixedSize()
    }
}

private struct DragNumberField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let label: String
    var padded = false

    var body: some View {
        NativeDragNumberField(value: $value, range: range, label: label, padded: padded)
            .frame(width: max(42, CGFloat(String(range.upperBound).count) * 9 + 18), height: 22)
    }
}

/// Menu-bar agent apps (LSUIElement) often create Settings behind other apps.
enum SettingsWindowElevator {
    static func show(_ open: () -> Void) {
        MenuBarActivationPolicy.preferRegular()
        open()
        raise()
        DispatchQueue.main.async(execute: raise)
        // Menu dismissal can steal focus after the first raise.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: raise)
    }

    /// Snap an already-saved oversized Settings frame back to the fixed
    /// 460×620 content size, preserving the window center. Idempotent once
    /// fitted; the corrected frame is what SwiftUI saves next.
    static func fitSettingsWindowToContent() {
        guard let window = settingsWindow() else { return }
        let target = NSSize(width: 460, height: 620)
        let current = window.contentRect(forFrameRect: window.frame).size
        guard abs(current.width - target.width) > 1 || abs(current.height - target.height) > 1 else { return }
        let center = NSPoint(x: window.frame.midX, y: window.frame.midY)
        window.setContentSize(target)
        let fitted = window.frame.size
        window.setFrameOrigin(NSPoint(x: center.x - fitted.width / 2, y: center.y - fitted.height / 2))
    }

    private static func settingsWindow() -> NSWindow? {
        NSApp.windows.first { window in
            guard window.isVisible, window.styleMask.contains(.titled) else { return false }
            return containsSettingsHosting(window.contentView)
        }
    }

    private static func containsSettingsHosting(_ view: NSView?) -> Bool {
        guard let view else { return false }
        if view is NSHostingView<SettingsView> { return true }
        return view.subviews.contains { containsSettingsHosting($0) }
    }

    static func raise() {
        MenuBarActivationPolicy.preferRegular()
        NSApp.activate(ignoringOtherApps: true)
        // Only already-visible titled windows — closed About/Changelog hosts stay
        // in NSApp.windows (`isReleasedWhenClosed = false`) and must not resurrect.
        for window in NSApp.windows where window.styleMask.contains(.titled) && window.isVisible {
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }
}
