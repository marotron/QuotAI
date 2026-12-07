import AppKit
import SwiftUI

struct OwnedMenuActions {
    var dismiss: () -> Void = {}
    var openSettings: () -> Void = {}
    var openChart: () -> Void = {}
}

private enum OwnedMenuActionsKey: EnvironmentKey {
    static let defaultValue = OwnedMenuActions()
}

private enum ReturnToOwnedMenuKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var ownedMenuActions: OwnedMenuActions {
        get { self[OwnedMenuActionsKey.self] }
        set { self[OwnedMenuActionsKey.self] = newValue }
    }

    var returnToOwnedMenu: () -> Void {
        get { self[ReturnToOwnedMenuKey.self] }
        set { self[ReturnToOwnedMenuKey.self] = newValue }
    }
}

final class OwnedMenuAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct OwnedMenuBootstrap<Content: View, Label: View>: NSViewRepresentable {
    let host: OwnedMenuController
    @ViewBuilder let content: () -> Content
    @ViewBuilder let label: () -> Label
    let onShow: () -> Void
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    func makeNSView(context: Context) -> BootstrapView { BootstrapView() }

    func updateNSView(_ nsView: BootstrapView, context: Context) {
        let actions = OwnedMenuActions(
            dismiss: { [weak host] in host?.hide() },
            openSettings: { [weak host] in
                host?.hide()
                SettingsWindowElevator.show { openSettings() }
            },
            openChart: { [weak host] in
                host?.hide()
                MenuBarActivationPolicy.preferRegular()
                openWindow(id: QuotaHistoryModel.detachedWindowID)
                DispatchQueue.main.async { MenuBarActivationPolicy.focusQuotaChartWindow() }
            }
        )
        host.configure(content: content().environment(\.ownedMenuActions, actions),
                       label: label(), onShow: onShow)
    }

    final class BootstrapView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.alphaValue = 0
            window.ignoresMouseEvents = true
            window.isRestorable = false
            DispatchQueue.main.async { [weak window] in window?.orderOut(nil) }
        }
    }
}

private final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var onEscape: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

private final class StatusLabelHost: NSHostingView<AnyView> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func accessibilityIsIgnored() -> Bool { true }
}

@MainActor
final class OwnedMenuController: NSObject, ObservableObject {
    private let width: CGFloat = 470
    private let item = NSStatusBar.system.statusItem(withLength: 34)
    private var panel: MenuPanel?
    private var panelView: NSHostingView<AnyView>?
    private var statusLabel: StatusLabelHost?
    private var naturalHeight: CGFloat = 400
    private var monitors: [Any] = []
    private var onShow: (() -> Void)?

    override init() {
        super.init()
        item.autosaveName = "QuotAI"
        item.button?.setAccessibilityLabel("QuotAI")
        item.button?.toolTip = "QuotAI"
        item.button?.target = self
        item.button?.action = #selector(toggle)
    }

    func configure(content: some View, label: some View, onShow: @escaping () -> Void) {
        self.onShow = onShow
        installLabel(label)
        let shape = RoundedRectangle(cornerRadius: PanelChrome.windowRadius, style: .continuous)
        let root = ScrollView {
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { [weak self] height in
                    self?.naturalHeight = ceil(height)
                    self?.position()
                }
        }
        .scrollIndicators(.never)
        .modifier(QuotAIMenuSurface(cornerRadius: PanelChrome.windowRadius))
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.4), lineWidth: 0.5).allowsHitTesting(false))
        if let panelView {
            panelView.rootView = AnyView(root)
            return
        }
        let window = MenuPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: naturalHeight),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        window.title = "QuotAI Menu"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.level = .statusBar
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        window.isReleasedWhenClosed = false
        window.onEscape = { [weak self] in self?.hide() }
        let hostingView = NSHostingView(rootView: AnyView(root))
        hostingView.sizingOptions = []
        window.contentView = hostingView
        panelView = hostingView
        panel = window
    }

    private func installLabel(_ label: some View) {
        guard let button = item.button else { return }
        let view = AnyView(label.fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { [weak self] width in
                DispatchQueue.main.async {
                    guard let self else { return }
                    let length = max(22, ceil(width) + 10)
                    guard self.item.length != length else { return }
                    self.item.length = length
                    if self.panel?.isVisible == true { self.position() }
                }
            })
        if let statusLabel {
            statusLabel.rootView = view
        } else {
            let hosting = StatusLabelHost(rootView: view)
            hosting.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(hosting)
            NSLayoutConstraint.activate([
                hosting.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                hosting.centerYAnchor.constraint(equalTo: button.centerYAnchor)
            ])
            statusLabel = hosting
        }
    }

    @objc private func toggle() {
        if panel?.isVisible == true { hide() } else { show() }
    }

    func show() {
        guard let panel, !panel.isVisible, anchor != nil else { return }
        onShow?()
        position()
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        startMonitoring()
    }

    func hide() {
        panel?.orderOut(nil)
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    private var anchor: NSRect? {
        guard let button = item.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    private func position() {
        guard let panel, let anchor, let screen = item.button?.window?.screen ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let top = min(anchor.minY - 4, area.maxY)
        let height = min(max(1, naturalHeight), max(1, top - area.minY - 5))
        let x = max(area.minX + 5, min(anchor.midX - width / 2, area.maxX - width - 5))
        let frame = NSRect(x: x, y: top - height, width: width, height: height)
        guard panel.frame != frame else { return }
        panel.setFrame(frame, display: panel.isVisible)
        panel.invalidateShadow()
    }

    private func startMonitoring() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let local = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown), handler: { [weak self] event in
            guard let self, let panel = self.panel else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 && event.window === panel {
                    self.hide()
                    return nil
                }
                return event
            }
            if event.window !== panel && event.window?.parent !== panel &&
                !panel.frame.contains(NSEvent.mouseLocation) &&
                !(self.anchor?.contains(NSEvent.mouseLocation) ?? false) {
                self.hide()
            }
            return event
        }) {
            monitors.append(local)
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in
            guard let self, !(self.anchor?.contains(NSEvent.mouseLocation) ?? false) else { return }
            self.hide()
        }) {
            monitors.append(global)
        }
    }
}
