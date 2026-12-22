import AppKit
import SwiftUI

@MainActor
final class NotchHUDController {
    private unowned let viewModel: MacPulseViewModel
    private let onOpenDesktop: () -> Void
    private let onOpenSmartClean: () -> Void
    private let onOpenTelemetry: () -> Void

    private var panel: NSPanel?
    private var hostingController: NSHostingController<NotchHUDContainerView>?
    private var hoverTimer: Timer?
    private var state = NotchHUDState()

    private var isExpanded: Bool = false
    private var lastInsideTimestamp: Date?
    private var peekUntil: Date?

    private let compactCardSize = CGSize(width: 248, height: 32)
    private let expandedCardSize = CGSize(width: 504, height: 134)
    private let shadowPadX: CGFloat = 20
    private let shadowPadBottom: CGFloat = 24
    private let shadowPadTopFloating: CGFloat = 6

    init(
        viewModel: MacPulseViewModel,
        onOpenDesktop: @escaping () -> Void,
        onOpenSmartClean: @escaping () -> Void,
        onOpenTelemetry: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.onOpenDesktop = onOpenDesktop
        self.onOpenSmartClean = onOpenSmartClean
        self.onOpenTelemetry = onOpenTelemetry
        syncEnabledState()
    }

    static func computePanelFrame(
        screenFrame: CGRect,
        panelSize: CGSize,
        hasNotch: Bool
    ) -> CGRect {
        let originX = (screenFrame.midX - (panelSize.width / 2.0)).rounded()
        let topInset: CGFloat = hasNotch ? 0.0 : 6.0
        let originY = (screenFrame.maxY - panelSize.height - topInset).rounded()
        return CGRect(
            x: originX,
            y: originY,
            width: panelSize.width,
            height: panelSize.height
        )
    }

    func syncEnabledState() {
        if !viewModel.settings.notchHUDEnabled {
            hoverTimer?.invalidate()
            hoverTimer = nil
            panel?.orderOut(nil)
            return
        }

        ensurePanel()
        startHoverMonitoring()
        updatePresentation(animated: false)
    }

    func peekBriefly(seconds: TimeInterval = 5.0) {
        guard viewModel.settings.notchHUDEnabled else { return }
        peekUntil = Date().addingTimeInterval(seconds)
        if !isExpanded {
            isExpanded = true
            state.isExpanded = true
            updatePresentation(animated: true)
        }
    }

    func teardown() {
        hoverTimer?.invalidate()
        hoverTimer = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func ensurePanel() {
        if panel != nil { return }

        let root = NotchHUDContainerView(
            viewModel: viewModel,
            hudState: state,
            onOpenDesktop: onOpenDesktop,
            onOpenSmartClean: onOpenSmartClean,
            onOpenTelemetry: onOpenTelemetry
        )
        let hosting = NSHostingController(rootView: root)
        hosting.view.wantsLayer = true
        hosting.view.layer?.backgroundColor = NSColor.clear.cgColor
        hosting.view.layer?.isOpaque = false

        let p = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize(forExpanded: false, hasNotch: false)),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        // SwiftUI renders the unclipped rounded shadow inside transparent panel margins
        p.hasShadow = false
        p.ignoresMouseEvents = false
        p.hidesOnDeactivate = false
        p.contentViewController = hosting

        self.hostingController = hosting
        self.panel = p
    }

    private func panelSize(forExpanded expanded: Bool, hasNotch: Bool) -> CGSize {
        let card = expanded ? expandedCardSize : compactCardSize
        let extraTop: CGFloat = (expanded && hasNotch) ? 12 : 0
        let padTop: CGFloat = hasNotch ? 0 : shadowPadTopFloating
        return CGSize(
            width: card.width + (shadowPadX * 2),
            height: card.height + extraTop + padTop + shadowPadBottom
        )
    }

