import AppKit
import SwiftUI

/// Bind history to the same in-memory store and validated Codex account as the live panel.
struct LiveQuotaHistoryChart: View {
    @ObservedObject var store: QuotaStore
    @ObservedObject var history: QuotaHistoryModel
    let detached: Bool

    private struct Source: Equatable {
        let epoch: Int
        let accountID: String?
        let includesCodex: Bool
    }

    var body: some View {
        let includesCodex = store.codex.enabled && !store.codex.requiresSignIn
        let source = Source(
            epoch: store.paceHistoryEpoch,
            accountID: includesCodex ? store.codex.activeAccountID : nil,
            includesCodex: includesCodex
        )
        HistoryChartWell(store: store, history: history, detached: detached)
            .onChange(of: source, initial: true) { _, source in
                history.reload(from: store.paceHistoryStore, accountID: source.accountID,
                               includesCodex: source.includesCodex, codexWindowResets: store.codexEarlyWindowResets)
            }
    }
}

struct DetachedQuotaHistoryChart: View {
    @ObservedObject var store: QuotaStore
    @ObservedObject var history: QuotaHistoryModel
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.returnToOwnedMenu) private var returnToOwnedMenu
    @State private var returnHovered = false

    var body: some View {
        FittedHistoryScroll {
            LiveQuotaHistoryChart(store: store, history: history, detached: true)
                .padding(14)
        }
        .frame(minWidth: 430, idealWidth: 650, maxWidth: 900)
        .modifier(QuotAIWindowSurface())
        .background(DetachedQuotaChartWindowObserver(history: history))
        .toolbar {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                ToolbarItem(placement: .primaryAction) { returnButton }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .primaryAction) { returnButton }
            }
            #else
            ToolbarItem(placement: .primaryAction) { returnButton }
            #endif
        }
        .onAppear {
            history.detachToWindow()
            MenuBarActivationPolicy.preferRegular()
            MenuBarActivationPolicy.focusQuotaChartWindow()
        }
        .onDisappear {
            // Closing via traffic lights leaves Live pace; reattach already cleared detached.
            if history.detached {
                history.detached = false
                history.noteDetachedWindowKey(false)
            }
            MenuBarActivationPolicy.restoreAccessoryIfIdle()
        }
    }

    private var returnButton: some View {
                Button {
                    history.reattachToMenu()
                    dismissWindow(id: QuotaHistoryModel.detachedWindowID)
                    DispatchQueue.main.async { returnToOwnedMenu() }
                } label: {
                    Label("Return to menu", systemImage: "rectangle.portrait.and.arrow.right")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 11))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                }
                .buttonStyle(PanelActionButtonStyle(isHovered: returnHovered))
                .onContinuousHover { phase in
                    switch phase {
                    case .active: returnHovered = true
                    case .ended: returnHovered = false
                    }
                }
                .help("Close this window and show History in the menu panel")
                .accessibilityIdentifier("reattachQuotaHistory")
                .padding(.trailing, 10)
    }
}

/// Tracks key-window state for the detached Quota Chart so Live pace can offer Focus chart.
private struct DetachedQuotaChartWindowObserver: NSViewRepresentable {
    @ObservedObject var history: QuotaHistoryModel

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.install(on: view, history: history)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.history = history
        context.coordinator.refresh(from: nsView)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor
    final class Coordinator {
        var history: QuotaHistoryModel?
        private var becomeKey: NSObjectProtocol?
        private var resignKey: NSObjectProtocol?
        private weak var observedWindow: NSWindow?

        func install(on view: NSView, history: QuotaHistoryModel) {
            self.history = history
            becomeKey = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main
            ) { [weak self] note in
                MainActor.assumeIsolated {
                    self?.handleKeyChange(note.object as? NSWindow, isKey: true)
                }
            }
            resignKey = NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification, object: nil, queue: .main
            ) { [weak self] note in
                MainActor.assumeIsolated {
                    self?.handleKeyChange(note.object as? NSWindow, isKey: false)
                }
            }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let view else { return }
                self?.refresh(from: view)
            }
        }

        func refresh(from view: NSView) {
            guard let window = view.window else { return }
            observedWindow = window
            if window.identifier == nil {
                window.identifier = NSUserInterfaceItemIdentifier(QuotaHistoryWindowID.detached)
            }
            history?.noteDetachedWindowKey(window.isKeyWindow)
        }

        private func handleKeyChange(_ window: NSWindow?, isKey: Bool) {
            guard let window, MenuBarActivationPolicy.isQuotaChartWindow(window)
                    || window === observedWindow else { return }
            history?.noteDetachedWindowKey(isKey)
        }

        deinit {
            if let becomeKey { NotificationCenter.default.removeObserver(becomeKey) }
            if let resignKey { NotificationCenter.default.removeObserver(resignKey) }
        }
    }
}
