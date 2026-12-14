import SwiftUI
import AppKit
import Combine
import QuotAICore

/// Design-preview host for `MenuBarWindowPanel` plus a real menu-bar status item.
///
/// Compiles the real panel sources (shared with the `QuotAI` target) against a seeded
/// `QuotaStore` — no network, no keychain. Codex **Exhausted** drives the 5h wait-motif
/// lockout reveal on the system menu-bar dial (local clock only).
@main
struct QuotAIPanelPreviewApp: App {
    @NSApplicationDelegateAdaptor(PreviewAppDelegate.self) private var appDelegate
    @StateObject private var session = PanelPreviewSession()

    var body: some Scene {
        // Declared first so launch opens the controls window; MenuBarExtra alone
        // otherwise suppresses WindowGroup until something calls openWindow.
        WindowGroup(id: PreviewSceneID.controls) {
            PanelPreviewRoot(session: session)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 470, height: 720)

        WindowGroup("Blocked sibling · Swift proto", id: BlockedSiblingChromeSceneID.window) {
            BlockedSiblingChromePrototypeRoot()
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 470, height: 780)

        MenuBarExtra {
            PreviewMenuBarPanel(session: session)
                .modifier(MenuBarWindowChrome())
        } label: {
            PreviewMenuBarIcon(session: session)
        }
        .menuBarExtraStyle(.window)

        Window("Quota Chart", id: QuotaHistoryModel.detachedWindowID) {
            DetachedQuotaHistoryChart(store: session.store, history: session.historyBrowser)
        }
        .defaultSize(width: 650, height: 500)
        .windowResizability(.contentSize)
    }
}

private enum PreviewSceneID {
    static let controls = "panel-preview-controls"
}

/// Forces a regular (non-accessory) activation policy and brings the controls window forward.
final class PreviewAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        DispatchQueue.main.async {
            Self.orderControlsFront()
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { Self.orderControlsFront() }
        return true
    }

    static func orderControlsFront() {
        if let window = NSApp.windows.first(where: { $0.title == "QuotAI Panel Preview" || $0.identifier?.rawValue == PreviewSceneID.controls }) {
            window.makeKeyAndOrderFront(nil)
            return
        }
        // Untitled WindowGroup content often lands without our title yet — prefer the non-status-item window.
        for window in NSApp.windows where window.isVisible || window.isMiniaturized {
            let className = String(describing: type(of: window))
            if className.contains("StatusItem") || className.contains("MenuBarExtra") { continue }
            window.makeKeyAndOrderFront(nil)
            return
        }
        NSApp.windows.first?.makeKeyAndOrderFront(nil)
    }
}

/// Shared store + lockout controls for the preview window and the status item.
@MainActor
final class PanelPreviewSession: ObservableObject {
    let store: QuotaStore
    let historyBrowser = QuotaHistoryModel()

    @Published var codexBlock = "Normal"
    @Published var lockoutLeftMinutes = 60.0
    @Published var lockoutSpeed = 30.0
    @Published var scrubbing = false
    @Published var scrubPct = 0.0
    @Published var exhaustedAt = Date()
    @Published var lockoutDuration: TimeInterval = 3600
    @Published var revealTick = 0
    /// Exhausted dial center shows compact lockout countdown when on.
    @Published var showLockoutTimeout = true
    /// Menu-bar icon color mode for lockout palette (byLevel → red cover; mono → gray cover).
    @Published var iconColorMode: IconColorMode = .byLevel

    private var revealTimer: AnyCancellable?
    private var storeBag: AnyCancellable?

    var lockoutActive: Bool { codexBlock == "Exhausted" }
    var blockedActive: Bool { codexBlock == "Blocked" }

    var revealFraction: Double {
        guard lockoutActive else { return 0 }
        if scrubbing { return scrubPct / 100 }
        return CodexFiveHourLockoutReveal.revealFraction(
            exhaustedAt: exhaustedAt,
            lockoutDuration: lockoutDuration,
            now: Date(),
            speed: lockoutSpeed
        )
    }

    /// Wall-clock seconds left in the seeded lockout (accounts for demo speed / scrub).
    var lockoutRemainingSeconds: TimeInterval {
        max(0, lockoutDuration * (1 - revealFraction))
    }