    private func startHoverMonitoring() {
        hoverTimer?.invalidate()
        hoverTimer = Timer.scheduledTimer(withTimeInterval: 0.14, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.evaluateMouseHover()
            }
        }
    }

    private func currentTargetScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(mouse) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    private func screenHasNotch(_ screen: NSScreen) -> Bool {
        if #available(macOS 12.0, *) {
            return screen.auxiliaryTopLeftArea != nil || screen.auxiliaryTopRightArea != nil
        }
        return false
    }

    private func evaluateMouseHover() {
        guard viewModel.settings.notchHUDEnabled, let screen = currentTargetScreen() else { return }

        let now = Date()
        let mouse = NSEvent.mouseLocation
        let hasNotch = screenHasNotch(screen)
        if state.isDockedToNotch != hasNotch {
            state.isDockedToNotch = hasNotch
        }

        // Top-center notch / top bezel trigger zone (250pt wide, 18pt tall)
        let triggerZone = CGRect(
            x: screen.frame.midX - 125,
            y: screen.frame.maxY - 16,
            width: 250,
            height: 18
        )

        let cardSize = isExpanded ? expandedCardSize : compactCardSize
        let cardFrame = Self.computePanelFrame(
            screenFrame: screen.frame,
            panelSize: cardSize,
            hasNotch: hasNotch
        )
        let safeHoverZone = cardFrame.insetBy(dx: -24, dy: -22)

        let isPeekActive = peekUntil.map { now < $0 } ?? false
        let insideTrigger = triggerZone.contains(mouse)
        let insidePanel = isExpanded ? safeHoverZone.contains(mouse) : insideTrigger

        if insideTrigger || insidePanel || isPeekActive {
            lastInsideTimestamp = now
            if !isExpanded {
                isExpanded = true
                state.isExpanded = true
                updatePresentation(animated: true)
            }
        } else if isExpanded {
            let elapsedSinceLeave = now.timeIntervalSince(lastInsideTimestamp ?? .distantPast)
            if elapsedSinceLeave >= 0.45 {
                isExpanded = false
                state.isExpanded = false
                peekUntil = nil
                updatePresentation(animated: true)
            }
        } else if viewModel.settings.notchHUDAlwaysCompact {
            updatePresentation(animated: false)
        }
    }

    private func updatePresentation(animated: Bool) {
        guard let panel, let screen = currentTargetScreen() else { return }
        let hasNotch = screenHasNotch(screen)
        if state.isDockedToNotch != hasNotch {
            state.isDockedToNotch = hasNotch
        }
        let alwaysCompact = viewModel.settings.notchHUDAlwaysCompact

        if !isExpanded && !alwaysCompact {
            if panel.isVisible {
                panel.orderOut(nil)
            }
            return
        }

        let targetSize = panelSize(forExpanded: isExpanded, hasNotch: hasNotch)
        let targetFrame = Self.computePanelFrame(
            screenFrame: screen.frame,
            panelSize: targetSize,
            hasNotch: hasNotch
        )

        if !panel.isVisible {
            panel.setFrame(targetFrame, display: true)
            panel.orderFrontRegardless()
        } else if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(targetFrame, display: true)
            }
        } else {
            panel.setFrame(targetFrame, display: true)
        }
    }
}

final class NotchHUDState: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isDockedToNotch: Bool = false
}

struct NotchHUDContainerView: View {
    @ObservedObject var viewModel: MacPulseViewModel
    @ObservedObject var hudState: NotchHUDState
    let onOpenDesktop: () -> Void
    let onOpenSmartClean: () -> Void
    let onOpenTelemetry: () -> Void

    var body: some View {
        let topPad: CGFloat = hudState.isDockedToNotch ? 0 : 6
        NotchHUDView(
            viewModel: viewModel,
            isExpanded: hudState.isExpanded,
            isDockedToNotch: hudState.isDockedToNotch,
            onOpenDesktop: onOpenDesktop,
            onOpenSmartClean: onOpenSmartClean,
            onOpenTelemetry: onOpenTelemetry
        )
        .padding(.top, topPad)
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }
}

