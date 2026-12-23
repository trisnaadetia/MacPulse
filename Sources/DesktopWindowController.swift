import AppKit
import SwiftUI

@MainActor
final class DesktopWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private unowned let viewModel: MacPulseViewModel

    init(viewModel: MacPulseViewModel) {
        self.viewModel = viewModel
        super.init()
    }

    func showWindow() {
        if let existing = window {
            NSApp.setActivationPolicy(.regular)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            viewModel.isDesktopWindowOpen = true
            return
        }

        let rootView = DesktopDashboardView(viewModel: viewModel)
        let hosting = NSHostingController(rootView: rootView)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "MacPulse Desktop"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.backgroundColor = .clear
        win.minSize = NSSize(width: 960, height: 640)
        win.contentViewController = hosting
        win.center()
        win.isReleasedWhenClosed = false
        win.delegate = self

        self.window = win
        NSApp.setActivationPolicy(.regular)
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        viewModel.isDesktopWindowOpen = true
    }

    func windowWillClose(_ notification: Notification) {
        viewModel.isDesktopWindowOpen = false
        NSApp.setActivationPolicy(.accessory)
    }
}
