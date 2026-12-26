import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var viewModel: MacPulseViewModel?
    private var desktopWindowController: DesktopWindowController?
    private var notchHUDController: NotchHUDController?
    private var cancellables = Set<AnyCancellable>()
    private var contextMenu: NSMenu?
    private var lastMenuBarSignature: String = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let bundleID = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if !others.isEmpty {
                NSApp.terminate(nil)
                return
            }
        }

        let vm = MacPulseViewModel()
        self.viewModel = vm
        let desktopCtrl = DesktopWindowController(viewModel: vm)
        self.desktopWindowController = desktopCtrl

        let notchCtrl = NotchHUDController(
            viewModel: vm,
            onOpenDesktop: { [weak self] in
                self?.openDesktopFromMenu()
            },
            onOpenSmartClean: { [weak self] in
                self?.openSmartCleanFromHUD()
            },
            onOpenTelemetry: { [weak self] in
                self?.openTelemetryFromHUD()
            }
        )
        self.notchHUDController = notchCtrl
        vm.onNotchHUDSettingChanged = { [weak notchCtrl] in
            notchCtrl?.syncEnabledState()
        }
        vm.onOpenSmartCleanFromNotification = { [weak self] in
            self?.openSmartCleanFromHUD()
        }
        vm.onOpenStorageFromNotification = { [weak self] in
            guard let self, let viewModel = self.viewModel else { return }
            viewModel.desktopTab = .storage
            self.openDesktopFromMenu()
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = item
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.title = ""
            button.toolTip = "MacPulse: klik kiri buka ringkasan, klik kanan menu cepat"
            button.action = #selector(handleStatusItemClick(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.image = MenuBarStatusRenderer.makeStatusImage(
                items: [],
                overallHealth: .healthy,
                isAwakeActive: false,
                isFocusRunning: false,
                style: .iconOnly
            )
        }

        let contentView = PopoverView(viewModel: vm) { [weak self] in
            self?.openDesktopFromMenu()
        }
        let pop = NSPopover()
        pop.contentSize = NSSize(width: 440, height: 610)
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = NSHostingController(rootView: contentView)
        self.popover = pop

        contextMenu = buildContextMenu()

        vm.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.updateStatusItem()
                }
            }
            .store(in: &cancellables)

        vm.startMonitoring()

        if CommandLine.arguments.contains("--desktop") {
            desktopCtrl.showWindow()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        notchHUDController?.teardown()
        viewModel?.stopMonitoring()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let viewModel else { return }
        for url in urls {
            guard let action = DeepLinkRouter.parse(url) else { continue }
            viewModel.executeDeepLink(action)
            switch action {
            case .openOverview, .openSmartClean, .openStorage, .openSSDHealth, .openTelemetry, .openBattery, .runSpeedTest, .runNetworkDoctor, .checkUpdates, .openPrivacy, .runDiskBenchmark:
                openDesktopFromMenu()
            default:
                break
            }
        }
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Buka Menu Bar Ringkas", action: #selector(openPopoverFromMenu), keyEquivalent: "")
        menu.addItem(withTitle: "Buka Dashboard Desktop...", action: #selector(openDesktopFromMenu), keyEquivalent: "d")
        menu.addItem(withTitle: "Scan Semua Sekarang", action: #selector(triggerScanNow), keyEquivalent: "r")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Toggle Keep-Awake (1 Jam)", action: #selector(toggleAwakeOneHour), keyEquivalent: "a")
        menu.addItem(withTitle: "Toggle Notch Hover HUD", action: #selector(toggleNotchHUDFromMenu), keyEquivalent: "")
        menu.addItem(withTitle: "Buka Storage Settings...", action: #selector(openStorageSettingsFromMenu), keyEquivalent: "")
        menu.addItem(withTitle: "Buka Activity Monitor...", action: #selector(openActivityMonitorFromMenu), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Keluar MacPulse", action: #selector(quitApp), keyEquivalent: "q")

        for item in menu.items {
            item.target = self
        }
        return menu
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button, let viewModel else { return }

        let items = viewModel.menuBarMetricItems()
        let style = viewModel.settings.menuBarLayoutStyle
        let health = viewModel.overallHealth
        let sparkValues = viewModel.settings.menuBarShowSparkline ? viewModel.menuBarSparklineValues() : []
        let sparkTail = sparkValues.last.map { Int(round($0)) } ?? -1
        let isDark = MenuBarStatusRenderer.isDarkAppearance(button.effectiveAppearance)
        let signature = "\(style.rawValue)|\(health.rawValue)|\(viewModel.isAwakeActive)|\(viewModel.isFocusRunning)|\(isDark)|\(sparkValues.count):\(sparkTail)|\(items.map { "\($0.label):\($0.value):\($0.level.rawValue):\($0.isAccent)" }.joined(separator: ","))"
        guard signature != lastMenuBarSignature else { return }
        lastMenuBarSignature = signature

        button.title = ""
        button.imagePosition = .imageOnly
        button.image = MenuBarStatusRenderer.makeStatusImage(
            items: items,
            overallHealth: health,
            isAwakeActive: viewModel.isAwakeActive,
            isFocusRunning: viewModel.isFocusRunning,
            style: style,
            sparklineValues: sparkValues
        )
        let titleText = viewModel.formattedMenuBarTitle().trimmingCharacters(in: .whitespaces)
        button.setAccessibilityTitle(titleText.isEmpty ? "MacPulse" : "MacPulse \(titleText)")
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender)
            return
        }

        if event.type == .rightMouseUp {
            if let popover, popover.isShown {
                popover.performClose(sender)
            }
            statusItem?.menu = contextMenu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else {
            togglePopover(sender)
        }
    }

    private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button, let popover else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    @objc private func openPopoverFromMenu() {
        guard let button = statusItem?.button, let popover else { return }
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    @objc private func openDesktopFromMenu() {
        if let popover, popover.isShown {
            popover.performClose(nil)
        }
        desktopWindowController?.showWindow()
    }

    private func openSmartCleanFromHUD() {
        guard let viewModel else { return }
        viewModel.desktopTab = .cleaner
        viewModel.cleanerSubTab = .smartClean
        openDesktopFromMenu()
    }

    private func openTelemetryFromHUD() {
        guard let viewModel else { return }
        viewModel.desktopTab = .telemetry
        viewModel.refreshNetworkDetails()
        openDesktopFromMenu()
    }

    @objc private func toggleNotchHUDFromMenu() {
        viewModel?.toggleNotchHUD()
    }

    @objc private func triggerScanNow() {
        viewModel?.refreshAll(forceHistoryLog: true)
    }

    @objc private func toggleAwakeOneHour() {
        guard let viewModel else { return }
        if viewModel.isAwakeActive {
            viewModel.stopAwake(reason: "Keep-Awake dimatikan.")
        } else {
            viewModel.startAwake(durationMinutes: 60)
        }
    }

    @objc private func openStorageSettingsFromMenu() {
        viewModel?.openStorageSettings()
    }

    @objc private func openActivityMonitorFromMenu() {
        viewModel?.openActivityMonitor()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