struct HUDPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct NotchHUDView: View {
    @ObservedObject var viewModel: MacPulseViewModel
    let isExpanded: Bool
    var isDockedToNotch: Bool = false
    let onOpenDesktop: () -> Void
    let onOpenSmartClean: () -> Void
    var onOpenTelemetry: () -> Void = {}

    private let hudSurface = Color(red: 0.06, green: 0.07, blue: 0.095)
    private let hudCardFill = Color.white.opacity(0.085)
    private let hudCardBorder = Color.white.opacity(0.10)
    private let hudBorder = Color.white.opacity(0.18)

    private let hudGreen = Color(red: 0.26, green: 0.88, blue: 0.56)
    private let hudBlue = Color(red: 0.45, green: 0.74, blue: 1.0)
    private let hudCyan = Color(red: 0.46, green: 0.90, blue: 0.98)
    private let hudAmber = Color(red: 1.0, green: 0.74, blue: 0.30)

    static func formatLeakBadgeText(name: String, rateMBPerMinute: Double) -> String {
        var cleaned = name
        for suffix in [" (Renderer)", " (Plugin)", " (GPU)", " Helper"] {
            cleaned = cleaned.replacingOccurrences(of: suffix, with: "")
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if cleaned.count > 13 {
            cleaned = String(cleaned.prefix(12)) + "..."
        }
        let rateRounded = Int(max(1.0, rateMBPerMinute.rounded()))
        return "Leak: \(cleaned) +\(rateRounded) MB/m"
    }

    var body: some View {
        let shape = cardBackgroundShape
        Group {
            if isExpanded {
                expandedBody
            } else {
                compactBody
            }
        }
        .background(shape.fill(hudSurface.opacity(0.97)))
        .overlay(shape.strokeBorder(hudBorder, lineWidth: 1))
        .clipShape(shape)
        .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 7)
    }

    private var cardBackgroundShape: UnevenRoundedRectangle {
        let bottomR: CGFloat = isExpanded ? (isDockedToNotch ? 22 : 20) : 16
        let topR: CGFloat = isDockedToNotch ? 0 : bottomR
        return UnevenRoundedRectangle(
            topLeadingRadius: topR,
            bottomLeadingRadius: bottomR,
            bottomTrailingRadius: bottomR,
            topTrailingRadius: topR,
            style: .continuous
        )
    }