    var lockoutTimeoutLabel: String? {
        guard lockoutActive, showLockoutTimeout else { return nil }
        return RemainingTime.lockoutStack(seconds: lockoutRemainingSeconds).joined(separator: "\n")
    }

    var lockoutBesideStack: [String]? {
        guard lockoutActive, showLockoutTimeout else { return nil }
        return RemainingTime.lockoutStack(seconds: lockoutRemainingSeconds)
    }

    init() {
        let temporary = FileManager.default.temporaryDirectory
        let historyURL = ProcessInfo.processInfo.arguments.contains("--early-window-reset")
            ? temporary.appendingPathComponent("quotai-panel-preview-reset-\(UUID().uuidString)", isDirectory: true)
                .appendingPathComponent("history.json")
            : temporary.appendingPathComponent("quotai-panel-preview-history.json")
        store = QuotaStore(previewHistoryFileURL: historyURL)
        storeBag = store.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
        revealTimer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, self.lockoutActive, !self.scrubbing else { return }
                self.revealTick &+= 1
            }
        applyCodexBlock(codexBlock)
    }

    func applyCodexBlock(_ value: String) {
        codexBlock = value
        if value == "Exhausted" {
            restartLockout()
        } else {
            store.codex.setPanelPreviewBlock(value)
            revealTick &+= 1
        }
    }

    func restartLockout() {
        scrubbing = false
        scrubPct = 0
        lockoutDuration = lockoutLeftMinutes * 60
        exhaustedAt = Date()
        store.codex.setPanelPreviewBlock(
            "Exhausted",
            lockoutRemaining: lockoutDuration,
            now: exhaustedAt
        )
        revealTick &+= 1
    }

    func jumpScrub(_ pct: Double) {
        scrubbing = true
        scrubPct = pct
        revealTick &+= 1
    }

    func resumeLive() {
        scrubbing = false
        revealTick &+= 1
    }
}

private enum PreviewAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

private struct PanelPreviewRoot: View {
    @ObservedObject var session: PanelPreviewSession
    @State private var appearance: PreviewAppearance = .system
    @AppStorage("quotaView") private var quotaView: QuotaViewLayout = .cards
    @AppStorage("showPaceChart") private var showPaceChart = true
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Picker("Layout", selection: $quotaView) {
                    Text("List").tag(QuotaViewLayout.list)
                    Text("Cards").tag(QuotaViewLayout.cards)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 120)

                Toggle("Chart", isOn: $showPaceChart)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))

                Picker("Codex", selection: Binding(
                    get: { session.codexBlock },
                    set: { session.applyCodexBlock($0) }
                )) {
                    Text("Normal").tag("Normal")
                    Text("Blocked").tag("Blocked")
                    Text("Exhausted").tag("Exhausted")
                }
                .frame(width: 130)

                Button("Blocked tape…") {
                    openWindow(id: BlockedSiblingChromeSceneID.window)
                }
                .font(.system(size: 11))
                .help("Open G2 / B+C Swift prototype for blocked sibling chrome")

                Spacer(minLength: 4)

                Picker("Appearance", selection: $appearance) {
                    ForEach(PreviewAppearance.allCases) { mode in
                        Text(mode.rawValue.capitalized).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 160)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.bar)

            Text("Menu-bar dial is the system status item; this window holds the preview controls.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(nsColor: .windowBackgroundColor))

            if session.lockoutActive {
                LockoutRevealControls(session: session)
            } else if session.blockedActive {
                Text("Blocked · static pale last-read dial (same dim alphas as lockout base; no motion). Diagonal hatch parked in the HTML proto.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                    .background(Color(nsColor: .windowBackgroundColor))
            }

            MenuBarWindowPanel(
                store: session.store,
                historyBrowser: session.historyBrowser,
                showOtherModels: true,
                corridorAlertsEnabled: true,
                cursorThresholds: .default,
                grokThresholds: .grokDefault
            )
            .preferredColorScheme(appearance.scheme)
        }
        .frame(width: 470)
        .navigationTitle("QuotAI Panel Preview")
    }
}

/// Exhausted-mode controls for the local lockout reveal dial.
private struct LockoutRevealControls: View {
    @ObservedObject var session: PanelPreviewSession

