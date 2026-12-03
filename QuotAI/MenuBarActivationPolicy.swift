import AppKit

/// LSUIElement apps stay `.accessory` until a titled window needs a Dock icon.
enum MenuBarActivationPolicy {
    /// Show the Dock icon while Settings, About, or Quota Chart is frontmost.
    static func preferRegular() {
        NSApp.setActivationPolicy(.regular)
    }

    /// Drop back to menu-bar-only when no titled, visible window still needs the Dock.
    static func restoreAccessoryIfIdle() {
        let keepsDock = NSApp.windows.contains { window in
            guard window.isVisible || window.isMiniaturized else { return false }
            guard window.styleMask.contains(.titled) else { return false }
            let className = String(describing: type(of: window))
            if className.contains("StatusItem") || className.contains("MenuBarExtra") { return false }
            return true
        }
        if !keepsDock {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    static func isQuotaChartWindow(_ window: NSWindow) -> Bool {
        if window.identifier?.rawValue == QuotaHistoryWindowID.detached { return true }
        return window.title == "Quota Chart" || window.title == "Quota Chart Preview"
    }

    static func focusQuotaChartWindow() {
        preferRegular()
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where isQuotaChartWindow(window) {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }
}
