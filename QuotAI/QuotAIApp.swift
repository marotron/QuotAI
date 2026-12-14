import AppKit
import Combine
import SwiftUI
import QuotAICore

@main
struct QuotAIApp: App {
    @NSApplicationDelegateAdaptor(OwnedMenuAppDelegate.self) private var appDelegate
    @StateObject private var menuHost = OwnedMenuController()
    @StateObject private var store = QuotaStore()
    @StateObject private var historyBrowser = QuotaHistoryModel()
    @AppStorage("iconColorMode") private var iconColorMode: IconColorMode = .byLevel
    @AppStorage(IconLook.storageKey) private var iconLook: IconLook = .rings
    @AppStorage("showRemaining") private var showRemaining = false
    /// Used / quota % beside the icon (bars + rings). Key kept for migration.
    @AppStorage("showPercent") private var showUsedPercent = false
    /// Elapsed % beside ring dials (ignored for bars).
    @AppStorage("showElapsedPercent") private var showElapsedPercent = false
    /// One beside slot blinks elapsed % ↔ time to reset when using rings.
    @AppStorage("alternateElapsedRemaining") private var alternateElapsedRemaining = false
    @AppStorage("showAvatars") private var showAvatars = false
    @AppStorage("segmentElapsedRing") private var segmentElapsedRing = true
    @AppStorage(RingIcon.Reading.codexSplitKey) private var codexSplitMenuBarRing = true
    @AppStorage(RingIcon.Reading.codexExpandIdleKey) private var codexExpandIdleWeeklyRing = true
    @AppStorage(RingIcon.Reading.quotaRemainingKey) private var ringQuotaShowsRemaining = true
    @AppStorage(RingIcon.Reading.timeRemainingKey) private var ringTimeShowsRemaining = false
    @AppStorage("ringCenterContent") private var ringCenterContent: RingCenterContent = .icon
    @AppStorage("showOtherModels") private var showOtherModels = true
    @AppStorage(IconLook.nestCursorRingsKey) private var nestCursorRings = true
    @AppStorage(RingIcon.DealBesideStyle.storageKey) private var dealBesideStyle: RingIcon.DealBesideStyle = .verticalTag
    @AppStorage(RingIcon.WaitMotifStyle.storageKey) private var waitMotifStyle: RingIcon.WaitMotifStyle = .mugCountdown
    @AppStorage(MenuBarTextSize.storageKey) private var menuBarTextSize: MenuBarTextSize = .small
    @AppStorage("blinkSignificantPace") private var blinkSignificantPace = false
    @AppStorage("blinkUnderPercent") private var blinkUnderPercent = 75
    @AppStorage("blinkOverPercent") private var blinkOverPercent = 130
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

    /// Fixed on-pace band for the quota presentation.
    private var onPaceLo: Double { PaceCalculator.greenLo }
    private var onPaceHi: Double { PaceCalculator.greenHi }

    /// Cursor Models + Other share this corridor (menu pace history paints Cursor only).
    private var cursorThresholds: PaceAlertThresholds {
        PaceAlertThresholds(
            overMaxStartPct: Double(overMaxStartPct),
            overEmptyBeforePct: Double(overEmptyBeforePct),
            underAfterPct: Double(underAfterPct),
            underMinEndPct: Double(underMinEndPct),
            overCurvePct: Double(overCurvePct),
            underCurvePct: Double(underCurvePct)
        )
    }

    private var grokThresholds: PaceAlertThresholds {
        PaceAlertThresholds(
            overMaxStartPct: Double(grokOverMaxStartPct),
            overEmptyBeforePct: Double(grokOverEmptyBeforePct),
            underAfterPct: Double(grokUnderAfterPct),
            underMinEndPct: Double(grokUnderMinEndPct),
            overCurvePct: Double(grokOverCurvePct),
            underCurvePct: Double(grokUnderCurvePct)
        )
    }

    init() {
        IconLook.migrateStoredPreference(in: .standard)
        // MeterMenuBadges remains for NSMenu painting; panel uses SwiftUI chrome instead.
        NotificationAlertService.install()
    }

    var body: some Scene {
        Window("QuotAI Menu Host", id: "owned-menu-host") {
            OwnedMenuBootstrap(host: menuHost) {
                MenuBarWindowPanel(
                store: store,
                historyBrowser: historyBrowser,
                showOtherModels: showOtherModels,
                corridorAlertsEnabled: useSmartPaceAlerts,
                cursorThresholds: cursorThresholds,
                grokThresholds: grokThresholds
            )
            } label: {
                MenuBarIconLabel(
                store: store,
                iconLook: iconLook,
                iconColorMode: iconColorMode,
                showRemaining: showRemaining,
                showUsedPercent: showUsedPercent,
                showElapsedPercent: showElapsedPercent,
                alternateElapsedRemaining: alternateElapsedRemaining,
                showAvatars: showAvatars,
                segmentElapsedRing: segmentElapsedRing,
                codexSplitMenuBarRing: codexSplitMenuBarRing,
                codexExpandIdleWeeklyRing: codexExpandIdleWeeklyRing,
                ringReading: .init(quotaRemaining: ringQuotaShowsRemaining, timeRemaining: ringTimeShowsRemaining),
                ringCenterContent: ringCenterContent,
                showOtherModels: showOtherModels,
                nestCursorRings: nestCursorRings,
                dealBesideStyle: dealBesideStyle,
                waitMotifStyle: waitMotifStyle,
                menuBarTextSize: menuBarTextSize,
                blinkSignificantPace: blinkSignificantPace,
                blinkUnderPercent: blinkUnderPercent,
                blinkOverPercent: blinkOverPercent,
                useSmartPaceAlerts: useSmartPaceAlerts,
                cursorThresholds: cursorThresholds,
                grokThresholds: grokThresholds,
                onPaceLo: onPaceLo,
                onPaceHi: onPaceHi
            )
            } onShow: {
                store.snapDisplayClock()
                Task { await store.refreshIfStale() }
            }
            .frame(width: 1, height: 1)
        }
        .defaultSize(width: 1, height: 1)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Quota Chart", id: QuotaHistoryModel.detachedWindowID) {
            DetachedQuotaHistoryChart(store: store, history: historyBrowser)
                .environment(\.returnToOwnedMenu, { menuHost.show() })
        }
        .defaultSize(width: 650, height: 500)
        .windowResizability(.contentSize)
        .windowToolbarStyle(.unifiedCompact)

