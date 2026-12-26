import SwiftUI
import AppKit

struct DesktopDashboardView: View {
    @ObservedObject var viewModel: MacPulseViewModel
    var isPreviewMode: Bool = false
    var previewDarkAppearance: Bool = true

    var body: some View {
        ZStack {
            AmbientAuroraBackdrop(healthLevel: viewModel.overallHealth)

            HStack(spacing: 0) {
                sidebarPane
                    .padding(.top, isPreviewMode ? 12 : 34)
                    .padding(.leading, 12)
                    .padding(.bottom, 12)
                detailPane
            }
            .frame(minWidth: 940, maxWidth: .infinity, minHeight: 620, maxHeight: .infinity)

            if let candidate = viewModel.pendingTrashCandidate {
                trashConfirmationOverlay(candidate: candidate)
            }

            if let batchCandidate = viewModel.pendingBatchTrash {
                batchTrashConfirmationOverlay(candidate: batchCandidate)
            }

            if let portCandidate = viewModel.pendingKillPort {
                killPortConfirmationOverlay(candidate: portCandidate)
            }

            if let simCandidate = viewModel.pendingDeleteSimulator {
                deleteSimulatorConfirmationOverlay(sim: simCandidate)
            }

            if viewModel.isCommandPaletteOpen {
                CommandPaletteOverlay(viewModel: viewModel)
            }

            if viewModel.isOnboardingPresented {
                OnboardingAuditOverlay(viewModel: viewModel)
            }

            if let toast = viewModel.statusMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(MacPulseTheme.healthy)
                        Text(toast)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(MacPulseTheme.textPrimary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .strokeBorder(MacPulseTheme.border, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 8, y: 3)
                    .padding(.bottom, 22)
                }
            }
        }
        .onExitCommand {
            if viewModel.isCommandPaletteOpen {
                viewModel.closeCommandPalette()
            } else if viewModel.isOnboardingPresented && !viewModel.isRunningHealthAudit {
                viewModel.completeOnboarding()
            } else if viewModel.pendingKillPort != nil {
                viewModel.cancelKillPort()
            } else if viewModel.pendingDeleteSimulator != nil {
                viewModel.cancelDeleteSimulator()
            } else if viewModel.pendingBatchTrash != nil {
                viewModel.cancelBatchMoveToTrash()
            } else if viewModel.pendingTrashCandidate != nil {
                viewModel.cancelMoveToTrash()
            }
        }
    }

    // MARK: - Grouped Precision Sidebar

    private var sidebarPane: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                MacPulseBrandMark(size: 36)

                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(spacing: 5) {
                        Text("MacPulse")
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("v6.0")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule().fill(MacPulseTheme.accentGradient)
                            )
                    }
                    Text("Pro Bento Suite")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                Spacer()
            }
            .padding(.top, 14)
            .padding(.horizontal, 14)

            VStack(alignment: .leading, spacing: 13) {
                ForEach(DesktopNavGroup.allCases) { group in
                    let groupTabs = DesktopTab.allCases.filter { $0.group == group }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(group.rawValue.uppercased())
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundColor(MacPulseTheme.textSecondary.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.bottom, 2)

                        ForEach(groupTabs) { tab in
                            sidebarRowButton(tab: tab)
                        }
                    }
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(viewModel.overallHealth.strokeColor)
                            .frame(width: 7.5, height: 7.5)
                            .shadow(color: viewModel.overallHealth.strokeColor.opacity(0.55), radius: 3.5)
                        Text("Skor \(viewModel.liveHealthScore)")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("· \(viewModel.overallHealth.label)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(viewModel.overallHealth.onSoftColor)
                        Spacer()
                        if let last = viewModel.lastLivePoll {
                            Text(last.formatted(date: .omitted, time: .shortened))
                                .font(.system(size: 9.5).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                    }

                    if viewModel.isAwakeActive {
                        HStack(spacing: 5) {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.system(size: 9.5))
                                .foregroundColor(MacPulseTheme.accent)
                            Text(viewModel.awakeRemainingSeconds != nil
                                 ? "Awake \(ByteFormatting.formatDuration(seconds: viewModel.awakeRemainingSeconds!))"
                                 : "Awake aktif")
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundColor(MacPulseTheme.accentOnSoft)
                            Spacer()
                            if viewModel.smartContextState.activeProfile != .normal {
                                Text(viewModel.smartContextState.activeProfile.rawValue)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                        }
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )

                Button {
                    viewModel.refreshAll(forceHistoryLog: true)
                    viewModel.scanListeningPorts()
                    viewModel.scanDockerStatus()
                } label: {
                    HStack(spacing: 6) {
                        if viewModel.isScanningFolders {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        Text("Refresh Semua")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .strokeBorder(MacPulseTheme.specularBorderGradient, lineWidth: 0.85)
                    )
                    .foregroundColor(MacPulseTheme.textPrimary)
                }
                .buttonStyle(InteractiveTileButtonStyle())
                .keyboardShortcut("r", modifiers: [.command])
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .frame(width: 248)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                .fill(MacPulseTheme.sidebar)
        )
        .overlay(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                .strokeBorder(MacPulseTheme.specularBorderGradient, lineWidth: 0.9)
        )
        .shadow(color: MacPulseTheme.cardShadow, radius: 14, x: 0, y: 6)
    }

    private func sidebarRowButton(tab: DesktopTab) -> some View {
        let isSelected = viewModel.desktopTab == tab
        let orbColor = MacPulseTheme.tabColor(for: tab)
        return Button {
            viewModel.desktopTab = tab
            handleDesktopTabAppear(tab)
        } label: {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? orbColor : orbColor.opacity(0.16))
                        .frame(width: 24, height: 24)
                    Image(systemName: tab.systemImage)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(isSelected ? .white : orbColor)
                }
                .shadow(color: isSelected ? orbColor.opacity(0.40) : Color.clear, radius: 4, y: 1)

                Text(tab.rawValue)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? MacPulseTheme.textPrimary : MacPulseTheme.textSecondary)
                    .lineLimit(1)

                Spacer(minLength: 3)

                sidebarBadge(for: tab, isSelected: isSelected)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5.5)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(isSelected ? MacPulseTheme.accentSoftFill : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .strokeBorder(isSelected ? orbColor.opacity(0.32) : Color.clear, lineWidth: 0.85)
            )
        }
        .buttonStyle(.plain)
        .keyboardShortcut(tab.shortcutDigit, modifiers: [.command])
    }

    @ViewBuilder
    private func sidebarBadge(for tab: DesktopTab, isSelected: Bool) -> some View {
        switch tab {
        case .cleaner:
            let reclaim = viewModel.totalReclaimableBytes
            if reclaim >= 500_000_000 {
                Text(ByteFormatting.formatGBCompact(reclaim))
                    .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                    .foregroundColor(MacPulseTheme.healthy)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(MacPulseTheme.healthySoftFill)
                    )
            }
        case .telemetry:
            let leakCount = viewModel.memoryLeakSuspects.count
            if leakCount > 0 {
                Text("\(leakCount) leak")
                    .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                    .foregroundColor(MacPulseTheme.warningOnSoft)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(MacPulseTheme.warningSoftFill)
                    )
            }
        case .developer:
            let devPorts = viewModel.listeningPorts.filter(\.isCommonDevPort).count
            if devPorts > 0 {
                Text("\(devPorts)")
                    .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                    .foregroundColor(isSelected ? MacPulseTheme.accentOnSoft : MacPulseTheme.textSecondary)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(isSelected ? MacPulseTheme.accentStroke.opacity(0.20) : MacPulseTheme.controlFill)
                    )
            }
        case .focus:
            if viewModel.isAwakeActive {
                Circle()
                    .fill(MacPulseTheme.accentStroke)
                    .frame(width: 6.5, height: 6.5)
                    .shadow(color: MacPulseTheme.accentStroke.opacity(0.55), radius: 3)
            }
        case .privacy:
            if viewModel.privacyStatus.isCameraActive || viewModel.privacyStatus.isMicrophoneActive {
                Text("LIVE")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(MacPulseTheme.criticalSolidFill))
            }
        default:
            EmptyView()
        }
    }

    private func handleDesktopTabAppear(_ tab: DesktopTab) {
        if isPreviewMode { return }
        switch tab {
        case .storage:
            if viewModel.explorerEntries.isEmpty {
                viewModel.scanExplorer(at: viewModel.explorerCurrentPath)
            }
        case .telemetry:
            if viewModel.wifiHealth == nil { viewModel.refreshNetworkDetails() }
        case .cleaner:
            if viewModel.systemJunkGroups.isEmpty { viewModel.scanSystemJunk() }
            if viewModel.browserProfiles.isEmpty { viewModel.scanBrowsers() }
            if viewModel.devCleanupItems.isEmpty { viewModel.scanSmartDevCleanup() }
            if viewModel.installedApps.isEmpty { viewModel.scanInstalledApps() }
            if viewModel.orphanItems.isEmpty { viewModel.scanOrphans() }
        case .developer:
            if viewModel.listeningPorts.isEmpty { viewModel.scanListeningPorts() }
            if viewModel.dockerStatus == nil { viewModel.scanDockerStatus() }
            if viewModel.simulatorsSnapshot == nil { viewModel.scanXcodeSimulators() }
        case .startupAgents:
            if viewModel.launchAgents.isEmpty { viewModel.scanLaunchAgents() }
        case .privacy:
            viewModel.refreshIncidentTimeline()
        case .battery:
            if viewModel.bluetoothPeripherals.isEmpty { viewModel.refreshBluetoothPeripherals() }
            if viewModel.hardwarePorts == nil { viewModel.refreshHardwarePorts() }
        default:
            break
        }
    }

    // MARK: - Detail Header

    private var detailPane: some View {
        VStack(spacing: 0) {
            detailHeader

            Group {
                switch viewModel.desktopTab {
                case .overview:
                    desktopOverviewTab
                case .storage:
                    desktopStorageTab
                case .telemetry:
                    desktopTelemetryTab
                case .battery:
                    desktopBatteryTab
                case .cleaner:
                    CleanerView(viewModel: viewModel)
                case .developer:
                    desktopDeveloperTab
                case .focus:
                    desktopFocusTab
                case .startupAgents:
                    StartupAgentsView(viewModel: viewModel)
                case .privacy:
                    desktopPrivacyTab
                case .settings:
                    desktopSettingsTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var detailHeader: some View {
        HStack(spacing: 8) {
            Text(viewModel.desktopTab.rawValue)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(MacPulseTheme.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 6)

            Button {
                viewModel.openCommandPalette()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    Text("Cari fitur atau aksi...")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("⌘K")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.accentOnSoft)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(MacPulseTheme.accentSoftFill)
                        )
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 9)
                .frame(minWidth: 132, idealWidth: 184, maxWidth: 210)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .strokeBorder(MacPulseTheme.border, lineWidth: 0.8)
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())
            .keyboardShortcut("k", modifiers: [.command])
            .accessibilityLabel("Buka Command Palette")

            if let cpu = viewModel.cpuSnapshot {
                headerBadge(label: "CPU", value: String(format: "%.0f%%", cpu.totalPercent), color: MacPulseTheme.accentStroke) {
                    viewModel.desktopTab = .telemetry
                }
            }
            if let mem = viewModel.memorySnapshot {
                headerBadge(label: "RAM", value: String(format: "%.0f%%", mem.usedPercent), color: mem.healthLevel(settings: viewModel.settings).strokeColor) {
                    viewModel.desktopTab = .telemetry
                }
            }
            if let disk = viewModel.diskSnapshot {
                headerBadge(label: "SSD Bebas", value: ByteFormatting.format(disk.rawFreeBytes), color: disk.healthLevel(settings: viewModel.settings).strokeColor) {
                    viewModel.desktopTab = .storage
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, isPreviewMode ? 15 : 18)
        .padding(.bottom, 12)
    }

    private func headerBadge(label: String, value: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .shadow(color: color.opacity(0.45), radius: 2.5)
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundColor(MacPulseTheme.textPrimary)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 9)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .strokeBorder(MacPulseTheme.specularBorderGradient, lineWidth: 0.8)
            )
        }
        .buttonStyle(InteractiveTileButtonStyle())
    }

    // MARK: - 1. Ringkasan Prioritas (Asymmetric Hero + Vitals)

    private var desktopOverviewTab: some View {
        GeometryReader { geo in
            let availW = geo.size.width
            let isWideOverview = availW >= 820
            let isFourColDock = availW >= 840
            let isSideBySideCharts = availW >= 640
            let vitalsWidth = min(352, max(308, availW * 0.39))

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !viewModel.activeAnomalies.isEmpty {
                        VStack(spacing: 7) {
                            ForEach(viewModel.activeAnomalies) { anomaly in
                                HStack(spacing: 10) {
                                    Image(systemName: anomaly.severity == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(anomaly.severity.onSoftColor)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(anomaly.title)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(MacPulseTheme.textPrimary)
                                        Text(anomaly.detail)
                                            .font(.system(size: 10.5))
                                            .foregroundColor(MacPulseTheme.textSecondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                    Button(anomaly.actionLabel) {
                                        viewModel.desktopTab = anomaly.targetTab
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)

                                    Button {
                                        viewModel.dismissAnomaly(id: anomaly.id)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(MacPulseTheme.textSecondary)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Tutup peringatan \(anomaly.title)")
                                }
                                .padding(11)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                                        .fill(anomaly.severity.softFill)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                                        .strokeBorder(anomaly.severity.strokeColor.opacity(0.28), lineWidth: 0.8)
                                )
                            }
                        }
                    }

                    if isWideOverview {
                        HStack(alignment: .top, spacing: 14) {
                            bentoHealthHeroCard
                                .frame(maxWidth: .infinity)

                            bentoVitalsGrid(columns: 2)
                                .frame(width: vitalsWidth)
                        }
                    } else {
                        VStack(spacing: 12) {
                            bentoHealthHeroCard
                                .frame(maxWidth: .infinity)

                            bentoVitalsGrid(columns: 4)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    controlCenterQuickDock(fourColumns: isFourColDock)

                    if isSideBySideCharts {
                        HStack(spacing: 12) {
                            overviewCPUChart
                            overviewNetworkChart
                        }
                    } else {
                        VStack(spacing: 12) {
                            overviewCPUChart
                            overviewNetworkChart
                        }
                    }

                    if isSideBySideCharts {
                        HStack(alignment: .top, spacing: 12) {
                            overviewTopFoldersCard
                            overviewTopProcessesCard
                        }
                    } else {
                        VStack(spacing: 12) {
                            overviewTopFoldersCard
                            overviewTopProcessesCard
                        }
                    }
                }
                .padding(18)
            }
        }
    }

    private var overviewCPUChart: some View {
        MultiSeriesLiveChart(
            title: "CPU & RAM",
            primaryPoints: viewModel.cpuHistory,
            primaryLabel: "CPU",
            primaryColor: MacPulseTheme.accentStroke,
            secondaryPoints: viewModel.ramHistory,
            secondaryLabel: "RAM",
            secondaryColor: MacPulseTheme.healthyStroke,
            fixedMinY: 0,
            fixedMaxY: 100,
            valueFormatter: { String(format: "%.0f%%", $0) },
            chartHeight: 122
        )
    }

    private var overviewNetworkChart: some View {
        MultiSeriesLiveChart(
            title: "Jaringan",
            primaryPoints: viewModel.netDownHistory,
            primaryLabel: "Down",
            primaryColor: MacPulseTheme.accentStroke,
            secondaryPoints: viewModel.netUpHistory,
            secondaryLabel: "Up",
            secondaryColor: MacPulseTheme.secondarySeries,
            fixedMinY: 0,
            fixedMaxY: nil,
            valueFormatter: { ByteFormatting.formatBytesPerSec($0) },
            chartHeight: 122
        )
    }

    private var overviewTopFoldersCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Folder Terbesar di Mac")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                Button("Jelajahi") { viewModel.desktopTab = .storage }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(MacPulseTheme.accent)
            }
            if viewModel.folders.isEmpty {
                Text("Memindai folder...")
                    .font(.caption)
                    .foregroundColor(MacPulseTheme.textSecondary)
            } else {
                let topFolders = Array(viewModel.folders.prefix(4))
                let maxFolderBytes = max(1, topFolders.map(\.sizeBytes).max() ?? 1)
                VStack(spacing: 0) {
                    ForEach(Array(topFolders.enumerated()), id: \.element.id) { idx, item in
                        let ratio = min(1.0, max(0.04, Double(item.sizeBytes) / Double(maxFolderBytes)))
                        VStack(spacing: 5) {
                            HStack(spacing: 8) {
                                Image(systemName: item.category.systemImage)
                                    .foregroundColor(item.category.tintColor)
                                    .frame(width: 18)
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(ByteFormatting.format(item.sizeBytes))
                                    .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Button {
                                    viewModel.revealInFinder(path: item.path)
                                } label: {
                                    Image(systemName: "arrow.up.forward.square")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Buka \(item.name) di Finder")
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(MacPulseTheme.gaugeTrack)
                                    Capsule()
                                        .fill(item.category.tintColor.opacity(0.85))
                                        .frame(width: geo.size.width * ratio)
                                }
                            }
                            .frame(height: 3)
                        }
                        .padding(.vertical, 5.5)
                        if idx < topFolders.count - 1 {
                            Divider().opacity(0.45)
                        }
                    }
                }
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private var overviewTopProcessesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Proses Terboros RAM")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                Button("Kelola") { viewModel.desktopTab = .telemetry }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(MacPulseTheme.accent)
            }
            if viewModel.topProcesses.isEmpty {
                Text("Tidak ada proses terdeteksi.")
                    .font(.caption)
                    .foregroundColor(MacPulseTheme.textSecondary)
            } else {
                let topProcs = Array(viewModel.topProcesses.prefix(4))
                let maxProcBytes = max(1, topProcs.map(\.memoryBytes).max() ?? 1)
                VStack(spacing: 0) {
                    ForEach(Array(topProcs.enumerated()), id: \.element.id) { idx, proc in
                        let ratio = min(1.0, max(0.04, Double(proc.memoryBytes) / Double(maxProcBytes)))
                        VStack(spacing: 5) {
                            HStack(spacing: 8) {
                                desktopProcessIcon(proc: proc, size: 18)
                                Text(proc.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(String(format: "%.1f%% CPU", proc.cpuPercent))
                                    .font(.system(size: 10.5).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Text(ByteFormatting.format(proc.memoryBytes))
                                    .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(MacPulseTheme.gaugeTrack)
                                    Capsule()
                                        .fill(proc.isUserApp ? MacPulseTheme.accentStroke : MacPulseTheme.secondarySeries)
                                        .frame(width: geo.size.width * ratio)
                                }
                            }
                            .frame(height: 3)
                        }
                        .padding(.vertical, 5.5)
                        if idx < topProcs.count - 1 {
                            Divider().opacity(0.45)
                        }
                    }
                }
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private var bentoHealthHeroCard: some View {
        let lvl = viewModel.overallHealth
        let score = viewModel.liveHealthScore
        let arcPrimary = lvl == .healthy ? MacPulseTheme.healthyStroke : (lvl == .warning ? MacPulseTheme.warningStroke : MacPulseTheme.criticalStroke)
        let arcSecondary = lvl == .healthy ? MacPulseTheme.accentStroke : (lvl == .warning ? MacPulseTheme.criticalStroke : Color(red: 0.96, green: 0.45, blue: 0.30))
        let reclaim = viewModel.totalReclaimableBytes

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("Kesehatan Sistem")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                if let cpu = viewModel.cpuSnapshot, let mem = viewModel.memorySnapshot {
                    Text("\(cpu.coreCount) Core · \(ByteFormatting.formatGBCompact(mem.totalBytes)) RAM")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(MacPulseTheme.controlFill))
                }

                Spacer(minLength: 6)

                statusBadge(label: lvl.label, level: lvl)
                    .fixedSize(horizontal: true, vertical: false)
            }

            HStack(spacing: 18) {
                ArcScoreGauge(
                    size: 132,
                    lineWidth: 11,
                    progress: Double(score) / 100.0,
                    accentColor: arcPrimary,
                    secondaryColor: arcSecondary,
                    centerText: "\(score)",
                    subtitle: "SKOR MAC",
                    centerFontSize: 34
                )

                VStack(alignment: .leading, spacing: 7) {
                    Text(viewModel.liveHealthSummaryText)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    if let disk = viewModel.diskSnapshot, let mem = viewModel.memorySnapshot {
                        Text("Sisa SSD \(ByteFormatting.format(disk.rawFreeBytes)) · RAM \(String(format: "%.0f%%", mem.usedPercent)) · Swap \(ByteFormatting.formatGBCompact(mem.swapUsedBytes))")
                            .font(.system(size: 11.5).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(2)
                    }

                    HStack(spacing: 8) {
                        Button {
                            viewModel.desktopTab = .cleaner
                            viewModel.cleanerSubTab = .smartClean
                            viewModel.scanSystemJunk()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 11, weight: .bold))
                                Text(reclaim >= 100_000_000 ? "Smart Clean · \(ByteFormatting.formatGBCompact(reclaim))" : "Smart Clean")
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .font(.system(size: 11.5, weight: .bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(MacPulseTheme.accentGradient)
                            )
                            .foregroundColor(.white)
                            .shadow(color: Color(red: 0.31, green: 0.28, blue: 0.90).opacity(0.36), radius: 7, y: 3)
                        }
                        .buttonStyle(InteractiveTileButtonStyle())

                        Button {
                            viewModel.desktopTab = .storage
                        } label: {
                            Text("Storage")
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .font(.system(size: 11.5, weight: .semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                        .fill(MacPulseTheme.controlFill)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                        .strokeBorder(MacPulseTheme.border, lineWidth: 0.85)
                                )
                                .foregroundColor(MacPulseTheme.textPrimary)
                        }
                        .buttonStyle(InteractiveTileButtonStyle())
                    }
                    .padding(.top, 2)
                }
            }

            if let disk = viewModel.diskSnapshot {
                CategoryStorageBar(snapshot: disk, folders: viewModel.folders)
            }
        }
        .mpHeroCard(tint: arcPrimary, padding: 17, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func bentoVitalsGrid(columns: Int) -> some View {
        let disk = viewModel.diskSnapshot
        let mem = viewModel.memorySnapshot
        let cpu = viewModel.cpuSnapshot
        let batt = viewModel.batterySnapshot

        let diskLvl = disk?.healthLevel(settings: viewModel.settings) ?? .healthy
        let memLvl = mem?.healthLevel(settings: viewModel.settings) ?? .healthy
        let therm = mem?.thermal ?? .nominal
        let battLvl = batt?.healthLevel(settings: viewModel.settings) ?? .healthy
        let gridCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: max(1, columns))

        return LazyVGrid(columns: gridCols, spacing: 10) {
            bentoVitalTile(
                title: "SSD Bebas",
                bigValue: disk.map { ByteFormatting.formatGBCompact($0.rawFreeBytes) } ?? "-",
                subtitle: disk.map { String(format: "%.0f%% terpakai", $0.usedPercent) } ?? "-",
                icon: "internaldrive.fill",
                color: diskLvl.strokeColor,
                barRatio: (disk?.usedPercent ?? 0) / 100.0,
                sparkline: nil
            ) { viewModel.desktopTab = .storage }

            bentoVitalTile(
                title: "Memori RAM",
                bigValue: mem.map { String(format: "%.0f%%", $0.usedPercent) } ?? "-",
                subtitle: "Swap \(ByteFormatting.formatGBCompact(mem?.swapUsedBytes ?? 0))",
                icon: "memorychip.fill",
                color: memLvl.strokeColor,
                barRatio: nil,
                sparkline: viewModel.ramHistory
            ) { viewModel.desktopTab = .telemetry }

            bentoVitalTile(
                title: "Prosesor",
                bigValue: cpu.map { String(format: "%.0f%%", $0.totalPercent) } ?? "-",
                subtitle: "\(cpu?.coreCount ?? 0) Core · \(therm.label)",
                icon: "cpu.fill",
                color: therm == .nominal ? MacPulseTheme.accentStroke : MacPulseTheme.warningStroke,
                barRatio: nil,
                sparkline: viewModel.cpuHistory
            ) { viewModel.desktopTab = .telemetry }

            bentoVitalTile(
                title: "Baterai",
                bigValue: batt?.isAvailable == true ? "\(batt!.chargePercent)%" : "AC",
                subtitle: batt?.isAvailable == true ? ByteFormatting.formatWatts(batt!.watts) : "Adaptor",
                icon: batt?.isCharging == true ? "bolt.batteryblock.fill" : "battery.75percent",
                color: battLvl.strokeColor,
                barRatio: batt?.isAvailable == true ? Double(batt!.chargePercent) / 100.0 : 1.0,
                sparkline: nil
            ) { viewModel.desktopTab = .battery }
        }
    }

    private func bentoVitalTile(
        title: String,
        bigValue: String,
        subtitle: String,
        icon: String,
        color: Color,
        barRatio: Double?,
        sparkline: [TelemetryPoint]?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(color.opacity(0.18))
                            .frame(width: 28, height: 28)
                        Image(systemName: icon)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(color)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textSecondary.opacity(0.6))
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(bigValue)
                        .font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                    Text(title)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                if let spark = sparkline {
                    InlineSparkline(points: spark, color: color, width: nil, height: 18)
                } else if let ratio = barRatio {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(MacPulseTheme.gaugeTrack)
                            Capsule()
                                .fill(color)
                                .frame(width: max(4, geo.size.width * min(1.0, max(0.0, ratio))))
                        }
                    }
                    .frame(height: 5)
                }

                Text(subtitle)
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 109, alignment: .leading)
            .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
        }
        .buttonStyle(InteractiveTileButtonStyle())
    }

    private func controlCenterQuickDock(fourColumns: Bool) -> some View {
        let reclaim = viewModel.totalReclaimableBytes
        let leakCount = viewModel.memoryLeakSuspects.count
        let speedText = viewModel.latestSpeedTest.map { String(format: "%.0f Mbps · %d RPM", $0.downloadMbps, $0.responsivenessRPM) } ?? "Uji networkQuality"
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: fourColumns ? 4 : 2)

        return LazyVGrid(columns: cols, spacing: 10) {
            Button {
                if viewModel.isAwakeActive {
                    viewModel.stopAwake(reason: "Keep-Awake dimatikan.")
                } else {
                    viewModel.startAwake(durationMinutes: 60)
                }
            } label: {
                quickDockTile(
                    icon: viewModel.isAwakeActive ? "cup.and.saucer.fill" : "moon.zzz.fill",
                    title: viewModel.isAwakeActive ? "Awake Aktif" : "Keep-Awake",
                    subtitle: viewModel.isAwakeActive
                        ? (viewModel.awakeRemainingSeconds != nil ? "Sisa \(ByteFormatting.formatDuration(seconds: viewModel.awakeRemainingSeconds!))" : "Aktif tanpa batas")
                        : "Aktifkan 1 Jam",
                    tint: MacPulseTheme.accentStroke,
                    isHighlighted: viewModel.isAwakeActive
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())

            Button {
                viewModel.desktopTab = .cleaner
                viewModel.cleanerSubTab = .smartClean
                viewModel.scanSystemJunk()
            } label: {
                quickDockTile(
                    icon: "sparkles",
                    title: "Smart Clean",
                    subtitle: reclaim > 0 ? "\(ByteFormatting.formatGBCompact(reclaim)) siap dirapikan" : "Pindai sampah aman",
                    tint: MacPulseTheme.tabColor(for: .cleaner),
                    isHighlighted: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())

            Button {
                viewModel.desktopTab = .telemetry
                viewModel.refreshNetworkDetails()
            } label: {
                quickDockTile(
                    icon: "speedometer",
                    title: "Speed Test",
                    subtitle: speedText,
                    tint: MacPulseTheme.tabColor(for: .storage),
                    isHighlighted: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())

            Button {
                viewModel.desktopTab = leakCount > 0 ? .telemetry : .focus
            } label: {
                quickDockTile(
                    icon: leakCount > 0 ? "waveform.path.ecg" : viewModel.smartContextState.activeProfile.systemImage,
                    title: leakCount > 0 ? "\(leakCount) Leak RAM" : "Profil \(viewModel.smartContextState.activeProfile.rawValue)",
                    subtitle: leakCount > 0 ? "Cek Memory Watchdog" : "Otomatis menyesuaikan",
                    tint: leakCount > 0 ? MacPulseTheme.warningStroke : MacPulseTheme.tabColor(for: .overview),
                    isHighlighted: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())
        }
    }

    private func quickDockTile(
        icon: String,
        title: String,
        subtitle: String,
        tint: Color,
        isHighlighted: Bool
    ) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(isHighlighted ? Color.white.opacity(0.22) : tint.opacity(0.18))
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(isHighlighted ? .white : tint)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(isHighlighted ? .white : MacPulseTheme.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundColor(isHighlighted ? Color.white.opacity(0.84) : MacPulseTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                .fill(isHighlighted ? AnyShapeStyle(MacPulseTheme.accentGradient) : AnyShapeStyle(MacPulseTheme.card))
        )
        .overlay(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                .strokeBorder(
                    isHighlighted ? AnyShapeStyle(Color.white.opacity(0.26)) : AnyShapeStyle(MacPulseTheme.specularBorderGradient),
                    lineWidth: 0.85
                )
        )
        .shadow(
            color: isHighlighted ? Color(red: 0.31, green: 0.28, blue: 0.90).opacity(0.32) : MacPulseTheme.cardShadow,
            radius: isHighlighted ? 10 : 6,
            y: isHighlighted ? 4 : 2
        )
    }

    private var primaryPriorityHeroCard: some View {
        let disk = viewModel.diskSnapshot
        let diskLevel = disk?.healthLevel(settings: viewModel.settings) ?? .healthy
        let mem = viewModel.memorySnapshot
        let memLevel = mem?.healthLevel(settings: viewModel.settings) ?? .healthy
        let batt = viewModel.batterySnapshot

        let showMemoryFocus = (diskLevel == .healthy && memLevel != .healthy)
        let showBatteryFocus = (diskLevel == .healthy && memLevel == .healthy && batt?.isAvailable == true && batt?.healthLevel(settings: viewModel.settings) != .healthy)

        let heroTint: Color = {
            if showMemoryFocus { return memLevel.strokeColor }
            if showBatteryFocus, let batt { return batt.healthLevel(settings: viewModel.settings).strokeColor }
            return diskLevel.strokeColor
        }()

        return Group {
            if showMemoryFocus, let mem {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Tekanan Memori RAM")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Spacer()
                        statusBadge(label: memLevel.label, level: memLevel)
                    }

                    HStack(spacing: 18) {
                        CircularMetricGauge(
                            size: 94,
                            lineWidth: 8.5,
                            progress: mem.usedPercent / 100.0,
                            accentColor: memLevel.strokeColor,
                            centerText: String(format: "%.0f%%", mem.usedPercent),
                            subtitle: "RAM",
                            centerFontSize: 20
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(ByteFormatting.format(mem.usedBytes)) / \(ByteFormatting.formatGBCompact(mem.totalBytes))")
                                .font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text("Swap SSD aktif sebesar \(ByteFormatting.format(mem.swapUsedBytes)).")
                                .font(.system(size: 11.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                            Button {
                                viewModel.desktopTab = .telemetry
                            } label: {
                                HStack(spacing: 6) {
                                    Text("Kelola Proses RAM")
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .font(.system(size: 11.5, weight: .semibold))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                        .fill(MacPulseTheme.accentGradient)
                                )
                                .foregroundColor(.white)
                                .shadow(color: Color(red: 0.05, green: 0.45, blue: 0.90).opacity(0.28), radius: 5, y: 2)
                            }
                            .buttonStyle(InteractiveTileButtonStyle())
                        }
                    }

                    MemoryBreakdownBar(snapshot: mem)
                }
            } else if showBatteryFocus, let batt {
                let bLvl = batt.healthLevel(settings: viewModel.settings)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Pengingat Baterai")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Spacer()
                        statusBadge(label: bLvl.label, level: bLvl)
                    }
                    HStack(spacing: 18) {
                        CircularMetricGauge(
                            size: 94,
                            lineWidth: 8.5,
                            progress: Double(batt.chargePercent) / 100.0,
                            accentColor: bLvl.strokeColor,
                            centerText: "\(batt.chargePercent)%",
                            subtitle: batt.isCharging ? "CAS" : "BATERAI",
                            centerFontSize: 20
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            Text(batt.statusText)
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text(batt.isPluggedIn
                                 ? "Baterai sudah mencapai \(batt.chargePercent)%. Cabut charger untuk menjaga umur sel."
                                 : "Sisa daya \(batt.chargePercent)%. Segera hubungkan charger.")
                                .font(.system(size: 11.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                            Button {
                                viewModel.desktopTab = .battery
                            } label: {
                                HStack(spacing: 6) {
                                    Text("Buka Analitik Baterai")
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .font(.system(size: 11.5, weight: .semibold))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                        .fill(MacPulseTheme.accentGradient)
                                )
                                .foregroundColor(.white)
                                .shadow(color: Color(red: 0.05, green: 0.45, blue: 0.90).opacity(0.28), radius: 5, y: 2)
                            }
                            .buttonStyle(InteractiveTileButtonStyle())
                        }
                    }
                }
            } else if let disk {
                let purgeRatio = disk.totalBytes > 0 ? Double(disk.purgeableBytes) / Double(disk.totalBytes) : 0
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Kapasitas SSD")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Spacer()
                        statusBadge(label: diskLevel.label, level: diskLevel)
                    }

                    HStack(spacing: 18) {
                        CircularMetricGauge(
                            size: 94,
                            lineWidth: 8.5,
                            progress: disk.usedPercent / 100.0,
                            secondaryRatio: purgeRatio,
                            accentColor: diskLevel.strokeColor,
                            centerText: String(format: "%.0f%%", disk.usedPercent),
                            subtitle: "SSD",
                            centerFontSize: 20
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Sisa Nyata \(ByteFormatting.format(disk.rawFreeBytes))")
                                .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text("Dari \(ByteFormatting.format(disk.totalBytes)) · \(disk.apfsSnapshotCount) Snapshots")
                                .font(.system(size: 11.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                            HStack(spacing: 8) {
                                Button {
                                    viewModel.desktopTab = .storage
                                } label: {
                                    HStack(spacing: 6) {
                                        Text("Buka Storage Explorer")
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: 10, weight: .bold))
                                    }
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                            .fill(MacPulseTheme.accentGradient)
                                    )
                                    .foregroundColor(.white)
                                    .shadow(color: Color(red: 0.05, green: 0.45, blue: 0.90).opacity(0.28), radius: 5, y: 2)
                                }
                                .buttonStyle(InteractiveTileButtonStyle())

                                Button {
                                    viewModel.desktopTab = .cleaner
                                    viewModel.cleanerSubTab = .smartClean
                                    viewModel.scanSystemJunk()
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 10.5, weight: .semibold))
                                        Text("Smart Clean")
                                    }
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                            .fill(MacPulseTheme.controlFill)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                            .strokeBorder(MacPulseTheme.border, lineWidth: 0.85)
                                    )
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                }
                                .buttonStyle(InteractiveTileButtonStyle())
                            }
                        }
                    }

                    CategoryStorageBar(snapshot: disk, folders: viewModel.folders)
                }
            } else {
                ProgressView("Memuat kapasitas SSD...")
                    .frame(maxWidth: .infinity, minHeight: 160)
            }
        }
        .mpHeroCard(tint: heroTint, padding: 16, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func vitalSummaryRow(
        title: String,
        metric: String,
        detail: String,
        icon: String,
        statusColor: Color,
        statusSoftFill: Color,
        sparklinePoints: [TelemetryPoint] = [],
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(statusSoftFill)
                        .frame(width: 34, height: 34)
                    Image(systemName: icon)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(statusColor)
                }
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(title)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    Text(metric)
                        .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                    Text(detail)
                        .font(.system(size: 10))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                InlineSparkline(points: sparklinePoints, color: statusColor, width: 52, height: 22)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textSecondary.opacity(0.55))
            }
            .mpCard(padding: 11, cornerRadius: MacPulseTheme.Radius.card)
        }
        .buttonStyle(InteractiveTileButtonStyle())
        .accessibilityLabel("Buka \(title)")
    }

    private func statusBadge(label: String, level: HealthLevel) -> some View {
        HStack(spacing: 4) {
            Image(systemName: level == .healthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 10, weight: .semibold))
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                .fill(level.softFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                .strokeBorder(level.strokeColor.opacity(0.22), lineWidth: 0.6)
        )
        .foregroundColor(level.onSoftColor)
    }

    // MARK: - 2. Storage Explorer

    private var desktopStorageTab: some View {
        VStack(spacing: 0) {
            if let snap = viewModel.diskSnapshot {
                HStack(spacing: 16) {
                    let lvl = snap.healthLevel(settings: viewModel.settings)
                    let purgeRatio = snap.totalBytes > 0 ? Double(snap.purgeableBytes) / Double(snap.totalBytes) : 0
                    CircularMetricGauge(
                        size: 68,
                        lineWidth: 7,
                        progress: snap.usedPercent / 100.0,
                        secondaryRatio: purgeRatio,
                        accentColor: lvl.strokeColor,
                        centerText: String(format: "%.0f%%", snap.usedPercent),
                        subtitle: "SSD",
                        centerFontSize: 15
                    )
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Sisa Nyata: \(ByteFormatting.format(snap.rawFreeBytes)) dari \(ByteFormatting.format(snap.totalBytes))")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Spacer()
                            Text("Purgeable: \(ByteFormatting.format(snap.purgeableBytes)) · APFS Snapshots: \(snap.apfsSnapshotCount)")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        CategoryStorageBar(snapshot: snap, folders: viewModel.folders)
                    }
                }
                .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 10)
            }

            HStack(spacing: 4) {
                ForEach(DesktopStorageSubTab.allCases) { sub in
                    let active = viewModel.desktopStorageSubTab == sub
                    Button {
                        viewModel.desktopStorageSubTab = sub
                        if !isPreviewMode {
                            if sub == .largeFiles && viewModel.largeFiles.isEmpty { viewModel.scanLargeFiles() }
                            if sub == .devArtifacts && viewModel.devArtifacts.isEmpty { viewModel.scanDevArtifacts() }
                            if sub == .smartHealth && viewModel.ssdHealth == nil { viewModel.refreshSSDHealth() }
                        }
                    } label: {
                        Text(sub.rawValue)
                            .font(.system(size: 12, weight: active ? .semibold : .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(active ? MacPulseTheme.card : Color.clear)
                            )
                            .foregroundColor(active ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.controlFill)
            )
            .padding(.horizontal, 18)
            .padding(.bottom, 10)

            Group {
                switch viewModel.desktopStorageSubTab {
                case .explorer:
                    explorerSubView
                case .largeFiles:
                    largeFilesSubView
                case .devArtifacts:
                    devArtifactsSubView
                case .history:
                    desktopStorageHistorySubView
                case .smartHealth:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            SSDHealthCard(viewModel: viewModel)
                            SSDSpeedBenchmarkCard(viewModel: viewModel)
                        }
                        .padding(18)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var explorerSubView: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    viewModel.navigateExplorerUp()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("Kembali ke folder induk")

                Text(abbreviatedPath(viewModel.explorerCurrentPath))
                    .font(.system(size: 12, design: .monospaced).weight(.medium))
                    .foregroundColor(MacPulseTheme.textPrimary)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.controlFill)
                    )

                Spacer()

                HStack(spacing: 2) {
                    ForEach(ExplorerViewMode.allCases) { mode in
                        let active = viewModel.explorerViewMode == mode
                        Button {
                            viewModel.explorerViewMode = mode
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: mode == .treemap ? "square.grid.3x2.fill" : "list.bullet")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(mode.rawValue)
                                    .font(.system(size: 11, weight: active ? .semibold : .medium))
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(active ? MacPulseTheme.card : Color.clear)
                            )
                            .foregroundColor(active ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )

                Button("Buka di Finder") {
                    viewModel.revealInFinder(path: viewModel.explorerCurrentPath)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.scanExplorer(at: viewModel.explorerCurrentPath)
                } label: {
                    if viewModel.isScanningExplorer {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Pindai Folder", systemImage: "arrow.clockwise")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
            }
            .padding(.horizontal, 18)

            if let err = viewModel.explorerError {
                ScrollView {
                    statusStateCard(
                        icon: "exclamationmark.triangle.fill",
                        iconColor: MacPulseTheme.critical,
                        title: "Gagal Membaca Folder",
                        detail: err,
                        actionLabel: "Kembali ke Home"
                    ) {
                        viewModel.scanExplorer(at: FileManager.default.homeDirectoryForCurrentUser.path)
                    }
                    .padding(.horizontal, 18)
                }
            } else if viewModel.explorerEntries.isEmpty {
                ScrollView {
                    statusStateCard(
                        icon: "folder",
                        iconColor: MacPulseTheme.textSecondary,
                        title: viewModel.isScanningExplorer ? "Memindai isi folder..." : "Folder Kosong atau Tidak Terbaca",
                        detail: viewModel.isScanningExplorer
                            ? "Menghitung ukuran subfolder dan file."
                            : "Tidak ada file berukuran signifikan atau akses folder dibatasi.",
                        actionLabel: viewModel.isScanningExplorer ? nil : "Pindai Ulang"
                    ) {
                        viewModel.scanExplorer(at: viewModel.explorerCurrentPath)
                    }
                    .padding(.horizontal, 18)
                }
            } else if viewModel.explorerViewMode == .treemap {
                StorageTreemapView(
                    entries: viewModel.explorerEntries,
                    selectedEntry: viewModel.selectedTreemapEntry,
                    onSelectEntry: { viewModel.selectedTreemapEntry = $0 },
                    onOpenFolder: { viewModel.scanExplorer(at: $0.path) },
                    onRevealInFinder: { viewModel.revealInFinder(path: $0.path) },
                    onRequestTrash: {
                        viewModel.requestMoveToTrash(
                            name: $0.name,
                            path: $0.path,
                            sizeBytes: $0.sizeBytes,
                            kindLabel: $0.isDirectory ? "Folder" : "File"
                        )
                    }
                )
                .padding(.horizontal, 18)
                .padding(.bottom, 14)
            } else {
                let maxBytes = max(1, viewModel.explorerEntries.first?.sizeBytes ?? 1)
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(viewModel.explorerEntries.enumerated()), id: \.element.id) { idx, entry in
                            let ratio = min(1.0, max(0.02, Double(entry.sizeBytes) / Double(maxBytes)))
                            VStack(spacing: 0) {
                                HStack(spacing: 11) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(entry.isDirectory ? MacPulseTheme.accentSoftFill : MacPulseTheme.controlFill)
                                            .frame(width: 28, height: 28)
                                        Image(systemName: entry.isDirectory ? "folder.fill" : "doc.fill")
                                            .font(.system(size: 13.5))
                                            .foregroundColor(entry.isDirectory ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                                    }

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(entry.name)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .lineLimit(1)
                                            if entry.isPartialScan {
                                                Text("parsial")
                                                    .font(.system(size: 9.5, weight: .medium))
                                                    .padding(.horizontal, 5)
                                                    .padding(.vertical, 1)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                            .fill(MacPulseTheme.controlFill)
                                                    )
                                                    .foregroundColor(MacPulseTheme.textSecondary)
                                            }
                                            Spacer()
                                            Text(ByteFormatting.formatRelativeAge(entry.modifiedAt))
                                                .font(.system(size: 10.5))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                            Text(ByteFormatting.format(entry.sizeBytes))
                                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .frame(width: 82, alignment: .trailing)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(MacPulseTheme.gaugeTrack)
                                                Capsule()
                                                    .fill(
                                                        entry.isDirectory
                                                            ? AnyShapeStyle(MacPulseTheme.accentGradient)
                                                            : AnyShapeStyle(MacPulseTheme.warningStroke)
                                                    )
                                                    .frame(width: geo.size.width * ratio)
                                            }
                                        }
                                        .frame(height: 4.5)
                                    }

                                    if entry.isDirectory {
                                        Button("Masuk") {
                                            viewModel.scanExplorer(at: entry.path)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                    }

                                    Button("Finder") {
                                        viewModel.revealInFinder(path: entry.path)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)

                                    if entry.canMoveToTrash {
                                        Button {
                                            viewModel.requestMoveToTrash(
                                                name: entry.name,
                                                path: entry.path,
                                                sizeBytes: entry.sizeBytes,
                                                kindLabel: entry.isDirectory ? "Folder" : "File"
                                            )
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundColor(MacPulseTheme.critical)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .help("Pindah ke Trash (dengan konfirmasi)")
                                        .accessibilityLabel("Pindahkan \(entry.name) ke Trash")
                                    }
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 10)

                                if idx < viewModel.explorerEntries.count - 1 {
                                    Divider().opacity(0.45).padding(.leading, 52)
                                }
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                            .fill(MacPulseTheme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                            .strokeBorder(MacPulseTheme.specularBorderGradient, lineWidth: 0.85)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous))
                    .shadow(color: MacPulseTheme.cardShadow, radius: 6, y: 2)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
        }
    }

    private var largeFilesSubView: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text("Ukuran minimum:")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(MacPulseTheme.textSecondary)
                ForEach([50, 100, 500], id: \.self) { mb in
                    let active = viewModel.settings.largeFileMinMB == mb
                    Button("\(mb) MB") {
                        viewModel.settings.largeFileMinMB = mb
                        viewModel.scanLargeFiles()
                    }
                    .buttonStyle(.bordered)
                    .tint(active ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                    .controlSize(.small)
                }
                Spacer()
                Button {
                    viewModel.scanLargeFiles()
                } label: {
                    if viewModel.isScanningLargeFiles {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Cari File Besar", systemImage: "magnifyingglass")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
            }
            .padding(.horizontal, 18)

            ScrollView {
                LazyVStack(spacing: 7) {
                    if let err = viewModel.largeFilesError {
                        statusStateCard(
                            icon: "exclamationmark.triangle.fill",
                            iconColor: MacPulseTheme.critical,
                            title: "Pemindaian File Besar Gagal",
                            detail: err,
                            actionLabel: "Coba Lagi"
                        ) { viewModel.scanLargeFiles() }
                    } else if viewModel.largeFiles.isEmpty {
                        statusStateCard(
                            icon: "doc.zipper",
                            iconColor: MacPulseTheme.textSecondary,
                            title: viewModel.isScanningLargeFiles ? "Mencari file besar..." : "Belum Ada File >= \(viewModel.settings.largeFileMinMB) MB",
                            detail: "Memindai Downloads, Desktop, Documents, Movies, dan Caches.",
                            actionLabel: viewModel.isScanningLargeFiles ? nil : "Cari File >= 50 MB"
                        ) {
                            viewModel.settings.largeFileMinMB = 50
                            viewModel.scanLargeFiles()
                        }
                    } else {
                        ForEach(viewModel.largeFiles) { file in
                            HStack(spacing: 10) {
                                Image(systemName: "doc.zipper")
                                    .font(.system(size: 15))
                                    .foregroundColor(MacPulseTheme.warning)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(file.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .lineLimit(1)
                                    Text(abbreviatedPath(file.path))
                                        .font(.system(size: 10.5))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(ByteFormatting.formatRelativeAge(file.modifiedAt))
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Text(ByteFormatting.format(file.sizeBytes))
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .frame(width: 82, alignment: .trailing)

                                Button("Finder") { viewModel.revealInFinder(path: file.path) }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)

                                if file.canMoveToTrash {
                                    Button {
                                        viewModel.requestMoveToTrash(
                                            name: file.name,
                                            path: file.path,
                                            sizeBytes: file.sizeBytes,
                                            kindLabel: "File Besar"
                                        )
                                    } label: {
                                        Image(systemName: "trash").foregroundColor(MacPulseTheme.critical)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .accessibilityLabel("Pindahkan \(file.name) ke Trash")
                                }
                            }
                            .mpCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
        }
    }

    private var devArtifactsSubView: some View {
        let totalArtifactBytes = viewModel.devArtifacts.reduce(0) { $0 + $1.sizeBytes }
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Radar Artefak Proyek (node_modules, .next, build, .venv, .gradle)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("Potensi ruang yang bisa dihemat: \(ByteFormatting.format(totalArtifactBytes)) dari \(viewModel.devArtifacts.count) artefak")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(MacPulseTheme.warning)
                }
                Spacer()
                Button("Pilih Folder...") {
                    viewModel.chooseCustomArtifactRoot()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.scanDevArtifacts()
                } label: {
                    if viewModel.isScanningArtifacts {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Pindai Proyek", systemImage: "hammer")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
            }
            .padding(.horizontal, 18)

            ScrollView {
                LazyVStack(spacing: 7) {
                    if let err = viewModel.artifactsError {
                        statusStateCard(
                            icon: "exclamationmark.triangle.fill",
                            iconColor: MacPulseTheme.warning,
                            title: "Folder Proyek Tidak Terbaca",
                            detail: err,
                            actionLabel: "Pilih Folder Proyek..."
                        ) { viewModel.chooseCustomArtifactRoot() }
                    } else if viewModel.devArtifacts.isEmpty {
                        statusStateCard(
                            icon: "hammer",
                            iconColor: MacPulseTheme.textSecondary,
                            title: viewModel.isScanningArtifacts ? "Memindai folder proyek..." : "Belum Ada Artefak Terdeteksi",
                            detail: "Deteksi folder node_modules, .next, build, .venv, atau .gradle berukuran >= 5 MB.",
                            actionLabel: viewModel.isScanningArtifacts ? nil : "Pilih Folder Proyek..."
                        ) { viewModel.chooseCustomArtifactRoot() }
                    } else {
                        ForEach(viewModel.devArtifacts) { art in
                            HStack(spacing: 10) {
                                Text(art.artifactKind)
                                    .font(.system(size: 10.5, design: .monospaced).weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                            .fill(MacPulseTheme.accentSoftFill)
                                    )
                                    .foregroundColor(MacPulseTheme.accentOnSoft)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(art.projectName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                    Text(abbreviatedPath(art.path))
                                        .font(.system(size: 10.5))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(ByteFormatting.formatRelativeAge(art.modifiedAt))
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Text(ByteFormatting.format(art.sizeBytes))
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .frame(width: 82, alignment: .trailing)

                                Button("Finder") { viewModel.revealInFinder(path: art.path) }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)

                                if art.canMoveToTrash {
                                    Button {
                                        viewModel.requestMoveToTrash(
                                            name: "\(art.projectName)/\(art.artifactKind)",
                                            path: art.path,
                                            sizeBytes: art.sizeBytes,
                                            kindLabel: "Artefak Proyek"
                                        )
                                    } label: {
                                        Image(systemName: "trash").foregroundColor(MacPulseTheme.critical)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .accessibilityLabel("Pindahkan \(art.projectName)/\(art.artifactKind) ke Trash")
                                }
                            }
                            .mpCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
        }
    }

    private var desktopStorageHistorySubView: some View {
        let entries = viewModel.filteredHistory(windowHours: viewModel.historyWindow.rawValue)
        let insights = viewModel.historyInsights(windowHours: viewModel.historyWindow.rawValue)
        let lvl = viewModel.diskSnapshot?.healthLevel(settings: viewModel.settings) ?? .healthy

        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ForEach(HistoryWindow.allCases) { w in
                        Button(w.label) { viewModel.historyWindow = w }
                            .buttonStyle(.bordered)
                            .tint(viewModel.historyWindow == w ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                            .controlSize(.small)
                    }
                    Spacer()
                    Button("Buka CSV") { viewModel.openHistoryCSV() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }

                TelemetryLineChart(
                    entries: entries,
                    warningThreshold: viewModel.settings.storageWarningPercent,
                    accentColor: lvl.color
                )
                .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

                HStack(spacing: 12) {
                    statBox(title: "Perubahan Bersih", value: ByteFormatting.formatSignedDelta(insights.netUsedDeltaBytes), color: insights.netUsedDeltaBytes > 0 ? MacPulseTheme.warning : MacPulseTheme.healthy)
                    statBox(title: "Laju Rata-rata", value: "\(ByteFormatting.formatSignedDelta(Int64(insights.growthRatePerHourBytes)))/jam", color: MacPulseTheme.textPrimary)
                    statBox(title: "Estimasi Menuju Penuh", value: viewModel.estimatedTimeToFull(windowHours: viewModel.historyWindow.rawValue), color: MacPulseTheme.warning)
                }

                StorageDeltaTimelineCard(viewModel: viewModel)

                APFSSnapshotsAndInstallersCard(viewModel: viewModel)

                storageSnapshotDiffSection
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
        }
    }

    private var storageSnapshotDiffSection: some View {
        let diff = viewModel.computeSelectedFolderDiff()
        let pastSnaps = viewModel.folderSnapshots.dropLast()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Storage Snapshot Diff")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text(diff.baselineDate != nil
                         ? "Perbandingan perubahan folder sejak \(diff.baselineDate!.formatted(date: .abbreviated, time: .shortened)) terhadap titik terbaru."
                         : "Simpan minimal 2 snapshot folder (otomatis tiap 6 jam atau manual) untuk melacak folder mana yang membengkak.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()

                if !pastSnaps.isEmpty {
                    Picker("Baseline", selection: $viewModel.selectedBaselineSnapshotID) {
                        ForEach(Array(pastSnaps.reversed())) { snap in
                            Text(snap.timestamp.formatted(date: .abbreviated, time: .shortened))
                                .tag(Optional(snap.id))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }

                Button("Simpan Snapshot Sekarang") {
                    viewModel.saveManualFolderSnapshot()
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
            }

            if diff.baselineDate == nil {
                HStack(spacing: 8) {
                    Image(systemName: "camera.aperture")
                        .foregroundColor(MacPulseTheme.accent)
                    Text("Tercatat \(viewModel.folderSnapshots.count) snapshot. Klik 'Simpan Snapshot Sekarang' atau tunggu pemindaian berikutnya untuk melihat selisih per folder.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )
            } else if diff.items.isEmpty {
                Text("Tidak ada perubahan folder signifikan (>= 1 MB) dibanding snapshot pembanding.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                HStack(spacing: 8) {
                    Text("Selisih Disk Total:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    Text(ByteFormatting.formatSignedDelta(diff.netDiskDelta))
                        .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(diff.netDiskDelta > 0 ? MacPulseTheme.warningOnSoft : MacPulseTheme.healthy)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                .fill(diff.netDiskDelta > 0 ? MacPulseTheme.warningSoftFill : MacPulseTheme.healthySoftFill)
                        )
                }

                VStack(spacing: 0) {
                    ForEach(Array(diff.items.prefix(8).enumerated()), id: \.element.id) { idx, item in
                        let grew = item.deltaBytes > 0
                        HStack(spacing: 10) {
                            Image(systemName: grew ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(grew ? MacPulseTheme.warningStroke : MacPulseTheme.healthyStroke)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text("\(ByteFormatting.format(item.beforeBytes)) -> \(ByteFormatting.format(item.afterBytes))")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }

                            Spacer()

                            Text(ByteFormatting.formatSignedDelta(item.deltaBytes))
                                .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundColor(grew ? MacPulseTheme.warningOnSoft : MacPulseTheme.healthy)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                        .fill(grew ? MacPulseTheme.warningSoftFill : MacPulseTheme.healthySoftFill)
                                )

                            Button("Finder") {
                                viewModel.revealInFinder(path: item.path)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                        .padding(.vertical, 7)
                        .padding(.horizontal, 8)
                        if idx < min(diff.items.count, 8) - 1 {
                            Divider().opacity(0.5)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill.opacity(0.45))
                )
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    // MARK: - 3. Live Telemetry & Proses

    private var desktopTelemetryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    MultiSeriesLiveChart(
                        title: "Beban CPU (%)",
                        primaryPoints: viewModel.cpuHistory,
                        primaryLabel: "Total",
                        primaryColor: MacPulseTheme.accentStroke,
                        fixedMinY: 0,
                        fixedMaxY: 100,
                        valueFormatter: { String(format: "%.0f%%", $0) },
                        chartHeight: 126
                    )
                    MultiSeriesLiveChart(
                        title: "Penggunaan RAM (%)",
                        primaryPoints: viewModel.ramHistory,
                        primaryLabel: "RAM",
                        primaryColor: MacPulseTheme.healthyStroke,
                        fixedMinY: 0,
                        fixedMaxY: 100,
                        valueFormatter: { String(format: "%.0f%%", $0) },
                        chartHeight: 126
                    )
                    MultiSeriesLiveChart(
                        title: "Jaringan (Down / Up)",
                        primaryPoints: viewModel.netDownHistory,
                        primaryLabel: "Down",
                        primaryColor: MacPulseTheme.accentStroke,
                        secondaryPoints: viewModel.netUpHistory,
                        secondaryLabel: "Up",
                        secondaryColor: MacPulseTheme.secondarySeries,
                        fixedMinY: 0,
                        fixedMaxY: nil,
                        valueFormatter: { ByteFormatting.formatBytesPerSec($0) },
                        chartHeight: 126
                    )
                    MultiSeriesLiveChart(
                        title: "Disk I/O (Read / Write)",
                        primaryPoints: viewModel.diskReadHistory,
                        primaryLabel: "Read",
                        primaryColor: MacPulseTheme.accentStroke,
                        secondaryPoints: viewModel.diskWriteHistory,
                        secondaryLabel: "Write",
                        secondaryColor: MacPulseTheme.warningStroke,
                        fixedMinY: 0,
                        fixedMaxY: nil,
                        valueFormatter: { ByteFormatting.formatBytesPerSec($0) },
                        chartHeight: 126
                    )
                }

                if let mem = viewModel.memorySnapshot {
                    MemoryBreakdownBar(snapshot: mem)
                        .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
                }

                HardwareSensorsCard(viewModel: viewModel)

                wifiAndNetworkSection

                SpeedTestCard(viewModel: viewModel)

                NetworkDoctorCard(viewModel: viewModel)

                MemoryWatchdogCard(viewModel: viewModel)

                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 10) {
                        Text("Process Manager")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)

                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.textSecondary)
                            TextField("Cari proses...", text: $viewModel.processSearchQuery)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                            if !viewModel.processSearchQuery.isEmpty {
                                Button {
                                    viewModel.processSearchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Bersihkan pencarian proses")
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(width: 210)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )

                        ForEach(ProcessFilterScope.allCases) { scope in
                            Button(scope.rawValue) { viewModel.processFilterScope = scope }
                                .buttonStyle(.bordered)
                                .tint(viewModel.processFilterScope == scope ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                                .controlSize(.small)
                        }

                        Spacer()

                        ForEach(ProcessSortField.allCases) { field in
                            let active = viewModel.processSortField == field
                            Button {
                                if active {
                                    viewModel.processSortAscending.toggle()
                                } else {
                                    viewModel.processSortField = field
                                    viewModel.processSortAscending = (field == .name || field == .pid)
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Text(field.rawValue)
                                    if active {
                                        Image(systemName: viewModel.processSortAscending ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 8.5, weight: .bold))
                                    }
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(active ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                            .controlSize(.mini)
                        }
                    }

                    let procs = sortedAndFilteredProcesses()
                    if procs.isEmpty {
                        statusStateCard(
                            icon: "cpu",
                            iconColor: MacPulseTheme.textSecondary,
                            title: "Tidak Ada Proses yang Cocok",
                            detail: "Ubah kata kunci pencarian atau pilih filter Semua proses.",
                            actionLabel: "Reset Filter"
                        ) {
                            viewModel.processSearchQuery = ""
                            viewModel.processFilterScope = .all
                        }
                    } else {
                        let maxMem = max(1, procs.map(\.memoryBytes).max() ?? 1)
                        VStack(spacing: 0) {
                            ForEach(Array(procs.prefix(20).enumerated()), id: \.element.id) { idx, proc in
                                let ratio = min(1.0, max(0.03, Double(proc.memoryBytes) / Double(maxMem)))
                                HStack(spacing: 10) {
                                    desktopProcessIcon(proc: proc, size: 22)
                                    Text(proc.name)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .frame(width: 200, alignment: .leading)
                                        .lineLimit(1)

                                    Text("PID \(String(proc.pid))")
                                        .font(.system(size: 10.5).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .frame(width: 72, alignment: .leading)

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(MacPulseTheme.controlFill)
                                            Capsule()
                                                .fill(proc.isUserApp ? MacPulseTheme.accent : MacPulseTheme.neutralSlate)
                                                .frame(width: geo.size.width * ratio)
                                        }
                                    }
                                    .frame(height: 4.5)

                                    Text(String(format: "%.1f%% CPU", proc.cpuPercent))
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundColor(proc.cpuPercent > 50 ? MacPulseTheme.warning : MacPulseTheme.textSecondary)
                                        .frame(width: 76, alignment: .trailing)

                                    Text(ByteFormatting.format(proc.memoryBytes))
                                        .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .frame(width: 82, alignment: .trailing)

                                    Group {
                                        let isFrozen = viewModel.isProcessFrozen(pid: proc.pid)
                                        if isFrozen {
                                            Button("Cairkan") {
                                                viewModel.thawFrozenProcess(pid: proc.pid)
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(MacPulseTheme.healthy)
                                            .controlSize(.mini)
                                        } else if proc.isUserApp {
                                            HStack(spacing: 4) {
                                                if MemoryWatchdogService.isSafeToFreeze(pid: proc.pid, processName: proc.name, isUserApp: proc.isUserApp) {
                                                    Button("Bekukan") {
                                                        viewModel.freezeUserProcess(pid: proc.pid, name: proc.name, memoryBytes: proc.memoryBytes, isUserApp: proc.isUserApp)
                                                    }
                                                    .buttonStyle(.bordered)
                                                    .controlSize(.mini)
                                                }
                                                Button("Tutup") {
                                                    viewModel.quitUserApp(pid: proc.pid, name: proc.name)
                                                }
                                                .buttonStyle(.bordered)
                                                .controlSize(.mini)
                                            }
                                        } else {
                                            Text("Sistem")
                                                .font(.system(size: 10))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                        }
                                    }
                                    .frame(width: 118, alignment: .trailing)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)

                                if idx < min(procs.count, 20) - 1 {
                                    Divider().opacity(0.5)
                                }
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).fill(MacPulseTheme.card))
                        .overlay(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).strokeBorder(MacPulseTheme.border, lineWidth: 1))
                    }
                }
            }
            .padding(18)
        }
    }

    private var wifiAndNetworkSection: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Kesehatan Wi-Fi & Ping")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                    if let wifi = viewModel.wifiHealth {
                        Text(wifi.qualityLabel)
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(wifi.isConnected ? MacPulseTheme.healthySoftFill : MacPulseTheme.warningSoftFill)
                            )
                            .foregroundColor(wifi.isConnected ? MacPulseTheme.healthy : MacPulseTheme.warningOnSoft)
                    }
                    Button {
                        viewModel.refreshNetworkDetails()
                    } label: {
                        if viewModel.isScanningNetworkDetails {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel("Muat ulang kesehatan Wi-Fi dan bandwidth proses")
                }

                if let wifi = viewModel.wifiHealth {
                    if let msg = wifi.message, !wifi.isConnected {
                        Text(msg)
                            .font(.system(size: 11.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .padding(.vertical, 10)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            wifiStatTile(label: "SSID / Antarmuka", value: "\(wifi.ssidDisplay) (\(wifi.interfaceName))")
                            wifiStatTile(label: "Sinyal / Noise", value: "\(wifi.rssiDbm) / \(wifi.noiseDbm) dBm (SNR \(wifi.snrDb))")
                            wifiStatTile(label: "Link Speed & Kanal", value: String(format: "%.0f Mbps · Ch %d (%@)", wifi.transmitRateMbps, wifi.channelNumber, wifi.bandLabel))
                            wifiStatTile(label: "Ping (\(wifi.pingTarget))", value: wifi.pingLatencyMs.map { String(format: "%.1f ms", $0) } ?? "Tidak tersedia")
                        }
                    }
                } else {
                    ProgressView("Memeriksa Wi-Fi & latensi ping...")
                        .frame(maxWidth: .infinity, minHeight: 90)
                }
            }
            .frame(maxWidth: .infinity)
            .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

            LiveNetworkRadarCard(viewModel: viewModel)
        }
    }

    private func wifiStatTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
            Text(value)
                .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }

    private func sortedAndFilteredProcesses() -> [ProcessMemoryItem] {
        let q = viewModel.processSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = viewModel.topProcesses.filter { proc in
            let matchesScope: Bool
            switch viewModel.processFilterScope {
            case .all: matchesScope = true
            case .userApps: matchesScope = proc.isUserApp
            case .system: matchesScope = !proc.isUserApp
            }
            if !matchesScope { return false }
            if q.isEmpty { return true }
            return proc.name.lowercased().contains(q) || String(proc.pid).contains(q)
        }

        return filtered.sorted { a, b in
            let asc = viewModel.processSortAscending
            switch viewModel.processSortField {
            case .memory:
                return asc ? a.memoryBytes < b.memoryBytes : a.memoryBytes > b.memoryBytes
            case .cpu:
                return asc ? a.cpuPercent < b.cpuPercent : a.cpuPercent > b.cpuPercent
            case .name:
                return asc
                    ? a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                    : a.name.localizedCaseInsensitiveCompare(b.name) == .orderedDescending
            case .pid:
                return asc ? a.pid < b.pid : a.pid > b.pid
            }
        }
    }

    // MARK: - 4. Panel Developer

    private var desktopDeveloperTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("Port Localhost Aktif")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Spacer()
                            Button(viewModel.portFilterDevOnly ? "Port Dev Saja" : "Semua Port") {
                                viewModel.portFilterDevOnly.toggle()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button {
                                viewModel.scanListeningPorts()
                            } label: {
                                if viewModel.isScanningPorts {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .accessibilityLabel("Muat ulang daftar port")
                        }

                        let ports = viewModel.listeningPorts.filter { !viewModel.portFilterDevOnly || $0.isCommonDevPort }
                        if let err = viewModel.portsError {
                            statusStateCard(
                                icon: "exclamationmark.triangle.fill",
                                iconColor: MacPulseTheme.critical,
                                title: "Gagal Memeriksa Port",
                                detail: err,
                                actionLabel: "Coba Lagi"
                            ) { viewModel.scanListeningPorts() }
                        } else if ports.isEmpty {
                            statusStateCard(
                                icon: "network",
                                iconColor: MacPulseTheme.textSecondary,
                                title: "Tidak Ada Port Aktif",
                                detail: viewModel.portFilterDevOnly
                                    ? "Tidak ada port dev standar yang LISTEN saat ini."
                                    : "Tidak ada proses yang sedang membuka port TCP LISTEN.",
                                actionLabel: viewModel.portFilterDevOnly ? "Tampilkan Semua Port" : "Muat Ulang"
                            ) {
                                if viewModel.portFilterDevOnly {
                                    viewModel.portFilterDevOnly = false
                                } else {
                                    viewModel.scanListeningPorts()
                                }
                            }
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(ports.prefix(12).enumerated()), id: \.element.id) { idx, item in
                                    HStack(spacing: 8) {
                                        Text(":\(String(item.port))")
                                            .font(.system(size: 12, design: .monospaced).weight(.bold))
                                            .foregroundColor(item.isCommonDevPort ? MacPulseTheme.accent : MacPulseTheme.textPrimary)
                                            .frame(width: 62, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.processName)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .lineLimit(1)
                                            Text("\(item.address) · PID \(String(item.pid))")
                                                .font(.system(size: 10))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                        }
                                        Spacer()
                                        Button("Salin URL") {
                                            viewModel.copyToClipboard("http://localhost:\(item.port)", label: "URL")
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)

                                        Button("Buka") {
                                            viewModel.openPortInBrowser(port: item.port)
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .tint(MacPulseTheme.accentSolidFill)
                                        .controlSize(.mini)

                                        if DeveloperToolsService.isSafeToKillProcess(pid: item.pid, processName: item.processName) {
                                            Button {
                                                viewModel.requestKillPort(item)
                                            } label: {
                                                Image(systemName: "stop.circle.fill")
                                                    .font(.system(size: 12))
                                                    .foregroundColor(MacPulseTheme.critical)
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.mini)
                                            .help("Hentikan proses \(item.processName) (SIGTERM)")
                                            .accessibilityLabel("Hentikan proses \(item.processName) di port \(item.port)")
                                        }
                                    }
                                    .padding(.vertical, 7)
                                    .padding(.horizontal, 10)
                                    if idx < min(ports.count, 12) - 1 {
                                        Divider().opacity(0.5)
                                    }
                                }
                            }
                            .background(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous).fill(MacPulseTheme.controlFill.opacity(0.5)))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("Docker Disk & Daemon")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Spacer()
                            Button {
                                viewModel.scanDockerStatus()
                            } label: {
                                if viewModel.isScanningDocker {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .accessibilityLabel("Muat ulang status Docker")
                        }

                        if let docker = viewModel.dockerStatus {
                            if docker.isDaemonRunning && !docker.rows.isEmpty {
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                    ForEach(docker.rows) { row in
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(row.typeName)
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                            Text(row.sizeText)
                                                .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                            Text("Aktif: \(row.activeCount)/\(row.totalCount)")
                                                .font(.system(size: 10))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                            Text("Reclaimable: \(row.reclaimableText)")
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(MacPulseTheme.warning)
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .mpCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
                                    }
                                }
                            } else {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label(docker.isAvailable ? "Daemon Tidak Aktif" : "Docker Tidak Terpasang", systemImage: "shippingbox")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.warning)
                                    Text(docker.message ?? "Tidak ada data Docker.")
                                        .font(.system(size: 11))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                        .fill(MacPulseTheme.warningSoftFill)
                                )
                            }
                        } else {
                            ProgressView("Memeriksa Docker...")
                                .frame(maxWidth: .infinity, minHeight: 120)
                        }

                        Divider().opacity(0.5)

                        Text("Perintah CLI Developer (Salin Manual)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        ForEach(viewModel.availableSafeCommands().prefix(3)) { cmd in
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(cmd.title)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                    Text(cmd.command)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button("Salin") {
                                    viewModel.copyToClipboard(cmd.command, label: cmd.title, commandID: cmd.id)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Cache & Toolchain Developer")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    let devFolders = viewModel.folders.filter { $0.category == .developer || $0.category == .cache }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(devFolders.prefix(6)) { folder in
                            HStack(spacing: 8) {
                                Image(systemName: folder.category.systemImage)
                                    .foregroundColor(folder.category.tintColor)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(folder.name)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .lineLimit(1)
                                    Text(ByteFormatting.format(folder.sizeBytes))
                                        .font(.system(size: 12, weight: .bold).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                }
                                Spacer()
                                Button("Finder") { viewModel.revealInFinder(path: folder.path) }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                            }
                            .mpCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
                        }
                    }
                }

                xcodeSimulatorsSection
            }
            .padding(18)
        }
    }

    private var xcodeSimulatorsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Xcode Simulator & Runtime Inspector")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    if let simSnap = viewModel.simulatorsSnapshot, simSnap.isAvailable {
                        Text("Total ukuran simulator terdeteksi: \(ByteFormatting.format(simSnap.totalBytes)) (\(simSnap.simulators.count) perangkat)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                }
                Spacer()
                Button("Salin Hapus Unavailable") {
                    viewModel.copyToClipboard("xcrun simctl delete unavailable", label: "Perintah Simctl")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.scanXcodeSimulators()
                } label: {
                    if viewModel.isScanningSimulators {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("Muat ulang daftar Xcode Simulator")
            }

            if let simSnap = viewModel.simulatorsSnapshot {
                if !simSnap.isAvailable || simSnap.simulators.isEmpty {
                    Text(simSnap.message ?? "Tidak ada Xcode Simulator yang terdeteksi.")
                        .font(.system(size: 11.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(simSnap.simulators.prefix(8).enumerated()), id: \.element.id) { idx, sim in
                            let isBooted = sim.state.lowercased() == "booted"
                            HStack(spacing: 10) {
                                Image(systemName: "iphone")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(isBooted ? MacPulseTheme.healthy : MacPulseTheme.accent)
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text(sim.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(MacPulseTheme.textPrimary)
                                        Text(sim.runtimeName)
                                            .font(.system(size: 10))
                                            .foregroundColor(MacPulseTheme.textSecondary)
                                        Text(sim.state)
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1)
                                            .background(
                                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                    .fill(isBooted ? MacPulseTheme.healthySoftFill : MacPulseTheme.controlFill)
                                            )
                                            .foregroundColor(isBooted ? MacPulseTheme.healthy : MacPulseTheme.textSecondary)
                                    }
                                    Text(sim.udid)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                                Spacer()
                                Text(ByteFormatting.format(sim.sizeBytes))
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Button("Finder") {
                                    viewModel.revealInFinder(path: sim.dataPath)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)

                                if !isBooted {
                                    Button("Hapus") {
                                        viewModel.requestDeleteSimulator(sim)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .foregroundColor(MacPulseTheme.critical)
                                }
                            }
                            .padding(.vertical, 6.5)
                            .padding(.horizontal, 8)
                            if idx < min(simSnap.simulators.count, 8) - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.controlFill.opacity(0.45))
                    )
                }
            } else {
                ProgressView("Memindai Xcode Simulators...")
                    .frame(maxWidth: .infinity, minHeight: 70)
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    // MARK: - 5. Analitik Baterai & Daya

    private var desktopBatteryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let batt = viewModel.batterySnapshot, batt.isAvailable {
                    HStack(alignment: .top, spacing: 12) {
                        let lvl = batt.healthLevel(settings: viewModel.settings)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 14) {
                                CircularMetricGauge(
                                    size: 92,
                                    lineWidth: 8,
                                    progress: Double(batt.chargePercent) / 100.0,
                                    accentColor: batt.isCharging ? MacPulseTheme.healthyStroke : lvl.strokeColor,
                                    centerText: "\(batt.chargePercent)%",
                                    subtitle: batt.isCharging ? "Cas" : "Baterai",
                                    centerFontSize: 21
                                )
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(batt.statusText)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundColor(batt.isCharging ? MacPulseTheme.healthy : lvl.color)
                                    Text(ByteFormatting.formatWatts(batt.watts))
                                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                                        .foregroundColor(batt.watts >= 0 ? MacPulseTheme.healthy : MacPulseTheme.textPrimary)
                                    Text(batt.isPluggedIn
                                         ? "Estimasi penuh: \(ByteFormatting.formatMinutes(batt.timeRemainingMinutes))"
                                         : "Estimasi sisa: \(ByteFormatting.formatMinutes(batt.timeRemainingMinutes))")
                                        .font(.system(size: 11))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                            }

                            if viewModel.settings.batteryHighAlertEnabled && batt.isPluggedIn && batt.chargePercent >= viewModel.settings.batteryHighThreshold {
                                HStack(spacing: 8) {
                                    Image(systemName: "bolt.batteryblock.fill").foregroundColor(MacPulseTheme.warning)
                                    Text("Baterai mencapai **\(batt.chargePercent)%**. Disarankan cabut charger untuk menjaga umur baterai.")
                                        .font(.system(size: 11))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                }
                                .padding(10)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                        .fill(MacPulseTheme.warningSoftFill)
                                )
                            }
                        }
                        .frame(width: 340, alignment: .leading)
                        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)

                        MultiSeriesLiveChart(
                            title: "Grafik Daya Real-Time (Watt)",
                            primaryPoints: viewModel.batteryWattHistory,
                            primaryLabel: "Watt",
                            primaryColor: MacPulseTheme.healthyStroke,
                            fixedMinY: nil,
                            fixedMaxY: nil,
                            valueFormatter: { String(format: "%.1f W", $0) },
                            chartHeight: 138
                        )
                    }

                    HStack(spacing: 12) {
                        statBox(title: "Kesehatan Baterai", value: "\(batt.healthPercent)%", color: batt.healthPercent >= 85 ? MacPulseTheme.healthy : MacPulseTheme.warning)
                        statBox(title: "Jumlah Siklus", value: "\(batt.cycleCount)", color: MacPulseTheme.textPrimary)
                        statBox(title: "Suhu Baterai", value: batt.temperatureCelsius != nil ? String(format: "%.1f°C", batt.temperatureCelsius!) : "-", color: MacPulseTheme.textPrimary)
                        statBox(title: "Adaptor", value: batt.adapterWatts != nil ? "\(batt.adapterWatts!) W" : (batt.isPluggedIn ? "Terhubung" : "Baterai"), color: MacPulseTheme.accent)
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Detail Elektrik & Kapasitas")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            HStack {
                                Text("Tegangan & Arus").foregroundColor(MacPulseTheme.textSecondary)
                                Spacer()
                                Text(String(format: "%.2f V · %d mA", batt.voltageVolts, batt.amperageMA))
                                    .fontWeight(.semibold).monospacedDigit()
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }.font(.system(size: 11.5))
                            Divider().opacity(0.5)
                            HStack {
                                Text("Kapasitas Maksimum / Desain").foregroundColor(MacPulseTheme.textSecondary)
                                Spacer()
                                Text("\(batt.maxCapacityMah) / \(batt.designCapacityMah) mAh")
                                    .fontWeight(.semibold).monospacedDigit()
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }.font(.system(size: 11.5))
                        }
                        .frame(maxWidth: .infinity)
                        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Pengaturan Pengingat Baterai")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Toggle("Ingatkan cabut charger di \(viewModel.settings.batteryHighThreshold)%", isOn: $viewModel.settings.batteryHighAlertEnabled)
                                .font(.system(size: 11.5))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Toggle("Peringatan baterai rendah di \(viewModel.settings.batteryLowThreshold)%", isOn: $viewModel.settings.batteryLowAlertEnabled)
                                .font(.system(size: 11.5))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("Notifikasi muncul otomatis saat melewati ambang batas yang diatur.")
                                .font(.system(size: 10.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
                    }

                    BatteryDrainEstimatorCard(viewModel: viewModel)

                    BluetoothBatteryHubCard(viewModel: viewModel)

                    USBAndChargerInspectorCard(viewModel: viewModel)
                } else {
                    statusStateCard(
                        icon: "bolt.horizontal.circle",
                        iconColor: MacPulseTheme.textSecondary,
                        title: "Data Baterai Tidak Tersedia",
                        detail: "Sensor baterai tidak terdeteksi atau akses IOKit dibatasi di lingkungan saat ini.",
                        actionLabel: "Coba Baca Ulang"
                    ) { viewModel.refreshLiveTelemetry() }
                }
            }
            .padding(18)
        }
    }

    // MARK: - 6. Workspace Fokus & Keep-Awake Pintar

    private var desktopFocusTab: some View {
        let stats = viewModel.focusStats()
        return ScrollView {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    SmartContextProfileCard(viewModel: viewModel)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Keep-Awake Pintar", systemImage: "cup.and.saucer.fill")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(viewModel.isAwakeActive ? MacPulseTheme.accent : MacPulseTheme.textPrimary)
                            Spacer()
                            if viewModel.isAwakeActive {
                                Button("Matikan") { viewModel.stopAwake(reason: "Keep-Awake dimatikan.") }
                                    .buttonStyle(.borderedProminent).tint(MacPulseTheme.accentSolidFill).controlSize(.small)
                            } else {
                                Button("Aktifkan 1 Jam") { viewModel.startAwake(durationMinutes: 60) }
                                    .buttonStyle(.borderedProminent).tint(MacPulseTheme.accentSolidFill).controlSize(.small)
                            }
                        }

                        if viewModel.isAwakeActive {
                            HStack {
                                Text(viewModel.awakeRemainingSeconds != nil
                                     ? "Sisa: \(ByteFormatting.formatDuration(seconds: viewModel.awakeRemainingSeconds!))"
                                     : "Aktif tanpa batas waktu")
                                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.accentOnSoft)
                                Spacer()
                                if let app = viewModel.awakeTriggeredByApp {
                                    Text("Dipicu oleh: \(app)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(MacPulseTheme.accentOnSoft)
                                }
                            }
                            .padding(9)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(MacPulseTheme.accentSoftFill)
                            )
                        }

                        HStack(spacing: 6) {
                            ForEach([("15m", 15), ("30m", 30), ("1 Jam", 60), ("2 Jam", 120)], id: \.0) { item in
                                Button(item.0) { viewModel.startAwake(durationMinutes: item.1) }
                                    .buttonStyle(.bordered).controlSize(.small)
                            }
                            Button("∞") { viewModel.startAwake(durationMinutes: nil) }
                                .buttonStyle(.bordered).controlSize(.small)
                                .accessibilityLabel("Keep-Awake tanpa batas waktu")
                        }

                        Picker("Mode", selection: Binding(
                            get: { viewModel.awakeMode },
                            set: { viewModel.setAwakeMode($0) }
                        )) {
                            ForEach(AwakeMode.allCases) { mode in
                                Text(mode.label).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)

                        Toggle("Auto-stop saat baterai <= \(viewModel.settings.awakeAutoStopBatteryPercent)% (tidak dicas)", isOn: $viewModel.settings.awakeAutoStopBatteryEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

                    VStack(alignment: .leading, spacing: 9) {
                        Toggle("Auto Keep-Awake saat aplikasi tertentu aktif", isOn: $viewModel.settings.smartAwakeTriggersEnabled)
                            .font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("MacBook tetap menyala otomatis selama aplikasi di bawah berjalan (tetap tunduk pada pengaman baterai <20%).")
                            .font(.system(size: 10.5))
                            .foregroundColor(MacPulseTheme.textSecondary)

                        HStack(spacing: 6) {
                            TextField("Nama aplikasi/proses (misal Docker, Xcode)...", text: $viewModel.newTriggerAppInput)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11.5))
                            Button("Tambah") {
                                viewModel.addSmartAwakeTriggerApp()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(MacPulseTheme.accentSolidFill)
                            .controlSize(.small)
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(viewModel.settings.smartAwakeTriggerApps, id: \.self) { appName in
                                HStack(spacing: 5) {
                                    Text(appName)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(MacPulseTheme.accentOnSoft)
                                        .lineLimit(1)
                                    Button {
                                        viewModel.removeSmartAwakeTriggerApp(appName)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(MacPulseTheme.accentOnSoft)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Hapus pemicu \(appName)")
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                        .fill(MacPulseTheme.accentSoftFill)
                                )
                            }
                        }
                    }
                    .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    VStack(spacing: 12) {
                        HStack {
                            Label("Timer Fokus", systemImage: "timer")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.accent)
                            Spacer()
                            Text(viewModel.focusLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }

                        let progress = viewModel.focusTotalSeconds > 0
                            ? Double(viewModel.focusTotalSeconds - viewModel.focusRemainingSeconds) / Double(viewModel.focusTotalSeconds)
                            : 0
                        CircularMetricGauge(
                            size: 122,
                            lineWidth: 8.5,
                            progress: progress,
                            accentColor: MacPulseTheme.accentStroke,
                            centerText: ByteFormatting.formatDuration(seconds: viewModel.focusRemainingSeconds),
                            subtitle: viewModel.isFocusRunning ? (viewModel.isFocusPaused ? "Dijeda" : "Berjalan") : "Siap",
                            centerFontSize: 22
                        )

                        HStack(spacing: 8) {
                            if !viewModel.isFocusRunning {
                                Button("Mulai Fokus") { viewModel.startOrResumeFocus() }
                                    .buttonStyle(.borderedProminent)
                                    .tint(MacPulseTheme.accentSolidFill)
                                    .controlSize(.regular)
                            } else {
                                Button(viewModel.isFocusPaused ? "Lanjut" : "Jeda") { viewModel.togglePauseFocus() }
                                    .buttonStyle(.borderedProminent)
                                    .tint(MacPulseTheme.accentSolidFill)
                                    .controlSize(.regular)
                            }
                            Button("Reset") { viewModel.resetFocus() }
                                .buttonStyle(.bordered).controlSize(.regular)
                        }

                        HStack(spacing: 6) {
                            ForEach([("25m Kerja", "Fokus 25m", 25), ("50m Deep", "Deep Work", 50), ("15m Cepat", "Sprint 15m", 15), ("5m Jeda", "Istirahat", 5)], id: \.0) { preset in
                                Button(preset.0) { viewModel.selectFocusPreset(label: preset.1, minutes: preset.2) }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                        }

                        Toggle("Otomatis nyalakan Keep-Awake saat fokus berjalan", isOn: $viewModel.focusKeepAwakeLinked)
                            .font(.system(size: 11))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)

                    HStack(spacing: 10) {
                        statBox(title: "Hari Ini", value: "\(stats.todayMinutes) mnt", color: MacPulseTheme.accent)
                        statBox(title: "Minggu Ini", value: "\(stats.weekMinutes) mnt", color: MacPulseTheme.textPrimary)
                        statBox(title: "Streak", value: "\(stats.streakDays) hari", color: MacPulseTheme.warning)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Riwayat Sesi Fokus Terbaru")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        if viewModel.focusSessions.isEmpty {
                            Text("Belum ada sesi selesai. Selesaikan satu timer fokus untuk mencatat streak Anda.")
                                .font(.caption)
                                .foregroundColor(MacPulseTheme.textSecondary)
                        } else {
                            ForEach(viewModel.focusSessions.suffix(4).reversed()) { rec in
                                HStack {
                                    Text(rec.label)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                    Spacer()
                                    Text("\(rec.durationMinutes) mnt")
                                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.accent)
                                    Text(rec.completedAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.system(size: 10))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    }
                    .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(18)
        }
    }

    // MARK: - 6b. Privasi, Insiden & WidgetKit

    private var desktopPrivacyTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                PrivacyGuardCard(viewModel: viewModel)
                WidgetPreviewCard(viewModel: viewModel)
                IncidentTimelineCard(viewModel: viewModel)
            }
            .padding(18)
        }
    }

    // MARK: - 7. Pengaturan

    private var desktopSettingsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Notifikasi & Ambang Batas")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Toggle("Aktifkan Notifikasi macOS", isOn: $viewModel.settings.notificationsEnabled)
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            Button("Tes Notifikasi") { viewModel.sendTestNotification() }
                                .buttonStyle(.bordered).controlSize(.small)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("Mode Notifikasi")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Picker("", selection: $viewModel.settings.notificationDensity) {
                                ForEach(NotificationDensityMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            Text(viewModel.settings.notificationDensity.subtitle)
                                .font(.system(size: 10.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .disabled(!viewModel.settings.notificationsEnabled)

                        Toggle("Suara hanya untuk peringatan kritis", isOn: $viewModel.settings.notificationSoundCriticalOnly)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled)

                        Divider().opacity(0.45)

                        Toggle("Peringatan SSD Penuh", isOn: $viewModel.settings.storageNotificationsEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled)

                        Toggle("Peringatan RAM & Swap Tinggi", isOn: $viewModel.settings.memoryNotificationsEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled)

                        Toggle("Notifikasi Memory Leak Watchdog", isOn: $viewModel.settings.memoryLeakNotifyEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled || !viewModel.settings.memoryWatchdogEnabled)

                        Divider().opacity(0.45)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Batas Peringatan SSD")
                                Spacer()
                                Text("\(Int(viewModel.settings.storageWarningPercent))%")
                                    .fontWeight(.bold)
                                    .foregroundColor(MacPulseTheme.warning)
                            }.font(.system(size: 11.5))
                            Slider(value: $viewModel.settings.storageWarningPercent, in: 50...95, step: 5)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Batas Peringatan Swap SSD")
                                Spacer()
                                Text(String(format: "%.0f GB", viewModel.settings.swapWarningGB))
                                    .fontWeight(.bold)
                                    .foregroundColor(MacPulseTheme.warning)
                            }.font(.system(size: 11.5))
                            Slider(value: $viewModel.settings.swapWarningGB, in: 2...12, step: 1)
                        }

                        Toggle("Ingatkan cabut charger di \(viewModel.settings.batteryHighThreshold)%", isOn: $viewModel.settings.batteryHighAlertEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled)
                        Toggle("Peringatan baterai rendah di \(viewModel.settings.batteryLowThreshold)%", isOn: $viewModel.settings.batteryLowAlertEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled)
                    }
                    .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Kustomisasi Menu Bar & Startup")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Pratinjau Langsung Menu Bar")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(MacPulseTheme.textSecondary)

                            let previewDark = isPreviewMode ? previewDarkAppearance : MenuBarStatusRenderer.isDarkAppearance(NSApp.effectiveAppearance)
                            let previewImg = MenuBarStatusRenderer.makeStatusImage(
                                items: viewModel.menuBarMetricItems(),
                                overallHealth: viewModel.overallHealth,
                                isAwakeActive: viewModel.isAwakeActive,
                                isFocusRunning: viewModel.isFocusRunning,
                                style: viewModel.settings.menuBarLayoutStyle,
                                forcedDarkAppearance: previewDark,
                                sparklineValues: viewModel.settings.menuBarShowSparkline ? viewModel.menuBarSparklineValues() : []
                            )

                            HStack {
                                Spacer(minLength: 0)
                                Image(nsImage: previewImg)
                                    .interpolation(.high)
                                Spacer(minLength: 0)
                            }
                            .frame(height: 30)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(previewDark ? Color(red: 0.14, green: 0.16, blue: 0.22) : Color.white.opacity(0.92))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .strokeBorder(previewDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 1)
                            )
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("Gaya Menu Bar")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Picker("", selection: $viewModel.settings.menuBarLayoutStyle) {
                                ForEach(MenuBarLayoutStyle.allCases) { style in
                                    Text(style.rawValue).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }

                        if viewModel.settings.menuBarLayoutStyle != .iconOnly {
                            LazyVGrid(
                                columns: [
                                    GridItem(.flexible(), alignment: .leading),
                                    GridItem(.flexible(), alignment: .leading)
                                ],
                                spacing: 8
                            ) {
                                Toggle("SSD Bebas", isOn: $viewModel.settings.menuBarShowSSD)
                                Toggle("RAM %", isOn: $viewModel.settings.menuBarShowRAM)
                                Toggle("CPU %", isOn: $viewModel.settings.menuBarShowCPU)
                                Toggle("Daya Watt", isOn: $viewModel.settings.menuBarShowWatt)
                                Toggle("Jaringan", isOn: $viewModel.settings.menuBarShowNetwork)
                                Toggle("Suhu °C", isOn: $viewModel.settings.menuBarShowTemp)
                            }
                            .font(.system(size: 11.5))

                            VStack(alignment: .leading, spacing: 5) {
                                Toggle("Mini-Sparkline Grafik di Menu Bar", isOn: $viewModel.settings.menuBarShowSparkline)
                                    .font(.system(size: 11.5, weight: .medium))
                                if viewModel.settings.menuBarShowSparkline {
                                    Picker("", selection: $viewModel.settings.menuBarSparklineSource) {
                                        ForEach(MenuBarSparklineSource.allCases) { src in
                                            Text(src.rawValue).tag(src)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                    .labelsHidden()
                                }
                            }
                        }

                        Divider().opacity(0.5)

                        Toggle("Deteksi Smart Anomaly Alerts (CPU/Swap/RAM)", isOn: $viewModel.settings.smartAnomalyAlertsEnabled)
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Toggle("Notifikasi Smart Anomaly macOS (ikuti Mode Notifikasi)", isOn: $viewModel.settings.smartAnomalyNotificationsEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notificationsEnabled || !viewModel.settings.smartAnomalyAlertsEnabled)

                        Divider().opacity(0.5)

                        Toggle("Notch Hover HUD (Dynamic Island tepi atas)", isOn: $viewModel.settings.notchHUDEnabled)
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Toggle("Tampilkan pil Notch HUD selalu ringkas", isOn: $viewModel.settings.notchHUDAlwaysCompact)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .disabled(!viewModel.settings.notchHUDEnabled)

                        Toggle("Memory Leak Watchdog & Peringatan Kebocoran RAM", isOn: $viewModel.settings.memoryWatchdogEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Toggle("Mode Hotspot (deteksi sedot kuota latar sensitif)", isOn: $viewModel.settings.hotspotQuotaModeEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Toggle("Profil Konteks Otomatis (Meeting / Coding / Hemat Daya)", isOn: $viewModel.settings.smartContextProfilesEnabled)
                            .font(.system(size: 11.5))
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Divider().opacity(0.5)

                        Toggle("Jalankan otomatis saat Mac dinyalakan (Login)", isOn: Binding(
                            get: { viewModel.launchAtLogin },
                            set: { viewModel.toggleLaunchAtLogin($0) }
                        ))
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Divider().opacity(0.5)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Onboarding & Demo Portofolio")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text("Jalankan wizard izin dan Quick Health Audit 5 detik.")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                            Spacer()
                            Button("Putar Ulang Audit") {
                                viewModel.replayOnboarding()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Divider().opacity(0.5)

                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundColor(MacPulseTheme.healthy)
                            Text("Kebijakan Pembersihan Aman: MacPulse tidak pernah menghapus file secara permanen atau otomatis. Tombol Trash hanya memindahkan item terpilih ke Trash setelah konfirmasi manual Anda, dan folder sistem/sensitif selalu dilindungi.")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                    }
                    .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
                }
                .frame(maxWidth: .infinity)
                }

                AutomationAndReportSettingsCard(viewModel: viewModel)
            }
            .padding(18)
        }
    }

    // MARK: - Trash Confirmation Modal & Helpers

    private func trashConfirmationOverlay(candidate: TrashCandidate) -> some View {
        ZStack {
            Color.black.opacity(0.45)
                .onTapGesture { viewModel.cancelMoveToTrash() }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "trash.circle.fill")
                        .font(.system(size: 26))
                        .foregroundColor(MacPulseTheme.critical)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pindahkan ke Trash?")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("\(candidate.kindLabel) · \(ByteFormatting.format(candidate.sizeBytes))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.warning)
                    }
                }

                Text(candidate.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Text(abbreviatedPath(candidate.path))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .lineLimit(2)

                Text("Item akan dipindahkan ke Trash macOS dan masih bisa dikembalikan (Put Back) jika diperlukan. Tekan Esc untuk membatalkan.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)

                HStack {
                    Spacer()
                    Button("Batal") {
                        viewModel.cancelMoveToTrash()
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                    Button("Pindah ke Trash") {
                        viewModel.confirmMoveToTrash()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.criticalSolidFill)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(18)
            .frame(width: 410)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 16, y: 6)
        }
        .onExitCommand { viewModel.cancelMoveToTrash() }
    }

    private func batchTrashConfirmationOverlay(candidate: BatchTrashCandidate) -> some View {
        ZStack {
            Color.black.opacity(0.45)
                .onTapGesture { viewModel.cancelBatchMoveToTrash() }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "trash.circle.fill")
                        .font(.system(size: 26))
                        .foregroundColor(MacPulseTheme.critical)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pindahkan \(candidate.items.count) Item ke Trash?")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("Total ukuran: \(ByteFormatting.format(candidate.totalBytes))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.warning)
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(candidate.items.prefix(5))) { item in
                        HStack {
                            Text(item.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text(ByteFormatting.format(item.sizeBytes))
                                .font(.system(size: 11, weight: .bold).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                    }
                    if candidate.items.count > 5 {
                        Text("+\(candidate.items.count - 5) item lainnya")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )

                Text("Seluruh item akan dipindahkan ke Trash macOS dan masih dapat dikembalikan (Put Back). Tekan Esc untuk membatalkan.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)

                HStack {
                    Spacer()
                    Button("Batal") {
                        viewModel.cancelBatchMoveToTrash()
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                    Button("Pindahkan ke Trash") {
                        viewModel.confirmBatchMoveToTrash()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.criticalSolidFill)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(18)
            .frame(width: 430)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 16, y: 6)
        }
        .onExitCommand { viewModel.cancelBatchMoveToTrash() }
    }

    private func killPortConfirmationOverlay(candidate: KillPortCandidate) -> some View {
        ZStack {
            Color.black.opacity(0.45)
                .onTapGesture { viewModel.cancelKillPort() }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "stop.circle.fill")
                        .font(.system(size: 26))
                        .foregroundColor(MacPulseTheme.critical)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hentikan Proses Port :\(String(candidate.port))?")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("\(candidate.processName) · PID \(String(candidate.pid))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.warning)
                    }
                }

                Text("MacPulse akan mengirim sinyal SIGTERM agar proses ditutup secara normal dan port :\(String(candidate.port)) bebas kembali.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)

                HStack {
                    Spacer()
                    Button("Batal") {
                        viewModel.cancelKillPort()
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                    Button("Hentikan Proses") {
                        viewModel.confirmKillPort()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.criticalSolidFill)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(18)
            .frame(width: 400)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 16, y: 6)
        }
        .onExitCommand { viewModel.cancelKillPort() }
    }

    private func deleteSimulatorConfirmationOverlay(sim: XcodeSimulatorItem) -> some View {
        ZStack {
            Color.black.opacity(0.45)
                .onTapGesture { viewModel.cancelDeleteSimulator() }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "iphone.slash")
                        .font(.system(size: 24))
                        .foregroundColor(MacPulseTheme.critical)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hapus Xcode Simulator?")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("\(sim.name) (\(sim.runtimeName)) · \(ByteFormatting.format(sim.sizeBytes))")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.warning)
                    }
                }

                Text("Perintah xcrun simctl delete akan menghapus perangkat simulator ini dan membebaskan ruang penyimpanannya.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)

                HStack {
                    Spacer()
                    Button("Batal") {
                        viewModel.cancelDeleteSimulator()
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                    Button("Hapus Simulator") {
                        viewModel.confirmDeleteSimulator()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.criticalSolidFill)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(18)
            .frame(width: 420)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 16, y: 6)
        }
        .onExitCommand { viewModel.cancelDeleteSimulator() }
    }

    private func statusStateCard(
        icon: String,
        iconColor: Color,
        title: String,
        detail: String,
        actionLabel: String?,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(iconColor)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(MacPulseTheme.textPrimary)
            Text(detail)
                .font(.system(size: 11))
                .foregroundColor(MacPulseTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            if let actionLabel {
                Button(actionLabel, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.accentSolidFill)
                    .controlSize(.small)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func statBox(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundColor(MacPulseTheme.textSecondary)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
    }

    @ViewBuilder
    private func desktopProcessIcon(proc: ProcessMemoryItem, size: CGFloat) -> some View {
        if let appIcon = NSRunningApplication(processIdentifier: proc.pid)?.icon {
            Image(nsImage: appIcon)
                .resizable()
                .frame(width: size, height: size)
                .cornerRadius(4)
        } else {
            Image(systemName: proc.isUserApp ? "app.fill" : "gearshape.fill")
                .font(.system(size: size * 0.72))
                .foregroundColor(proc.isUserApp ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                .frame(width: size, height: size)
        }
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