    /// Fixed sample dial for the Color | Mono comparison strip.
    private static func sampleLockout(
        pct: Double,
        mode: IconColorMode,
        stack: [String]?
    ) -> NSImage {
        let dial = RingIcon.Dial(
            avatar: .codex,
            showAvatar: true,
            usedPcts: [nil],
            brandColors: [nil],
            avatarColor: .white,
            elapsedPct: nil,
            remaining: nil,
            lockoutBesideStack: stack,
            displayedUsedIndex: 0,
            blinkOff: [false],
            lockoutRevealPct: pct,
            lockoutRevealBright: .waitMotif,
            paleReading: false
        )
        return RingIcon.image(
            dials: [dial],
            showAvatarsBeside: true,
            showUsedPercent: false,
            showElapsedPercent: false,
            showRemainingBeside: true,
            ringCenter: .none,
            colorMode: mode,
            foreground: .white
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("5h lockout reveal · wait motif · local timer")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("Tall glass mug in dial-critical red (grey in Monochrome); coffee level sinks full → empty and steam waves fall 5 → 0 as the wait runs down. Beside countdown sits close to the mug and prints deal-tag style in a monospaced font: padded uppercase, digits white with grey leading zeros, thin red unit.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker("Color mode", selection: $session.iconColorMode) {
                Text("By pace · red").tag(IconColorMode.byLevel)
                Text("Monochrome · gray").tag(IconColorMode.monochrome)
            }
            .pickerStyle(.segmented)
            .font(.system(size: 11))
            .onChange(of: session.iconColorMode) { _, _ in
                session.revealTick &+= 1
            }

            // Side-by-side samples at the live scrub so both palettes stay visible.
            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Image(nsImage: Self.sampleLockout(
                        pct: session.revealFraction,
                        mode: .byLevel,
                        stack: session.lockoutBesideStack
                    ))
                    .interpolation(.high)
                    Text("By pace")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                VStack(spacing: 4) {
                    Image(nsImage: Self.sampleLockout(
                        pct: session.revealFraction,
                        mode: .monochrome,
                        stack: session.lockoutBesideStack
                    ))
                    .interpolation(.high)
                    Text("Monochrome")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2)
            .id("\(session.revealTick)-samples")

            Toggle("Show beside timeout stack", isOn: $session.showLockoutTimeout)
                .toggleStyle(.checkbox)
                .font(.system(size: 11))
                .onChange(of: session.showLockoutTimeout) { _, _ in
                    session.revealTick &+= 1
                }
            Text(session.showLockoutTimeout
                 ? "Beside · \(session.lockoutTimeoutLabel?.replacingOccurrences(of: "\n", with: " ") ?? "—")"
                 : "Beside · hidden")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Left at exhaustion · \(Int(session.lockoutLeftMinutes))m")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Slider(value: $session.lockoutLeftMinutes, in: 5...180, step: 5) { editing in
                        if !editing { session.restartLockout() }
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Demo speed · \(Int(session.lockoutSpeed))×")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Slider(value: $session.lockoutSpeed, in: 1...120, step: 1)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(session.scrubbing
                     ? "Scrub · \(Int(session.scrubPct))%"
                     : "Scrub · live \(Int((session.revealFraction * 100).rounded()))%")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Slider(value: $session.scrubPct, in: 0...100, step: 1)
                    .onChange(of: session.scrubPct) { _, _ in session.scrubbing = true }
            }
            HStack(spacing: 8) {
                Button("Restart 0%") { session.restartLockout() }
                Button("25%") { session.jumpScrub(25) }
                Button("50%") { session.jumpScrub(50) }
                Button("75%") { session.jumpScrub(75) }
                Button("Resume live") { session.resumeLive() }
            }
            .controlSize(.small)
            .font(.system(size: 11))
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

/// Dropdown content for the preview status item, with a control to re-open the window.
private struct PreviewMenuBarPanel: View {
    @ObservedObject var session: PanelPreviewSession
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Panel Preview")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button("Controls") {
                    openWindow(id: PreviewSceneID.controls)
                    DispatchQueue.main.async {
                        PreviewAppDelegate.orderControlsFront()
                        NSApp.activate(ignoringOtherApps: true)
                    }
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            MenuBarWindowPanel(
                store: session.store,
                historyBrowser: session.historyBrowser,
                showOtherModels: true,
                corridorAlertsEnabled: true,
                cursorThresholds: .default,
                grokThresholds: .grokDefault
            )
        }
    }
}