        Settings {
            SettingsView(store: store)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About QuotAI") { AboutWindowHost.shared.showAbout() }
            }
        }
    }
}

/// Pace marks live in the title as unicode (❄ ✓ ♨). Colors are applied through
/// `NSMenuItem.attributedTitle` on menu open — SwiftUI foreground styles are washed out by NSMenu.
///
/// SwiftUI paints plain titles first (visible marks on note rows). We rewrite as soon as the
/// menu begins tracking, again on the next run-loop turns / item inserts, and whenever `meters`
/// updates while open — otherwise the first open can stick on the unstyled fallback (img1).
private final class MeterMenuBadges: NSObject {
    static let shared = MeterMenuBadges()

    /// Text presentation (VS15) so `foregroundColor` can tint the glyph.
    private static let textStyle = "\u{FE0E}"

    var meters: [MenuMeterRow] = [] {
        didSet { reapplyTrackingMenu() }
    }

    private var installed = false
    private weak var trackingMenu: NSMenu?
    private var pendingApply: DispatchWorkItem?

    func install() {
        guard !installed else { return }
        installed = true
        let nc = NotificationCenter.default
        nc.addObserver(
            self,
            selector: #selector(menuDidBeginTracking(_:)),
            name: NSMenu.didBeginTrackingNotification,
            object: nil
        )
        nc.addObserver(
            self,
            selector: #selector(menuDidEndTracking(_:)),
            name: NSMenu.didEndTrackingNotification,
            object: nil
        )
        nc.addObserver(
            self,
            selector: #selector(menuDidAddItem(_:)),
            name: NSMenu.didAddItemNotification,
            object: nil
        )
    }

    private static func fallbackMark(for meter: MenuMeterRow) -> String {
        switch meter.band {
        case .under: return "❄\(textStyle)"
        case .on: return "✓\(textStyle)"
        case .over, .exhausted: return "♨\(textStyle)"
        case .unavailable, .neutral: return "○"
        }
    }

    @objc private func menuDidBeginTracking(_ note: Notification) {
        guard let menu = note.object as? NSMenu else { return }
        // Tentatively track the first open menu so meters didSet can re-apply before
        // SwiftUI has inserted recognizable meter rows.
        if trackingMenu == nil {
            trackingMenu = menu
        }
        adoptIfMeterMenu(menu)
        apply(to: menu)
        // Items / meters often arrive after tracking starts (SwiftUI build, refreshIfStale).
        scheduleApply(menu)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self else { return }
            self.adoptIfMeterMenu(menu)
            self.apply(to: self.trackingMenu ?? menu)
        }
    }

    @objc private func menuDidEndTracking(_ note: Notification) {
        guard let menu = note.object as? NSMenu, trackingMenu === menu else { return }
        pendingApply?.cancel()
        pendingApply = nil
        trackingMenu = nil
    }

    @objc private func menuDidAddItem(_ note: Notification) {
        guard let menu = note.object as? NSMenu else { return }
        // SwiftUI may insert meter rows after tracking begins (meters still empty on first open).
        guard trackingMenu === menu || containsMeterItems(menu) else { return }
        adoptIfMeterMenu(menu)
        scheduleApply(menu)
    }

    private func reapplyTrackingMenu() {
        guard let menu = trackingMenu else { return }
        scheduleApply(menu)
    }

    private func adoptIfMeterMenu(_ menu: NSMenu) {
        if containsMeterItems(menu) {
            trackingMenu = menu
        }
    }

    /// Coalesce rapid didAddItem / meters updates onto the next turn.
    private func scheduleApply(_ menu: NSMenu) {
        pendingApply?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let target = self.trackingMenu ?? menu
            self.adoptIfMeterMenu(target)
            self.apply(to: target)
        }
        pendingApply = work
        DispatchQueue.main.async(execute: work)
    }

    private func containsMeterItems(_ menu: NSMenu) -> Bool {
        let meters = meters
        guard !meters.isEmpty else { return false }
        return menu.items.contains {
            meter(forTitle: $0.title, meters: meters) != nil
                || meter(forNoteTitle: $0.title, meters: meters) != nil
        }
    }

    private func apply(to menu: NSMenu) {
        let meters = meters
        guard !meters.isEmpty else { return }
        guard containsMeterItems(menu) else { return }

        let menuFont = NSFont.menuFont(ofSize: 0)
        let noteFont = NSFont.menuFont(ofSize: NSFont.smallSystemFontSize)
        var index = 0
        while index < menu.items.count {
            let item = menu.items[index]
            if let meter = meter(forTitle: item.title, meters: meters) {
                item.isEnabled = true
                item.image = nil
                item.attributedTitle = Self.coloredTitle(for: meter, font: menuFont)
                if let note = meter.note,
                   index + 1 < menu.items.count,
                   looksLikePaceNote(menu.items[index + 1].title) {
                    let noteItem = menu.items[index + 1]
                    noteItem.isEnabled = true
                    noteItem.image = nil
                    noteItem.attributedTitle = Self.indentedNote(note, matching: meter, font: noteFont)
                    index += 1
                }
            } else if let meter = meter(forNoteTitle: item.title, meters: meters),
                      let note = meter.note {
                item.isEnabled = true
                item.image = nil
                item.attributedTitle = Self.indentedNote(note, matching: meter, font: noteFont)
            }
            index += 1
        }
    }

    private func meter(forTitle title: String, meters: [MenuMeterRow]) -> MenuMeterRow? {
        if let exact = meters.first(where: { $0.title == title }) { return exact }
        // "❄︎ <title>" from SwiftUI before attributedTitle rewrite.
        if let marked = meters.first(where: { meter in
            guard title.hasSuffix(meter.title), title != meter.title else { return false }
            // Note rows also end with text after a mark — exclude those.
            if let note = meter.note, title.hasSuffix(note) { return false }
            return true
        }) {
            return marked
        }
        // Minute tick rewrites the title while NSMenuItem.title is still the previous minute.
        return meters.first { title.contains("\($0.name):") }
    }

    private func looksLikePaceNote(_ title: String) -> Bool {
        title.contains("At this pace") || title.contains("Empties in") || title.contains("Quota exhausted")
    }

    private func meter(forNoteTitle title: String, meters: [MenuMeterRow]) -> MenuMeterRow? {
        meters.first { meter in
            guard let note = meter.note else { return false }
            return title == note || title.hasSuffix(note)
        }
    }

    private static func coloredTitle(for meter: MenuMeterRow, font: NSFont) -> NSAttributedString {
        let mark = fallbackMark(for: meter)
        let markFont = NSFont.menuFont(ofSize: font.pointSize + 1)
        let ns = NSMutableAttributedString(
            string: "\(mark) ",
            attributes: [
                .font: markFont,
                .foregroundColor: markColor(band: meter.band, shade: meter.shade),
            ]
        )
        ns.append(NSAttributedString(
            string: meter.title,
            attributes: [
                .font: font,
                .foregroundColor: NSColor.labelColor,
            ]
        ))
        return ns
    }

    /// Same mark column as the title row, drawn clear so note text lines up under the title.
    private static func indentedNote(_ note: String, matching meter: MenuMeterRow, font: NSFont) -> NSAttributedString {
        let mark = fallbackMark(for: meter)
        let markFont = NSFont.menuFont(ofSize: NSFont.menuFont(ofSize: 0).pointSize + 1)
        let ns = NSMutableAttributedString(
            string: "\(mark) ",
            attributes: [
                .font: markFont,
                .foregroundColor: NSColor.clear,
            ]
        )
        ns.append(NSAttributedString(
            string: note,
            attributes: [
                .font: font,
                .foregroundColor: NSColor.secondaryLabelColor,
            ]
        ))
        return ns
    }

    /// Saturated marks — must read clearly on light menu chrome.
    private static func markColor(band: PaceBand, shade: PaceShade) -> NSColor {
        switch band {
        case .under:
            return NSColor(calibratedRed: 0.00, green: 0.42, blue: 0.98, alpha: 1)
        case .on:
            return NSColor(calibratedRed: 0.00, green: 0.62, blue: 0.28, alpha: 1)
        case .over:
            return overColor(shade: shade)
        case .exhausted:
            return NSColor(calibratedRed: 0.92, green: 0.08, blue: 0.18, alpha: 1)
        case .unavailable, .neutral:
            return NSColor.secondaryLabelColor
        }
    }

    private static func overColor(shade: PaceShade) -> NSColor {
        switch shade {
        case .none, .mild:
            return NSColor(calibratedRed: 0.95, green: 0.48, blue: 0.00, alpha: 1)
        case .medium:
            return NSColor(calibratedRed: 0.95, green: 0.32, blue: 0.05, alpha: 1)
        case .strong:
            return NSColor(calibratedRed: 0.92, green: 0.08, blue: 0.18, alpha: 1)
        }
    }
}