    private var compactBody: some View {
        let lvl = viewModel.overallHealth
        let ssdText = viewModel.diskSnapshot.map { ByteFormatting.formatGBCompact($0.rawFreeBytes) } ?? "-"
        let ramPct = viewModel.memorySnapshot.map { String(format: "%.0f%%", $0.usedPercent) } ?? "-"
        let cpuPct = viewModel.cpuSnapshot.map { String(format: "%.0f%%", $0.totalPercent) } ?? "-"

        return HStack(spacing: 8) {
            Circle()
                .fill(lvl.strokeColor)
                .frame(width: 7, height: 7)

            Text("RAM \(ramPct)")
                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                .foregroundColor(.white)

            Text("·")
                .foregroundColor(.white.opacity(0.42))

            Text("CPU \(cpuPct)")
                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                .foregroundColor(hudBlue)

            Text("·")
                .foregroundColor(.white.opacity(0.42))

            Text(ssdText)
                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                .foregroundColor(hudGreen)

            if viewModel.isAwakeActive {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 9.5))
                    .foregroundColor(hudBlue)
            }
        }
        .padding(.horizontal, 12)
        .frame(width: 248, height: 32)
    }

    private var expandedBody: some View {
        let lvl = viewModel.overallHealth
        let ssdText = viewModel.diskSnapshot.map { ByteFormatting.formatGBCompact($0.rawFreeBytes) } ?? "-"
        let ramText = viewModel.memorySnapshot.map { String(format: "%.0f%%", $0.usedPercent) } ?? "-"
        let cpuText = viewModel.cpuSnapshot.map { String(format: "%.0f%%", $0.totalPercent) } ?? "-"
        let netText = viewModel.networkSnapshot.map { ByteFormatting.formatBytesPerSec($0.downloadBytesPerSec) } ?? "0 B/s"

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                MacPulseBrandMark(size: 18)

                Text("MacPulse")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)

                HStack(spacing: 4) {
                    Image(systemName: viewModel.smartContextState.activeProfile.systemImage)
                        .font(.system(size: 9.5, weight: .semibold))
                    Text(viewModel.smartContextState.activeProfile.rawValue)
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundColor(hudBlue)
                .padding(.horizontal, 8)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(Color(red: 0.22, green: 0.46, blue: 0.90).opacity(0.32)))

                Spacer()

                if let batt = viewModel.batterySnapshot, batt.isAvailable {
                    HStack(spacing: 4) {
                        Image(systemName: batt.isCharging ? "bolt.fill" : "battery.75percent")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(batt.isCharging ? hudGreen : .white.opacity(0.85))
                        Text("\(batt.chargePercent)% · \(ByteFormatting.formatWatts(batt.watts))")
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(hudCardFill))
                }

                HStack(spacing: 4) {
                    Circle().fill(lvl.strokeColor).frame(width: 6, height: 6)
                    Text(lvl.label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(hudCardFill))
            }

            HStack(spacing: 7) {
                hudMetricTile(title: "SSD Bebas", value: ssdText, accent: hudGreen)
                hudMetricTile(
                    title: "RAM",
                    value: ramText,
                    accent: (viewModel.memorySnapshot?.usedPercent ?? 0) >= 85 ? hudAmber : .white
                )
                hudMetricTile(title: "CPU", value: cpuText, accent: hudBlue)
                hudMetricTile(title: "Down", value: netText, accent: hudCyan)
            }

            HStack(spacing: 7) {
                if let leak = viewModel.memoryLeakSuspects.first {
                    Button {
                        onOpenTelemetry()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(Self.formatLeakBadgeText(name: leak.name, rateMBPerMinute: leak.rateMBPerMinute))
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .lineLimit(1)
                        }
                        .foregroundColor(hudAmber)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color(red: 0.90, green: 0.52, blue: 0.12).opacity(0.24))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(hudAmber.opacity(0.32), lineWidth: 0.8)
                        )
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(HUDPillButtonStyle())
                }

                Spacer(minLength: 4)

                Button {
                    if viewModel.isAwakeActive {
                        viewModel.stopAwake(reason: "Keep-Awake dimatikan dari Notch HUD.")
                    } else {
                        viewModel.startAwake(durationMinutes: 60)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 10))
                        Text(viewModel.isAwakeActive ? "Stop Awake" : "Awake 1j")
                            .lineLimit(1)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(viewModel.isAwakeActive ? Color(red: 0.18, green: 0.46, blue: 0.92) : hudCardFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(hudCardBorder, lineWidth: 0.8)
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(HUDPillButtonStyle())

                Button {
                    onOpenSmartClean()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10))
                        Text("Smart Clean")
                            .lineLimit(1)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(hudCardFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(hudCardBorder, lineWidth: 0.8)
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(HUDPillButtonStyle())

                Button {
                    onOpenDesktop()
                } label: {
                    Text("Dashboard")
                        .lineLimit(1)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(MacPulseTheme.accentSolidFill)
                        )
                        .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(HUDPillButtonStyle())
            }
        }
        .padding(.top, isDockedToNotch ? 16 : 11)
        .padding(.horizontal, 14)
        .padding(.bottom, 11)
        .frame(width: 504, height: isDockedToNotch ? 146 : 134)
    }

    private func hudMetricTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(.white.opacity(0.68))
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(accent)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(hudCardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(hudCardBorder, lineWidth: 0.75)
        )
    }
}