/// Real menu-bar status item label — same RingIcon path as the proposed shipping dial.
private struct PreviewMenuBarIcon: View {
    @ObservedObject var session: PanelPreviewSession

    private let exhaustedRed = NSColor(srgbRed: 0xfc / 255, green: 0x87 / 255, blue: 0x80 / 255, alpha: 1)
    private let onPaceGreen = NSColor(srgbRed: 0x79 / 255, green: 0xd0 / 255, blue: 0x8e / 255, alpha: 1)

    var body: some View {
        Image(nsImage: dialImage())
            .interpolation(.high)
            .id("\(session.revealTick)-\(session.showLockoutTimeout)-\(session.iconColorMode.rawValue)")
    }

    private func dialImage() -> NSImage {
        let store = session.store
        let clock = store.displayClock
        let lockoutRevealPct: Double? = session.lockoutActive ? session.revealFraction : nil
        let windows = store.codex.displayWindows
        guard let pair = CodexFiveHourWeeklyRatioWindows.menuBarSplitPair(from: store.codex.windows)
                ?? CodexFiveHourWeeklyRatioWindows.selectPair(from: windows)
        else {
            return RingIcon.image(
                dials: [RingIcon.Dial(
                    avatar: .codex, showAvatar: true, usedPcts: [nil], brandColors: [nil],
                    elapsedPct: nil, remaining: nil, displayedUsedIndex: 0
                )],
                showAvatarsBeside: true, showUsedPercent: true, showElapsedPercent: false,
                showRemainingBeside: true, ringCenter: .icon, colorMode: .byLevel,
                foreground: .white
            )
        }

        func period(_ window: CodexQuotaWindow, color: NSColor?) -> RingIcon.SplitPeriod {
            let end = window.resetsAt.flatMap { $0 > clock ? $0 : nil }
            let start = end.flatMap { end in window.duration.map { end.addingTimeInterval(-$0) } }
            let meter = QuotaMeter(
                name: "Codex", percentUsed: window.usedPercent,
                secondsRemaining: end.map { $0.timeIntervalSince(clock) },
                isUnavailable: window.usedPercent == nil, periodStart: start, periodEnd: end
            )
            let remaining: String? = {
                if let timing = CodexEarlierWeeklyTiming(window: window, windows: store.codex.windows, now: clock) {
                    return timing.menuBarText
                }
                return window.resetsAt.map {
                    $0 > clock ? RemainingTime.format(seconds: $0.timeIntervalSince(clock)) : "↻"
                }
            }()
            return RingIcon.SplitPeriod(
                usedPct: window.usedPercent,
                elapsedPct: meter.periodElapsedPercent(now: clock),
                remaining: remaining,
                quotaColor: color,
                blinkOff: false
            )
        }

        let shortColor: NSColor? = (pair.short.usedPercent ?? 0) >= 100 ? exhaustedRed : onPaceGreen
        let weeklyColor: NSColor? = (pair.long.usedPercent ?? 0) >= 100 ? exhaustedRed : onPaceGreen
        let weeklyPeriod = period(pair.long, color: weeklyColor)
        let exhaustedShort = period(pair.short, color: shortColor)

        let timeout = session.lockoutTimeoutLabel
        let besideStack = session.lockoutBesideStack
        let dial: RingIcon.Dial
        if lockoutRevealPct != nil {
            dial = RingIcon.Dial(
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
                lockoutRevealPct: lockoutRevealPct,
                lockoutRevealBright: .waitMotif,
                paleReading: false
            )
        } else {
            dial = RingIcon.Dial(
                avatar: .codex,
                showAvatar: true,
                usedPcts: [],
                brandColors: [],
                elapsedPct: nil,
                remaining: timeout,
                displayedUsedIndex: 0,
                codexSplit: .init(short: exhaustedShort, weekly: weeklyPeriod),
                paleReading: session.blockedActive
            )
        }
        return RingIcon.image(
            dials: [dial],
            showAvatarsBeside: true,
            showUsedPercent: lockoutRevealPct == nil,
            showElapsedPercent: false,
            showRemainingBeside: true,
            ringCenter: lockoutRevealPct != nil ? .none : (timeout != nil ? .remaining : .icon),
            colorMode: session.iconColorMode,
            foreground: .white
        )
    }
}

#Preview("Dropdown panel") {
    PanelPreviewRoot(session: PanelPreviewSession())
}