/// Status-item label. Animation state lives here so timer ticks do not invalidate MenuBarExtra content.
private struct MenuBarIconLabel: View {
    @ObservedObject var store: QuotaStore
    let iconLook: IconLook
    let iconColorMode: IconColorMode
    let showRemaining: Bool
    let showUsedPercent: Bool
    let showElapsedPercent: Bool
    let alternateElapsedRemaining: Bool
    let showAvatars: Bool
    let segmentElapsedRing: Bool
    let codexSplitMenuBarRing: Bool
    let codexExpandIdleWeeklyRing: Bool
    let ringReading: RingIcon.Reading
    let ringCenterContent: RingCenterContent
    let showOtherModels: Bool
    let nestCursorRings: Bool
    let dealBesideStyle: RingIcon.DealBesideStyle
    let waitMotifStyle: RingIcon.WaitMotifStyle
    let menuBarTextSize: MenuBarTextSize
    let blinkSignificantPace: Bool
    let blinkUnderPercent: Int
    let blinkOverPercent: Int
    let useSmartPaceAlerts: Bool
    let cursorThresholds: PaceAlertThresholds
    let grokThresholds: PaceAlertThresholds
    let onPaceLo: Double
    let onPaceHi: Double

    /// Shared animation tick (0.5s). Significant = 2; paired = 5; elapsed↔remaining = 10.
    @State private var iconAnimTick = 0

    private var blinkUnderRatio: Double { Double(blinkUnderPercent) / 100 }
    private var blinkOverRatio: Double { Double(blinkOverPercent) / 100 }

    /// Menu-bar beside-text size (Settings → Display → Menu bar text size).
    private var besideTextSize: CGFloat { CGFloat(menuBarTextSize.pointSize) }

    /// Significant under/over fill pulse — 1.0s half-cycle (2 ticks).
    private var significantBlinkLit: Bool { (iconAnimTick / 2) % 2 == 0 }

    /// Nested used % + under↔over center icon — 2.5s half-cycle (5 ticks). One flag for both.
    private var pairedShowsOther: Bool { (iconAnimTick / 5) % 2 == 1 }

    /// Elapsed % ↔ time to reset — 5.0s half-cycle (10 ticks). Synced: flips every 2 paired cycles.
    private var alternateShowsRemainingPhase: Bool { (iconAnimTick / 10) % 2 == 1 }

    var body: some View {
        // Auth errors grey the Cursor/Grok dials in place (see ringIcon/barIcon);
        // the compact icon and its readings always stay — no label swap.
        Image(nsImage: compactIcon())
            // Wait-motif lockout bakes gray→clear / washed colors; keep original so punch-out survives.
            .renderingMode(
                iconColorMode == .monochrome && !needsCodexLockoutReveal ? .template : .original
            )
            .id(iconAnimTick)
            .task(id: needsAnimatedIcon) {
                guard needsAnimatedIcon else { return }
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(for: .milliseconds(500))
                    } catch {
                        return
                    }
                    guard !Task.isCancelled else { return }
                    iconAnimTick += 1
                }
            }
    }

    private var needsAnimatedIcon: Bool {
        needsCursorAvatarPulse || needsSignificantBlink || needsPairedUsedBlink
            || needsElapsedRemainingBlink || needsCodexLockoutReveal || needsAuthTravel
    }

    /// Auth-error travelling segment on the greyed time rings (0.5s steps).
    private var needsAuthTravel: Bool {
        iconLook == .rings && store.authError != nil
    }

    /// Local-clock 5h lockout pie needs frequent redraws while exhausted.
    private var needsCodexLockoutReveal: Bool {
        guard iconLook == .rings, store.codex.enabled, store.codex.showInMenuBar,
              waitMotifStyle.showsMotif else { return false }
        return store.codex.windows.contains { CodexFiveHourLockoutReveal.isActive($0, now: Date()) }
    }

    /// Nested Cursor dial: Models ↔ Other used % beside (~2.5s each).
    private var needsPairedUsedBlink: Bool {
        iconLook == .rings && nestCursorRings && showOtherModels && showUsedPercent
    }

    /// Stored alternate flag takes effect on every ring style.
    private var alternateElapsedActive: Bool {
        alternateElapsedRemaining && iconLook.alternatesElapsedAndRemaining
    }

    /// Every ring style: elapsed % ↔ time to reset in one beside slot (5s each).
    private var needsElapsedRemainingBlink: Bool {
        alternateElapsedActive
    }

    /// One shared Cursor mark (bars or nested rings) pulses when Models and Other
    /// disagree under vs over. One-per-meter dials each carry their own mark.
    private var needsCursorAvatarPulse: Bool {
        guard iconColorMode == .byLevel, showOtherModels else { return false }
        guard let a = paceTint(store.cursorModels), let b = paceTint(store.otherModels) else { return false }
        guard Self.isUnderOverPair(a, b) else { return false }
        switch iconLook {
        case .bars:
            return showAvatars
        case .rings:
            return nestCursorRings && ringCenterContent == .icon
        }
    }

    /// Under ↔ over (orange) conflict — not merely any tint disagreement.
    private static func isUnderOverPair(_ a: SymbolTint, _ b: SymbolTint) -> Bool {
        (a == .under && b == .warning) || (a == .warning && b == .under)
    }

    private var needsSignificantBlink: Bool {
        guard blinkSignificantPace else { return false }
        if store.codex.enabled && store.codex.showInMenuBar && store.codex.displayWindows.contains(where: { meterNeedsBlink(codexMeter($0)) }) { return true }
        if meterNeedsBlink(store.cursorModels) { return true }
        if showOtherModels, meterNeedsBlink(store.otherModels) { return true }
        return meterNeedsBlink(store.grokBot)
    }

    /// Minute clock shared with the dropdown. Reset labels do not follow the 0.5s blink.
    private var clock: Date { store.displayClock }

    /// Compact time-to-reset for the menu bar. Nil when that meter has nothing to show.
    private func liveRemaining(_ meter: QuotaMeter) -> String? {
        guard !meter.isUnavailable else { return nil }
        return meter.secondsRemaining(at: clock).map(RemainingTime.format(seconds:))
    }

    /// Cursor Models and Other Models share one billing window, so one reset label.
    private func sharedRemaining(_ cursor: QuotaMeter, _ other: QuotaMeter) -> String? {
        if cursor.isUnavailable, !showOtherModels || other.isUnavailable { return nil }
        let seconds = cursor.secondsRemaining(at: clock) ?? other.secondsRemaining(at: clock)
        return seconds.map(RemainingTime.format(seconds:))
    }

    /// Cursor (+ optional Other Models stacked) and Grok: avatar · bar(s)/rings · percent · time.
    private func compactIcon() -> NSImage {
        let base: NSImage
        switch iconLook {
        case .bars:
            base = barIcon()
        case .rings:
            base = ringIcon()
        }
        return codexIndicators(appendingTo: base)
    }

    private var codexReadingUnavailable: Bool {
        store.codex.error != nil || store.codex.requiresSignIn
    }

    private func codexIndicators(appendingTo base: NSImage) -> NSImage {
        guard store.codex.enabled, store.codex.showInMenuBar else { return base }
        let windows = store.codex.displayWindows
        guard !windows.isEmpty else { return base }
        // Drop a stale lockout seed when the short window is no longer exhausted.
        let shortForLockout = CodexFiveHourWeeklyRatioWindows.selectPair(from: store.codex.windows)?.short
            ?? store.codex.windows.first { CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow($0) }
        if let shortForLockout, CodexFiveHourLockoutReveal.isActive(shortForLockout, now: Date()) {
            // Seed sync happens inside `codexLockoutDial`.
        } else {
            _ = CodexFiveHourLockoutReveal.sync(window: nil)
        }
        let dim = codexReadingUnavailable && iconColorMode == .monochrome
        let pair = iconLook.usesCombinedCodexRing(whenEnabled: codexSplitMenuBarRing)
            ? CodexFiveHourWeeklyRatioWindows.menuBarSplitPair(from: store.codex.windows)
            : nil
        let firstPairedID = pair.flatMap { pair in
            windows.first { $0.id == pair.short.id || $0.id == pair.long.id }?.id
        }
        let images: [NSImage] = windows.compactMap { window in
            if let pair, window.id == pair.short.id || window.id == pair.long.id {
                guard window.id == firstPairedID else { return nil }
                return codexCombinedRing(short: pair.short, weekly: pair.long)
            }
            let meter = codexMeter(window)
            let elapsed = meter.periodElapsedPercent(now: clock)
            let remaining = codexRemaining(window)
            let color = paceBarColor(meter)
            if iconLook == .bars {
                return BarIcon.image(rows: [BarIcon.Row(avatar: .codex, fills: [window.usedPercent], remaining: remaining,
                    barColors: [blinkedBarColor(color, meter: meter)], avatarColor: lightAvatarColor(from: [color]), timeline: elapsed)],
                    showAvatars: showAvatars, showPercent: showUsedPercent, showRemaining: showRemaining, foreground: .white)
            }
            if let lockout = codexLockoutDial(short: window) {
                return lockout
            }
            let dial = RingIcon.Dial(avatar: .codex, showAvatar: true, usedPcts: [window.usedPercent],
                brandColors: [color], avatarColor: lightAvatarColor(from: [color]), elapsedPct: elapsed, segmentCount: segmentElapsedRing ? ElapsedRingSegmentation.count(duration: window.duration) : nil,
                remaining: remaining, displayedUsedIndex: 0,
                blinkOff: [quotaBlinkOff(meter)])
            return RingIcon.image(dials: [dial], showAvatarsBeside: showAvatars,
                showUsedPercent: showUsedPercent, showElapsedPercent: alternateElapsedActive ? false : showElapsedPercent,
                showRemainingBeside: alternateElapsedActive ? false : showRemaining,
                alternateShowsRemaining: alternateElapsedActive ? alternateShowsRemainingPhase : nil,
                ringCenter: ringCenterContent, colorMode: iconColorMode,
                reading: ringReading, foreground: .white, besideTextSize: besideTextSize)
        }
        // Ring images already carry padding on both sides. Overlap that transparent
        // padding so every pair of dial slots has the same spacing as RingIcon.
        let ringStyle = iconLook == .rings
        let betweenImages: CGFloat = ringStyle ? RingIcon.dialSpacing - 2 * RingIcon.imageEdgePadding : 3
        let firstGap: CGFloat = ringStyle ? betweenImages : 3
        let width = base.size.width + firstGap + images.reduce(CGFloat(0)) { $0 + $1.size.width }
            + CGFloat(images.count - 1) * betweenImages
        let image = NSImage(size: NSSize(width: width, height: 22), flipped: true) { _ in
            base.draw(in: NSRect(origin: .zero, size: base.size))
            var x = base.size.width
            for (index, icon) in images.enumerated() {
                x += index == 0 ? firstGap : betweenImages
                icon.draw(in: NSRect(x: x, y: 0, width: icon.size.width, height: icon.size.height),
                    from: .zero, operation: .sourceOver, fraction: dim ? 0.45 : 1,
                    respectFlipped: true, hints: nil)
                x += icon.size.width
            }
            return true
        }
        return image
    }

    private func codexCombinedRing(short: CodexQuotaWindow, weekly: CodexQuotaWindow) -> NSImage {
        if let lockout = codexLockoutDial(short: short) {
            return lockout
        }
        func period(_ window: CodexQuotaWindow) -> RingIcon.SplitPeriod {
            let meter = codexMeter(window)
            return RingIcon.SplitPeriod(
                usedPct: window.usedPercent,
                elapsedPct: meter.periodElapsedPercent(now: clock),
                remaining: codexRemaining(window),
                quotaColor: paceBarColor(meter),
                blinkOff: quotaBlinkOff(meter)
            )
        }
        let weeklyPeriod = period(weekly)
        let layout = CodexFiveHourWeeklyRatioWindows.menuBarSplitLayout(
            short: short,
            hideUnstartedShort: store.codex.hideUnstartedFiveHourWindow,
            expandIdle: codexExpandIdleWeeklyRing,
            at: store.codex.lastRefreshed ?? clock
        )
        let dial: RingIcon.Dial
        switch layout {
        case .split(let showShort):
            dial = RingIcon.Dial(avatar: .codex, showAvatar: true, usedPcts: [], brandColors: [],
                elapsedPct: nil, remaining: nil, displayedUsedIndex: 0,
                codexSplit: .init(short: showShort ? period(short) : nil, weekly: weeklyPeriod))
        case .fullWeekly:
            dial = RingIcon.Dial(avatar: .codex, showAvatar: true, usedPcts: [weeklyPeriod.usedPct],
                brandColors: [weeklyPeriod.quotaColor], avatarColor: .white,
                elapsedPct: weeklyPeriod.elapsedPct, segmentCount: 7, remaining: weeklyPeriod.remaining,
                displayedUsedIndex: 0, blinkOff: [weeklyPeriod.blinkOff])
        }
        return RingIcon.image(dials: [dial], showAvatarsBeside: showAvatars,
            showUsedPercent: showUsedPercent, showElapsedPercent: alternateElapsedActive ? false : showElapsedPercent,
            showRemainingBeside: alternateElapsedActive ? false : showRemaining,
            alternateShowsRemaining: alternateElapsedActive ? alternateShowsRemainingPhase : nil,
            ringCenter: ringCenterContent, colorMode: iconColorMode,
            reading: ringReading, foreground: .white, besideTextSize: besideTextSize)
    }

    /// Exhausted ≈5h lockout: wait-motif tall glass mug (coffee level full → empty, steam 5 → 0) + beside stacked countdown.
    /// `.ordinaryDial` (Settings → Display → Codex → 5-hour wait motif) skips the motif entirely.
    private func codexLockoutDial(short: CodexQuotaWindow) -> NSImage? {
        guard waitMotifStyle.showsMotif else { return nil }
        let now = Date()
        let hint = CodexFiveHourLockoutReveal.firstExhaustionTimestamp(
            in: store.paceHistoryStore.series(for: .codex(short.id)),
            window: short
        )
        guard let seed = CodexFiveHourLockoutReveal.sync(
            window: short, now: now, exhaustedAtHint: hint
        ) else { return nil }
        let reveal = CodexFiveHourLockoutReveal.revealFraction(seed: seed, now: now)
        let timeoutSeconds = max(0, seed.resetsAt.timeIntervalSince(now))
        let besideStack = waitMotifStyle == .mugCountdown
            ? RemainingTime.lockoutStack(seconds: timeoutSeconds) : nil

        let dial = RingIcon.Dial(
            avatar: .codex,
            showAvatar: true,
            usedPcts: [nil],
            brandColors: [nil],
            avatarColor: .white,
            elapsedPct: nil,
            remaining: nil,
            lockoutBesideStack: besideStack,
            displayedUsedIndex: 0,
            blinkOff: [false],
            lockoutRevealPct: reveal,
            lockoutRevealBright: .waitMotif,
            paleReading: false
        )
        return RingIcon.image(
            dials: [dial],
            showAvatarsBeside: showAvatars,
            showUsedPercent: false,
            showElapsedPercent: false,
            // Mug only: no beside stack, and no ordinary readings either.
            showRemainingBeside: besideStack != nil,
            ringCenter: .none,
            colorMode: iconColorMode,
            reading: ringReading,
            foreground: .white,
            besideTextSize: besideTextSize
        )
    }

    private func codexRemaining(_ window: CodexQuotaWindow) -> String? {
        if let timing = CodexEarlierWeeklyTiming(window: window, windows: store.codex.windows, now: clock) {
            return timing.menuBarText
        }
        return window.resetsAt.map { $0 > clock ? RemainingTime.format(seconds: $0.timeIntervalSince(clock)) : "↻" }
    }

    private func codexMeter(_ window: CodexQuotaWindow) -> QuotaMeter {
        let end = window.resetsAt.flatMap { $0 > clock ? $0 : nil }
        let start = end.flatMap { end in window.duration.map { end.addingTimeInterval(-$0) } }
        return QuotaMeter(name: "Codex", percentUsed: window.usedPercent,
            secondsRemaining: end.map { $0.timeIntervalSince(clock) },
            isUnavailable: window.usedPercent == nil, periodStart: start, periodEnd: end)
    }

    private func barIcon() -> NSImage {
        let cursor = store.cursorModels
        let other = store.otherModels
        let grok = store.grokBot

        let cursorFills: [Double?]
        let cursorBaseColors: [NSColor?]
        let cursorMeters: [QuotaMeter]
        if showOtherModels {
            let a = cursor.isUnavailable ? nil : cursor.percentUsed
            let b = other.isUnavailable ? nil : other.percentUsed
            cursorFills = [a, b]
            cursorBaseColors = [paceBarColor(cursor), paceBarColor(other)]
            cursorMeters = [cursor, other]
        } else {
            let a = cursor.isUnavailable ? nil : cursor.percentUsed
            cursorFills = [a]
            cursorBaseColors = [paceBarColor(cursor)]
            cursorMeters = [cursor]
        }
        // Auth error greys the auth-bound bars (Cursor/Grok rows); Codex
        // indicators append normally. Monochrome dims by alpha (template).
        func authGrey(_ color: NSColor?) -> NSColor? {
            guard store.authError != nil, color != nil else { return color }
            let alpha: CGFloat = iconColorMode == .monochrome ? 0.45 : 1
            return Self.unavailableQuotaColor.withAlphaComponent(alpha)
        }
        let cursorColors = zip(cursorBaseColors, cursorMeters).map { color, meter in
            authGrey(blinkedBarColor(color, meter: meter))
        }

        // Same billing cycle for Cursor Models + Other Models → one shared remaining + timeline.
        let cursorRemaining = sharedRemaining(cursor, other)
        let cursorTimeline = cursor.periodElapsedPercent(now: clock) ?? other.periodElapsedPercent(now: clock)
        let grokTimeline = grok.periodElapsedPercent(now: clock)

        let grokFill = grok.isUnavailable ? nil : grok.percentUsed
        let grokBaseColors: [NSColor?] = [paceBarColor(grok)]
        let grokColors = [authGrey(blinkedBarColor(grokBaseColors[0], meter: grok))]
        let rows = [
            BarIcon.Row(
                avatar: .cursor,
                fills: cursorFills,
                remaining: cursorRemaining,
                barColors: cursorColors,
                avatarColor: authGrey(blinkedAvatarColor(
                    lightAvatarColor(
                        from: cursorBaseColors,
                        slowPulse: needsCursorAvatarPulse
                    ),
                    meters: cursorMeters
                )),
                timeline: cursorTimeline
            ),
            BarIcon.Row(
                avatar: .grok,
                fills: [grokFill],
                remaining: liveRemaining(grok),
                barColors: grokColors,
                avatarColor: authGrey(blinkedAvatarColor(
                    lightAvatarColor(from: grokBaseColors),
                    meters: [grok]
                )),
                timeline: grokTimeline
            ),
        ]
        return BarIcon.image(
            rows: rows,
            showAvatars: showAvatars,
            showPercent: showUsedPercent,
            showRemaining: showRemaining,
            foreground: .white
        )
    }

    private func ringIcon() -> NSImage {
        let cursor = store.cursorModels
        let other = store.otherModels
        let grok = store.grokBot
        let cursorElapsed = cursor.periodElapsedPercent(now: clock) ?? other.periodElapsedPercent(now: clock)
        let grokElapsed = grok.periodElapsedPercent(now: clock)
        func segments(_ meter: QuotaMeter) -> Int? {
            guard segmentElapsedRing, let start = meter.periodStart, let end = meter.periodEnd else { return nil }
            return ElapsedRingSegmentation.count(duration: end.timeIntervalSince(start))
        }
        let cursorSegments = segments(cursor) ?? segments(other)
        let grokSegments = segments(grok)
        let cursorRemaining = sharedRemaining(cursor, other)
        let grokRemaining = liveRemaining(grok)

        // One phase for center icon color and beside used %; elapsed↔remaining is 2× slower.
        let showOtherPhase = nestCursorRings && showOtherModels && pairedShowsOther

        // Deal timeout beside the Cursor dials (Rings look only): separate dials put it
        // only next to Other Models; otherwise (combined Cursor dial, or the sole
        // Cursor dial when Other is hidden) it rides that dial. Earliest deadline wins.
        let dealStack: [String]? = {
            guard store.cursorModelDealsEnabled,
                  let seconds = CursorModelDealMatcher.earliestFreeDeadlineSeconds(
                      in: store.cursorModelDeals, now: clock)
            else { return nil }
            // Deal countdown presentation (Settings → Deal countdown):
            // timeout only = single floored stack; tag + one value = one
            // combined column; tag + two values = two columns. Tag-only
            // reuses the two-column lines as a presence trigger — RingIcon
            // draws the tag alone and reserves only its width.
            let stack: [String]
            switch dealBesideStyle {
            case .text:
                stack = RemainingTime.dealTimeoutStack(seconds: seconds)
            case .tagOneValue:
                stack = RemainingTime.dealTimeoutColumn(seconds: seconds)
            case .tagOnly, .verticalTag:
                stack = RemainingTime.dealTimeoutColumns(seconds: seconds)
            }
            return stack.isEmpty ? nil : stack
        }()

        let dials: [RingIcon.Dial]
        let cursorAvatarColor: NSColor? = {
            if showOtherModels {
                return lightAvatarColor(
                    from: [paceBarColor(cursor), paceBarColor(other)],
                    slowPulse: needsCursorAvatarPulse
                )
            }
            return lightAvatarColor(from: [paceBarColor(cursor)])
        }()
        let grokAvatarColor = lightAvatarColor(from: [paceBarColor(grok)])

        if !nestCursorRings {
            var list: [RingIcon.Dial] = [
                RingIcon.Dial(
                    avatar: .cursor,
                    showAvatar: true,
                    usedPcts: [cursor.isUnavailable ? nil : cursor.percentUsed],
                    brandColors: [paceBarColor(cursor)],
                    avatarColor: cursorAvatarColor,
                    elapsedPct: cursorElapsed,
                    segmentCount: cursorSegments,
                    remaining: cursorRemaining,
                    // Separate dials: the deal timeout belongs to Other Models below;
                    // only when Other is hidden does the deal ride this sole Cursor dial.
                    dealBesideStack: showOtherModels ? nil : dealStack,
                    dealBesideStyle: dealBesideStyle,
                    displayedUsedIndex: 0,
                    blinkOff: [quotaBlinkOff(cursor)]
                ),
            ]
            if showOtherModels {
                list.append(RingIcon.Dial(
                    avatar: .cursor,
                    showAvatar: true,
                    usedPcts: [other.isUnavailable ? nil : other.percentUsed],
                    brandColors: [paceBarColor(other)],
                    avatarColor: lightAvatarColor(from: [paceBarColor(other)]),
                    elapsedPct: cursorElapsed,
                    segmentCount: cursorSegments,
                    remaining: cursorRemaining,
                    dealBesideStack: dealStack,
                    dealBesideStyle: dealBesideStyle,
                    displayedUsedIndex: 0,
                    blinkOff: [quotaBlinkOff(other)]
                ))
            }
            list.append(RingIcon.Dial(
                avatar: .grok,
                showAvatar: true,
                usedPcts: [grok.isUnavailable ? nil : grok.percentUsed],
                brandColors: [paceBarColor(grok)],
                avatarColor: grokAvatarColor,
                elapsedPct: grokElapsed,
                segmentCount: grokSegments,
                remaining: grokRemaining,
                displayedUsedIndex: 0,
                blinkOff: [quotaBlinkOff(grok)]
            ))
            dials = list
        } else {
            let useds: [Double?]
            let fills: [NSColor?]
            if showOtherModels {
                useds = [
                    cursor.isUnavailable ? nil : cursor.percentUsed,
                    other.isUnavailable ? nil : other.percentUsed,
                ]
                fills = [paceBarColor(cursor), paceBarColor(other)]
            } else {
                useds = [cursor.isUnavailable ? nil : cursor.percentUsed]
                fills = [paceBarColor(cursor)]
            }
            let cursorBlink: [Bool] = showOtherModels
                ? [quotaBlinkOff(cursor), quotaBlinkOff(other)]
                : [quotaBlinkOff(cursor)]
            dials = [
                RingIcon.Dial(
                    avatar: .cursor,
                    showAvatar: true,
                    usedPcts: useds,
                    brandColors: fills,
                    avatarColor: cursorAvatarColor,
                    elapsedPct: cursorElapsed,
                    segmentCount: cursorSegments,
                    remaining: cursorRemaining,
                    dealBesideStack: dealStack,
                    dealBesideStyle: dealBesideStyle,
                    displayedUsedIndex: showOtherPhase ? 1 : 0,
                    blinkOff: cursorBlink
                ),
                RingIcon.Dial(
                    avatar: .grok,
                    showAvatar: true,
                    usedPcts: [grok.isUnavailable ? nil : grok.percentUsed],
                    brandColors: [paceBarColor(grok)],
                    avatarColor: grokAvatarColor,
                    elapsedPct: grokElapsed,
                    segmentCount: grokSegments,
                    remaining: grokRemaining,
                    displayedUsedIndex: 0,
                    blinkOff: [quotaBlinkOff(grok)]
                ),
            ]
        }

        // Auth error: grey the auth-bound dials (Cursor, Grok) with one
        // travelling segment per time ring; Codex indicators append normally.
        // Deal-tag geometry also scales with the beside-text size here
        // (identity at Small), covering both dial layouts above.
        let greyedDials: [RingIcon.Dial] = dials.map { dial in
            var copy = dial
            copy.dealTagGeometry = dial.dealTagGeometry.scaled(besideTextSize: besideTextSize)
            guard store.authError != nil else { return copy }
            copy.authGreyed = true
            copy.authTravelPhase = iconAnimTick
            return copy
        }
        return RingIcon.image(
            dials: greyedDials,
            showAvatarsBeside: showAvatars,
            showUsedPercent: showUsedPercent,
            showElapsedPercent: alternateElapsedActive ? false : showElapsedPercent,
            showRemainingBeside: alternateElapsedActive ? false : showRemaining,
            alternateShowsRemaining: alternateElapsedActive ? alternateShowsRemainingPhase : nil,
            ringCenter: ringCenterContent,
            colorMode: iconColorMode,
            reading: ringReading,
            foreground: .white,
            besideTextSize: besideTextSize
        )
    }

    private static let unavailableQuotaColor = NSColor(srgbRed: 0x9c / 255, green: 0x9c / 255, blue: 0xa3 / 255, alpha: 1)

    /// Light Cards shades, sampled in sRGB from the supplied swatches.
    private func tintColor(_ tint: SymbolTint) -> NSColor {
        switch tint {
        case .neutral: return .labelColor
        case .under: return NSColor(srgbRed: 0x69 / 255, green: 0xb2 / 255, blue: 0xfd / 255, alpha: 1)
        case .ok: return NSColor(srgbRed: 0x79 / 255, green: 0xd0 / 255, blue: 0x8e / 255, alpha: 1)
        case .warning: return NSColor(srgbRed: 0xfc / 255, green: 0xbf / 255, blue: 0x5e / 255, alpha: 1)
        case .critical: return NSColor(srgbRed: 0xfc / 255, green: 0x87 / 255, blue: 0x80 / 255, alpha: 1)
        }
    }

    private func quotaReadingUnavailable(_ meter: QuotaMeter) -> Bool {
        guard !meter.isUnavailable, meter.percentUsed?.isFinite == true else { return true }
        if meter.name == "Codex" { return codexReadingUnavailable }
        return store.failedQuotaFamilies.contains(PaceAlertFamily.resolve(meterName: meter.name))
    }

    private func paceTint(_ meter: QuotaMeter) -> SymbolTint? {
        guard iconColorMode == .byLevel, !quotaReadingUnavailable(meter) else { return nil }
        let tint = paceChrome(meter).tint
        return tint == .neutral ? nil : tint
    }

    /// Pace color for the quota fill in Bars and Rings.
    private func paceBarColor(_ meter: QuotaMeter) -> NSColor? {
        guard iconColorMode == .byLevel else { return nil }
        if quotaReadingUnavailable(meter) { return Self.unavailableQuotaColor }
        return paceTint(meter).map(tintColor)
    }

    /// Resolve corridor tint and the optional significant-pace blink.
    private func paceChrome(_ meter: QuotaMeter) -> PaceChrome {
        PaceChromeResolver.resolve(
            corridorKind: meterAlertKind(meter),
            corridorAlertsEnabled: useSmartPaceAlerts,
            blinkEnabled: blinkSignificantPace
        )
    }

    private func meterAlertKind(_ meter: QuotaMeter) -> PaceAlertKind? {
        guard !meter.isUnavailable else { return nil }
        if let pct = meter.percentUsed,
           let start = meter.periodStart,
           let end = meter.periodEnd,
           let t = PaceCalculator.elapsedFraction(periodStart: start, periodEnd: end) {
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
        if meter.percentUsed ?? 0 >= 100 { return .exhausted }
        return nil
    }

    private func meterNeedsBlink(_ meter: QuotaMeter) -> Bool {
        guard !quotaReadingUnavailable(meter) else { return false }
        return paceChrome(meter).blink
    }

    /// Off beat for one quota ring — same 1.0s pulse as `blinkedBarColor`.
    private func quotaBlinkOff(_ meter: QuotaMeter) -> Bool {
        meterNeedsBlink(meter) && !significantBlinkLit
    }

    /// Significant under/over fill pulse uses `significantBlinkLit` (1.0s half-cycle).
    private func blinkedBarColor(_ base: NSColor?, meter: QuotaMeter) -> NSColor? {
        guard meterNeedsBlink(meter) else { return base }
        if significantBlinkLit { return base }
        if let base { return base.withAlphaComponent(0.35) }
        // Monochrome: dim the ink fill while "off".
        return NSColor.white.withAlphaComponent(0.35)
    }

    private func blinkedAvatarColor(_ base: NSColor?, meters: [QuotaMeter]) -> NSColor? {
        guard meters.contains(where: meterNeedsBlink) else { return base }
        if significantBlinkLit { return base }
        if let base { return base.withAlphaComponent(0.4) }
        return NSColor.white.withAlphaComponent(0.4)
    }

    /// Avatar tint: light mix toward white. `slowPulse` → Models↔Other on `pairedShowsOther`
    /// (same flag as nested dial used %).
    private func lightAvatarColor(
        from barColors: [NSColor?],
        slowPulse: Bool = false
    ) -> NSColor? {
        guard barColors.contains(where: { $0 != nil }) else { return nil }
        let blended: NSColor
        if slowPulse, barColors.count >= 2 {
            // Index-aligned with usedPcts / displayedUsedIndex — do not compactMap (nil would shift).
            let idx = pairedShowsOther ? 1 : 0
            if let picked = barColors[idx] {
                blended = picked
            } else if let fallback = barColors[1 - idx] ?? barColors.compactMap({ $0 }).first {
                blended = fallback
            } else {
                return nil
            }
        } else if let first = barColors.compactMap({ $0 }).first {
            blended = first
        } else {
            return nil
        }
        return lighten(blended, towardWhite: 0.22)
    }

    private func lighten(_ color: NSColor, towardWhite amount: CGFloat) -> NSColor {
        let c = color.usingColorSpace(.deviceRGB) ?? color
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        let m = min(max(amount, 0), 1)
        return NSColor(
            calibratedRed: r + (1 - r) * m,
            green: g + (1 - g) * m,
            blue: b + (1 - b) * m,
            alpha: 1
        )
    }
}
