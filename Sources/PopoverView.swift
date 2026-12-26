import SwiftUI
import AppKit

struct PopoverView: View {
    @ObservedObject var viewModel: MacPulseViewModel
    var isPreviewMode: Bool = false
    var previewDarkAppearance: Bool = true
    var onOpenDesktop: () -> Void = {}

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topHeader
                customTabBar
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)

                Divider()
                    .opacity(0.6)

                Group {
                    switch viewModel.selectedTab {
                    case .overview:
                        overviewTab
                    case .storage:
                        storageTab
                    case .memory:
                        memoryTab
                    case .battery:
                        batteryTab
                    case .awake:
                        awakeTab
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()
                    .opacity(0.6)
                footerBar
            }

            if let toast = viewModel.statusMessage {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(MacPulseTheme.healthy)
                    Text(toast)
                        .font(.caption.weight(.medium))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .strokeBorder(MacPulseTheme.border, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.16), radius: 6, y: 2)
                .padding(.bottom, 42)
            }
        }
        .frame(width: 440, height: 610)
        .background(popoverBackground)
        .clipped()
    }

    @ViewBuilder
    private var popoverBackground: some View {
        if isPreviewMode {
            AmbientAuroraBackdrop(healthLevel: viewModel.overallHealth)
        } else {
            ZStack {
                VisualEffectBackground(material: .popover, blendingMode: .behindWindow)
                AmbientAuroraBackdrop(healthLevel: viewModel.overallHealth)
                    .opacity(0.55)
            }
        }
    }

    private var topHeader: some View {
        let level = viewModel.overallHealth
        let hasContextPill = viewModel.smartContextState.activeProfile != .normal
        let hasAwakePill = !hasContextPill && viewModel.isAwakeActive

        return HStack(spacing: 10) {
            MacPulseBrandMark(size: 34)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("MacPulse")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: 3) {
                        Image(systemName: level == .healthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 8.5, weight: .semibold))
                        Text(level.label)
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                            .fill(level.softFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                            .strokeBorder(level.strokeColor.opacity(0.28), lineWidth: 0.7)
                    )
                    .foregroundColor(level.onSoftColor)
                }

                HStack(spacing: 5) {
                    if let mem = viewModel.memorySnapshot, let disk = viewModel.diskSnapshot {
                        let hwText = (hasContextPill || hasAwakePill)
                            ? "\(ByteFormatting.formatGBCompact(mem.totalBytes)) · \(ByteFormatting.formatGBCompact(disk.totalBytes))"
                            : "RAM \(ByteFormatting.formatGBCompact(mem.totalBytes)) · SSD \(ByteFormatting.formatGBCompact(disk.totalBytes))"
                        Text(hwText)
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    } else {
                        Text("Memeriksa telemetri...")
                            .font(.system(size: 10))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                    }

                    if hasContextPill {
                        HStack(spacing: 2.5) {
                            Image(systemName: viewModel.smartContextState.activeProfile.systemImage)
                                .font(.system(size: 8, weight: .semibold))
                            Text(viewModel.smartContextState.activeProfile.rawValue)
                                .font(.system(size: 8.5, weight: .semibold))
                        }
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule().fill(MacPulseTheme.accentSoftFill)
                        )
                        .overlay(
                            Capsule().strokeBorder(MacPulseTheme.accentStroke.opacity(0.22), lineWidth: 0.6)
                        )
                        .foregroundColor(MacPulseTheme.accentOnSoft)
                    } else if hasAwakePill {
                        HStack(spacing: 2.5) {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.system(size: 8))
                            if let rem = viewModel.awakeRemainingSeconds {
                                Text(ByteFormatting.formatDuration(seconds: rem))
                                    .font(.system(size: 8.5, weight: .semibold).monospacedDigit())
                            } else {
                                Text("Awake")
                                    .font(.system(size: 8.5, weight: .semibold))
                            }
                        }
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule().fill(MacPulseTheme.accentSoftFill)
                        )
                        .overlay(
                            Capsule().strokeBorder(MacPulseTheme.accentStroke.opacity(0.22), lineWidth: 0.6)
                        )
                        .foregroundColor(MacPulseTheme.accentOnSoft)
                    }
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Button {
                    onOpenDesktop()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "macwindow")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Desktop")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .fill(MacPulseTheme.accentSoftFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .strokeBorder(MacPulseTheme.accentStroke.opacity(0.30), lineWidth: 0.85)
                    )
                    .foregroundColor(MacPulseTheme.accentOnSoft)
                }
                .buttonStyle(InteractiveTileButtonStyle())
                .help("Buka MacPulse Desktop Suite")
                .accessibilityLabel("Buka Dashboard Desktop")

                Button {
                    viewModel.refreshAll(forceHistoryLog: true)
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .fill(MacPulseTheme.popoverCard)
                            .frame(width: 28, height: 28)
                        if viewModel.isScanningFolders {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .strokeBorder(MacPulseTheme.border, lineWidth: 0.8)
                    )
                }
                .buttonStyle(InteractiveTileButtonStyle())
                .help("Refresh seluruh telemetri & folder")
                .accessibilityLabel("Refresh seluruh telemetri")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 9)
    }

    private var customTabBar: some View {
        HStack(spacing: 3) {
            ForEach(MainTab.allCases) { tab in
                let isSelected = viewModel.selectedTab == tab
                Button {
                    viewModel.selectedTab = tab
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 10, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 2)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .fill(isSelected ? MacPulseTheme.card : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .strokeBorder(isSelected ? MacPulseTheme.specularBorderGradient : LinearGradient(colors: [.clear, .clear], startPoint: .top, endPoint: .bottom), lineWidth: 0.85)
                    )
                    .shadow(color: isSelected ? MacPulseTheme.cardShadow : Color.clear, radius: 3, y: 1)
                    .foregroundColor(isSelected ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            if viewModel.isScanningFolders {
                ProgressView()
                    .controlSize(.mini)
                Text("Memindai folder...")
                    .font(.system(size: 10.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
            } else if let last = viewModel.lastLivePoll ?? viewModel.lastDiskCheck {
                Text("Diperbarui \(last.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
            } else {
                Text("Pemantauan siap")
                    .font(.system(size: 10.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }

            Spacer()

            Button("Keluar") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundColor(MacPulseTheme.textSecondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Tab 1: Ringkasan

    private var overviewTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                popoverHeroScoreCard
                popoverControlGrid
                systemStripCard
                activeAlertsCard
                topHighlightsCard
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private var popoverHeroScoreCard: some View {
        let lvl = viewModel.overallHealth
        let score = viewModel.liveHealthScore
        let arcPrimary = lvl == .healthy ? MacPulseTheme.healthyStroke : (lvl == .warning ? MacPulseTheme.warningStroke : MacPulseTheme.criticalStroke)
        let arcSecondary = lvl == .healthy ? MacPulseTheme.accentStroke : (lvl == .warning ? MacPulseTheme.criticalStroke : Color(red: 0.96, green: 0.45, blue: 0.30))

        return HStack(spacing: 14) {
            ArcScoreGauge(
                size: 76,
                lineWidth: 7,
                progress: Double(score) / 100.0,
                accentColor: arcPrimary,
                secondaryColor: arcSecondary,
                centerText: "\(score)",
                subtitle: "SKOR",
                centerFontSize: 21
            )

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(viewModel.liveHealthSummaryText)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)

                    Spacer(minLength: 4)

                    if let cpu = viewModel.cpuSnapshot {
                        Text("CPU \(String(format: "%.0f%%", cpu.totalPercent))")
                            .font(.system(size: 9.5, weight: .semibold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(MacPulseTheme.controlFill))
                    }
                }

                HStack(spacing: 5) {
                    if let d = viewModel.diskSnapshot {
                        Text("SSD \(ByteFormatting.formatGBCompact(d.rawFreeBytes))")
                            .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                            .foregroundColor(d.healthLevel(settings: viewModel.settings).onSoftColor)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(d.healthLevel(settings: viewModel.settings).softFill))
                    }
                    if let m = viewModel.memorySnapshot {
                        Text("RAM \(String(format: "%.0f%%", m.usedPercent))")
                            .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                            .foregroundColor(m.healthLevel(settings: viewModel.settings).onSoftColor)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(m.healthLevel(settings: viewModel.settings).softFill))
                    }
                    if let b = viewModel.batterySnapshot, b.isAvailable {
                        let bLvl = b.healthLevel(settings: viewModel.settings)
                        Text("Bat \(b.chargePercent)%")
                            .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                            .foregroundColor(bLvl.onSoftColor)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(bLvl.softFill))
                    }
                }

                HStack(spacing: 6) {
                    Button {
                        onOpenDesktop()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Buka Dashboard")
                        }
                        .font(.system(size: 10.5, weight: .bold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(MacPulseTheme.accentGradient)
                        )
                        .foregroundColor(.white)
                    }
                    .buttonStyle(InteractiveTileButtonStyle())

                    Button {
                        viewModel.selectedTab = .storage
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "internaldrive")
                                .font(.system(size: 9.5, weight: .semibold))
                            Text("Storage")
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(MacPulseTheme.border, lineWidth: 0.75)
                        )
                        .foregroundColor(MacPulseTheme.textPrimary)
                    }
                    .buttonStyle(InteractiveTileButtonStyle())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .mpHeroCard(tint: arcPrimary, padding: 12, cornerRadius: 14)
    }

    private var popoverControlGrid: some View {
        let batt = viewModel.batterySnapshot
        return LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
            spacing: 8
        ) {
            Button {
                if viewModel.isAwakeActive {
                    viewModel.stopAwake(reason: "Keep-Awake dimatikan.")
                } else {
                    viewModel.startAwake(durationMinutes: 60)
                }
            } label: {
                popoverControlTile(
                    icon: viewModel.isAwakeActive ? "cup.and.saucer.fill" : "moon.zzz.fill",
                    title: viewModel.isAwakeActive ? "Awake Aktif" : "Keep-Awake",
                    subtitle: viewModel.isAwakeActive
                        ? (viewModel.awakeRemainingSeconds != nil ? ByteFormatting.formatDuration(seconds: viewModel.awakeRemainingSeconds!) : "Aktif")
                        : "1 Jam",
                    tint: MacPulseTheme.accentStroke,
                    isActive: viewModel.isAwakeActive,
                    showChevron: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())

            Button {
                viewModel.selectedTab = .storage
            } label: {
                popoverControlTile(
                    icon: "internaldrive.fill",
                    title: "Storage SSD",
                    subtitle: viewModel.diskSnapshot.map { "\(String(format: "%.0f%%", $0.usedPercent)) · \(ByteFormatting.formatGBCompact($0.rawFreeBytes))" } ?? "-",
                    tint: viewModel.diskSnapshot?.healthLevel(settings: viewModel.settings).strokeColor ?? MacPulseTheme.accentStroke,
                    isActive: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())

            Button {
                viewModel.selectedTab = .memory
            } label: {
                popoverControlTile(
                    icon: "memorychip.fill",
                    title: "Memori RAM",
                    subtitle: viewModel.memorySnapshot.map { "Sisa \(ByteFormatting.format($0.freeBytes))" } ?? "-",
                    tint: viewModel.memorySnapshot?.healthLevel(settings: viewModel.settings).strokeColor ?? MacPulseTheme.healthyStroke,
                    isActive: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())

            Button {
                viewModel.selectedTab = .battery
            } label: {
                popoverControlTile(
                    icon: batt?.isCharging == true ? "bolt.fill" : "battery.75percent",
                    title: "Baterai",
                    subtitle: batt?.isAvailable == true ? "\(batt!.chargePercent)% · \(ByteFormatting.formatWatts(batt!.watts))" : "Adaptor AC",
                    tint: batt?.healthLevel(settings: viewModel.settings).strokeColor ?? MacPulseTheme.healthyStroke,
                    isActive: false
                )
            }
            .buttonStyle(InteractiveTileButtonStyle())
        }
    }

    private func popoverControlTile(
        icon: String,
        title: String,
        subtitle: String,
        tint: Color,
        isActive: Bool,
        showChevron: Bool = true
    ) -> some View {
        HStack(spacing: 8.5) {
            ZStack {
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(isActive ? Color.white.opacity(0.22) : tint.opacity(0.16))
                    .frame(width: 28, height: 28)
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(isActive ? .white : tint)
            }
            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(isActive ? .white : MacPulseTheme.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .foregroundColor(isActive ? Color.white.opacity(0.86) : MacPulseTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 2)
            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textSecondary.opacity(0.45))
            } else if isActive {
                Circle()
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 6, height: 6)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(isActive ? AnyShapeStyle(MacPulseTheme.accentGradient) : AnyShapeStyle(MacPulseTheme.popoverCard))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(
                    isActive ? AnyShapeStyle(Color.white.opacity(0.28)) : AnyShapeStyle(MacPulseTheme.specularBorderGradient),
                    lineWidth: 0.85
                )
        )
        .shadow(
            color: isActive ? Color(red: 0.31, green: 0.28, blue: 0.90).opacity(0.28) : MacPulseTheme.cardShadow,
            radius: isActive ? 7 : 3,
            y: isActive ? 2 : 1
        )
    }

    private var threePillarCard: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.selectedTab = .storage
            } label: {
                VStack(spacing: 5) {
                    if let disk = viewModel.diskSnapshot {
                        let lvl = disk.healthLevel(settings: viewModel.settings)
                        let purgeRatio = disk.totalBytes > 0 ? Double(disk.purgeableBytes) / Double(disk.totalBytes) : 0
                        CircularMetricGauge(
                            size: 70,
                            lineWidth: 6.5,
                            progress: disk.usedPercent / 100.0,
                            secondaryRatio: purgeRatio,
                            accentColor: lvl.strokeColor,
                            centerText: String(format: "%.0f%%", disk.usedPercent),
                            subtitle: "SSD",
                            centerFontSize: 15.5
                        )
                        Text(ByteFormatting.format(disk.rawFreeBytes))
                            .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                        Text("Sisa nyata")
                            .font(.system(size: 9.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    } else {
                        ProgressView().frame(height: 70)
                        Text("SSD").font(.caption2)
                    }
                }
                .frame(maxWidth: .infinity)
                .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
            }
            .buttonStyle(InteractiveTileButtonStyle())
            .accessibilityLabel("Buka tab Storage")

            Button {
                viewModel.selectedTab = .memory
            } label: {
                VStack(spacing: 5) {
                    if let mem = viewModel.memorySnapshot {
                        let lvl = mem.healthLevel(settings: viewModel.settings)
                        CircularMetricGauge(
                            size: 70,
                            lineWidth: 6.5,
                            progress: mem.usedPercent / 100.0,
                            accentColor: lvl.strokeColor,
                            centerText: String(format: "%.0f%%", mem.usedPercent),
                            subtitle: "RAM",
                            centerFontSize: 15.5
                        )
                        Text(ByteFormatting.format(mem.freeBytes))
                            .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                        Text("Pressure: \(mem.pressure.label)")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(mem.pressure.color)
                            .lineLimit(1)
                    } else {
                        ProgressView().frame(height: 70)
                        Text("RAM").font(.caption2)
                    }
                }
                .frame(maxWidth: .infinity)
                .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
            }
            .buttonStyle(InteractiveTileButtonStyle())
            .accessibilityLabel("Buka tab RAM")

            Button {
                viewModel.selectedTab = .battery
            } label: {
                VStack(spacing: 5) {
                    if let batt = viewModel.batterySnapshot, batt.isAvailable {
                        let lvl = batt.healthLevel(settings: viewModel.settings)
                        CircularMetricGauge(
                            size: 70,
                            lineWidth: 6.5,
                            progress: Double(batt.chargePercent) / 100.0,
                            accentColor: batt.isCharging ? MacPulseTheme.healthyStroke : lvl.strokeColor,
                            centerText: "\(batt.chargePercent)%",
                            subtitle: batt.isCharging ? "Cas" : "Baterai",
                            centerFontSize: 15.5
                        )
                        Text(ByteFormatting.formatWatts(batt.watts))
                            .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(batt.watts >= 0 ? MacPulseTheme.healthy : MacPulseTheme.textPrimary)
                            .lineLimit(1)
                        Text(batt.isPluggedIn ? "Terhubung daya" : ByteFormatting.formatMinutes(batt.timeRemainingMinutes))
                            .font(.system(size: 9.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                    } else {
                        CircularMetricGauge(
                            size: 70,
                            lineWidth: 6.5,
                            progress: 1.0,
                            accentColor: MacPulseTheme.neutralSlate,
                            centerText: "AC",
                            subtitle: "Daya",
                            centerFontSize: 15.5
                        )
                        Text("Adaptor")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text("Baterai N/A")
                            .font(.system(size: 9.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
            }
            .buttonStyle(InteractiveTileButtonStyle())
            .accessibilityLabel("Buka tab Baterai")
        }
    }

    private var systemStripCard: some View {
        HStack(spacing: 0) {
            let thermal = viewModel.memorySnapshot?.thermal ?? .nominal
            overviewStatCell(
                title: "Thermal",
                value: thermal.label,
                color: thermal.color
            )
            Divider().frame(height: 26).opacity(0.6)
            let swapBytes = viewModel.memorySnapshot?.swapUsedBytes ?? 0
            overviewStatCell(
                title: "Swap SSD",
                value: ByteFormatting.format(swapBytes),
                color: Double(swapBytes) / 1e9 >= viewModel.settings.swapWarningGB ? MacPulseTheme.warning : MacPulseTheme.textPrimary
            )
            Divider().frame(height: 26).opacity(0.6)
            let healthPct = viewModel.batterySnapshot?.isAvailable == true ? "\(viewModel.batterySnapshot!.healthPercent)%" : "-"
            overviewStatCell(
                title: "Kesehatan Bat.",
                value: healthPct,
                color: MacPulseTheme.healthy
            )
            Divider().frame(height: 26).opacity(0.6)
            let snapCount = viewModel.diskSnapshot?.apfsSnapshotCount ?? 0
            overviewStatCell(
                title: "Snapshots",
                value: "\(snapCount)",
                color: snapCount > 0 ? MacPulseTheme.warning : MacPulseTheme.textSecondary
            )
        }
        .mpPopoverCard(padding: 9, cornerRadius: 13)
    }

    private func overviewStatCell(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var quickAwakeStrip: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(viewModel.isAwakeActive ? MacPulseTheme.accentSoftFill : MacPulseTheme.controlFill)
                    .frame(width: 28, height: 28)
                Image(systemName: viewModel.isAwakeActive ? "cup.and.saucer.fill" : "moon.zzz.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(viewModel.isAwakeActive ? MacPulseTheme.accentOnSoft : MacPulseTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(viewModel.isAwakeActive ? "Keep-Awake Aktif" : "Mode Tidur Normal")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                if viewModel.isAwakeActive {
                    if let rem = viewModel.awakeRemainingSeconds {
                        Text("Sisa \(ByteFormatting.formatDuration(seconds: rem)) · \(viewModel.awakeMode.label)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(MacPulseTheme.accent)
                    } else {
                        Text("Tanpa batas · \(viewModel.awakeMode.label)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(MacPulseTheme.accent)
                    }
                } else {
                    Text("Cegah Mac tidur saat build atau download")
                        .font(.system(size: 10))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if viewModel.isAwakeActive {
                Button("Matikan") {
                    viewModel.stopAwake(reason: "Keep-Awake dimatikan.")
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.mini)
            } else {
                HStack(spacing: 4) {
                    Button("30m") { viewModel.startAwake(durationMinutes: 30) }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    Button("1j") { viewModel.startAwake(durationMinutes: 60) }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    Button("∞") { viewModel.startAwake(durationMinutes: nil) }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .accessibilityLabel("Keep-Awake tanpa batas waktu")
                }
            }
        }
        .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
    }

    @ViewBuilder
    private var activeAlertsCard: some View {
        let alerts = collectOverviewAlerts()
        if !alerts.isEmpty {
            VStack(spacing: 6) {
                ForEach(alerts, id: \.title) { alert in
                    HStack(spacing: 9) {
                        Image(systemName: alert.icon)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(alert.textColor)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(alert.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                                .lineLimit(1)
                            Text(alert.subtitle)
                                .font(.system(size: 10))
                                .foregroundColor(MacPulseTheme.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 6)
                        Button {
                            viewModel.selectedTab = alert.targetTab
                        } label: {
                            Text("Cek")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(alert.textColor)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(alert.strokeColor.opacity(0.16))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(alert.softFill.opacity(0.92))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(alert.strokeColor.opacity(0.25), lineWidth: 0.8)
                    )
                }
            }
        }
    }

    private struct OverviewAlert {
        let title: String
        let subtitle: String
        let icon: String
        let textColor: Color
        let strokeColor: Color
        let softFill: Color
        let targetTab: MainTab
    }

    private func collectOverviewAlerts() -> [OverviewAlert] {
        var list: [OverviewAlert] = []
        if let disk = viewModel.diskSnapshot, disk.usedPercent >= viewModel.settings.storageWarningPercent {
            let pct = String(format: "%.0f%%", disk.usedPercent)
            let lvl = disk.healthLevel(settings: viewModel.settings)
            list.append(OverviewAlert(
                title: "Penyimpanan SSD \(pct) Terpakai",
                subtitle: "Sisa nyata \(ByteFormatting.format(disk.rawFreeBytes)). Periksa folder terbesar.",
                icon: "externaldrive.badge.exclamationmark",
                textColor: lvl.onSoftColor,
                strokeColor: lvl.strokeColor,
                softFill: lvl.softFill,
                targetTab: .storage
            ))
        }
        if let batt = viewModel.batterySnapshot, batt.isAvailable {
            if viewModel.settings.batteryHighAlertEnabled && batt.isPluggedIn && batt.chargePercent >= viewModel.settings.batteryHighThreshold {
                list.append(OverviewAlert(
                    title: "Baterai Sudah \(batt.chargePercent)%",
                    subtitle: "Disarankan cabut charger untuk menjaga umur sel baterai.",
                    icon: "bolt.batteryblock.fill",
                    textColor: MacPulseTheme.warningOnSoft,
                    strokeColor: MacPulseTheme.warningStroke,
                    softFill: MacPulseTheme.warningSoftFill,
                    targetTab: .battery
                ))
            } else if viewModel.settings.batteryLowAlertEnabled && !batt.isPluggedIn && batt.chargePercent <= viewModel.settings.batteryLowThreshold {
                list.append(OverviewAlert(
                    title: "Baterai Rendah (\(batt.chargePercent)%)",
                    subtitle: "Segera hubungkan charger.",
                    icon: "battery.25percent",
                    textColor: MacPulseTheme.critical,
                    strokeColor: MacPulseTheme.criticalStroke,
                    softFill: MacPulseTheme.criticalSoftFill,
                    targetTab: .battery
                ))
            }
        }
        if let mem = viewModel.memorySnapshot, mem.healthLevel(settings: viewModel.settings) != .healthy {
            let lvl = mem.healthLevel(settings: viewModel.settings)
            list.append(OverviewAlert(
                title: "Tekanan RAM \(mem.pressure.label) · Swap \(ByteFormatting.format(mem.swapUsedBytes))",
                subtitle: "Swap ikut memakai ruang SSD. Cek aplikasi boros RAM.",
                icon: "memorychip.fill",
                textColor: lvl.onSoftColor,
                strokeColor: lvl.strokeColor,
                softFill: lvl.softFill,
                targetTab: .memory
            ))
        }
        return Array(list.prefix(2))
    }

    private var topHighlightsCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Sorotan Pemakaian Terbesar")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(MacPulseTheme.textPrimary)

            VStack(spacing: 0) {
                if let topFolder = viewModel.folders.first {
                    HStack(spacing: 9) {
                        ZStack {
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                                .frame(width: 26, height: 26)
                            Image(systemName: topFolder.category.systemImage)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(topFolder.category.tintColor)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Folder: \(topFolder.name)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                                .lineLimit(1)
                            Text(abbreviatedPath(topFolder.path))
                                .font(.system(size: 10))
                                .foregroundColor(MacPulseTheme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text(ByteFormatting.format(topFolder.sizeBytes))
                            .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Button {
                            viewModel.revealInFinder(path: topFolder.path)
                        } label: {
                            Image(systemName: "arrow.up.forward.square")
                                .font(.system(size: 12))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Buka \(topFolder.name) di Finder")
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                }

                if viewModel.folders.first != nil && viewModel.topProcesses.first != nil {
                    Divider().padding(.leading, 46).opacity(0.5)
                }

                if let topProc = viewModel.topProcesses.first {
                    HStack(spacing: 9) {
                        processIconView(proc: topProc, size: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("RAM: \(topProc.name)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                                .lineLimit(1)
                            Text("PID \(String(topProc.pid))")
                                .font(.system(size: 10))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        Spacer(minLength: 8)
                        Text(ByteFormatting.format(topProc.memoryBytes))
                            .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Button {
                            viewModel.selectedTab = .memory
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Lihat rincian RAM")
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(MacPulseTheme.popoverCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 0.8)
            )
            .shadow(color: MacPulseTheme.cardShadow, radius: 4, x: 0, y: 1)
        }
    }

    // MARK: - Tab 2: Storage

    private var storageTab: some View {
        VStack(spacing: 0) {
            if let snap = viewModel.diskSnapshot {
                storageHeroCard(snap: snap)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
            }

            HStack(spacing: 3) {
                ForEach(StorageSubTab.allCases) { sub in
                    let active = viewModel.storageSubTab == sub
                    Button {
                        viewModel.storageSubTab = sub
                    } label: {
                        Text(sub.rawValue)
                            .font(.system(size: 11, weight: active ? .semibold : .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(active ? MacPulseTheme.card : Color.clear)
                            )
                            .foregroundColor(active ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.controlFill)
            )
            .padding(.horizontal, 14)
            .padding(.bottom, 6)

            Group {
                switch viewModel.storageSubTab {
                case .culprits:
                    culpritsSubView
                case .history:
                    historySubView
                case .actions:
                    storageActionsSubView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func storageHeroCard(snap: DiskSnapshot) -> some View {
        let lvl = snap.healthLevel(settings: viewModel.settings)
        let purgeRatio = snap.totalBytes > 0 ? Double(snap.purgeableBytes) / Double(snap.totalBytes) : 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                CircularMetricGauge(
                    size: 74,
                    lineWidth: 7,
                    progress: snap.usedPercent / 100.0,
                    secondaryRatio: purgeRatio,
                    accentColor: lvl.strokeColor,
                    centerText: String(format: "%.0f%%", snap.usedPercent),
                    subtitle: "terpakai",
                    centerFontSize: 17
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text("Sisa Ruang Nyata: \(ByteFormatting.format(snap.rawFreeBytes))")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("Terpakai \(ByteFormatting.format(snap.usedBytes)) · Purgeable \(ByteFormatting.format(snap.purgeableBytes))")
                        .font(.system(size: 10.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                    Text("APFS Local Snapshots: \(snap.apfsSnapshotCount)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(snap.apfsSnapshotCount > 0 ? MacPulseTheme.warning : MacPulseTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }

            CategoryStorageBar(snapshot: snap, folders: viewModel.folders)
        }
        .mpPopoverCard(padding: 11, cornerRadius: MacPulseTheme.Radius.card)
    }

    private var culpritsSubView: some View {
        let items = filteredAndSortedFolders()
        let globalMaxBytes = max(1, viewModel.folders.map(\.sizeBytes).max() ?? 1)

        return VStack(spacing: 7) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    TextField("Cari folder atau aplikasi...", text: $viewModel.folderSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                    if !viewModel.folderSearchQuery.isEmpty {
                        Button {
                            viewModel.folderSearchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Bersihkan pencarian folder")
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )

                HStack(spacing: 2) {
                    ForEach(FolderSortMode.allCases) { mode in
                        let active = viewModel.sortMode == mode
                        Button {
                            viewModel.sortMode = mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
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
            }
            .padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    categoryChip(nil, title: "Semua", color: MacPulseTheme.accent, count: viewModel.folders.count)
                    ForEach(FolderCategory.allCases) { cat in
                        let count = viewModel.folders.filter { $0.category == cat }.count
                        if count > 0 {
                            categoryChip(cat, title: cat.displayName, color: cat.tintColor, count: count)
                        }
                    }
                }
                .padding(.horizontal, 14)
            }

            if items.isEmpty {
                VStack(spacing: 8) {
                    if viewModel.isScanningFolders {
                        ProgressView()
                        Text("Sedang memindai direktori penyimpanan...")
                            .font(.caption)
                            .foregroundColor(MacPulseTheme.textSecondary)
                    } else {
                        Text("Tidak ada folder yang cocok dengan filter saat ini.")
                            .font(.caption)
                            .foregroundColor(MacPulseTheme.textSecondary)
                        Button("Reset Filter") {
                            viewModel.selectedCategory = nil
                            viewModel.folderSearchQuery = ""
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(items) { item in
                            folderRowCard(item, maxBytes: globalMaxBytes)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                }
            }
        }
    }

    private func categoryChip(_ category: FolderCategory?, title: String, color: Color, count: Int) -> some View {
        let isSelected = viewModel.selectedCategory == category
        return Button {
            viewModel.selectedCategory = category
        } label: {
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(isSelected ? MacPulseTheme.accentOnSoft : color)
                    .frame(width: 6, height: 6)
                Text("\(title) (\(count))")
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(isSelected ? MacPulseTheme.accentSoftFill : MacPulseTheme.controlFill)
            )
            .foregroundColor(isSelected ? MacPulseTheme.accentOnSoft : MacPulseTheme.textPrimary)
        }
        .buttonStyle(.plain)
    }

    private func filteredAndSortedFolders() -> [FolderItem] {
        let query = viewModel.folderSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = viewModel.folders.filter { item in
            let matchesCat = (viewModel.selectedCategory == nil || item.category == viewModel.selectedCategory)
            if !matchesCat { return false }
            if query.isEmpty { return true }
            if item.name.lowercased().contains(query) || item.path.lowercased().contains(query) {
                return true
            }
            return item.subfolders.contains { $0.name.lowercased().contains(query) }
        }

        switch viewModel.sortMode {
        case .largest:
            return filtered.sorted { $0.sizeBytes > $1.sizeBytes }
        case .growing:
            return filtered.sorted {
                if $0.deltaBytes != $1.deltaBytes {
                    return $0.deltaBytes > $1.deltaBytes
                }
                return $0.sizeBytes > $1.sizeBytes
            }
        }
    }

    private func folderRowCard(_ item: FolderItem, maxBytes: Int64) -> some View {
        let isExpanded = viewModel.expandedFolderIDs.contains(item.id)
        let ratio = min(1.0, max(0.03, Double(item.sizeBytes) / Double(max(1, maxBytes))))

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                        .frame(width: 28, height: 28)
                    Image(systemName: item.category.systemImage)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(item.category.tintColor)
                }

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(item.name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                        if item.isPartialScan {
                            Text("parsial")
                                .font(.system(size: 9))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                        .fill(MacPulseTheme.controlFill)
                                )
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                    }
                    Text(abbreviatedPath(item.path))
                        .font(.system(size: 10))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(ByteFormatting.format(item.sizeBytes))
                        .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textPrimary)
                    if item.deltaBytes != 0 {
                        Text(ByteFormatting.formatSignedDelta(item.deltaBytes))
                            .font(.system(size: 9.5, weight: .semibold).monospacedDigit())
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(item.deltaBytes > 0 ? MacPulseTheme.warningSoftFill : MacPulseTheme.healthySoftFill)
                            )
                            .foregroundColor(item.deltaBytes > 0 ? MacPulseTheme.warning : MacPulseTheme.healthy)
                    }
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(MacPulseTheme.controlFill)
                    Capsule()
                        .fill(item.category.tintColor)
                        .frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 4)

            HStack(spacing: 6) {
                if !item.subfolders.isEmpty {
                    Button {
                        if isExpanded {
                            viewModel.expandedFolderIDs.remove(item.id)
                        } else {
                            viewModel.expandedFolderIDs.insert(item.id)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                            Text("Subfolder (\(item.subfolders.count))")
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .foregroundColor(MacPulseTheme.accent)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(item.category.displayName)
                        .font(.system(size: 10))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()

                Button("Salin Path") {
                    viewModel.copyToClipboard(item.path, label: "Path")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button("Finder") {
                    viewModel.revealInFinder(path: item.path)
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.mini)
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.safetyNote)
                        .font(.system(size: 10))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .padding(7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )

                    if !item.subfolders.isEmpty {
                        let subMax = max(1, item.subfolders.first?.sizeBytes ?? 1)
                        VStack(spacing: 5) {
                            ForEach(item.subfolders) { sub in
                                let subRatio = min(1.0, max(0.04, Double(sub.sizeBytes) / Double(subMax)))
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(sub.name)
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(ByteFormatting.format(sub.sizeBytes))
                                                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(MacPulseTheme.controlFill)
                                                Capsule()
                                                    .fill(item.category.tintColor)
                                                    .frame(width: geo.size.width * subRatio)
                                            }
                                        }
                                        .frame(height: 3)
                                    }

                                    Button {
                                        viewModel.revealInFinder(path: sub.path)
                                    } label: {
                                        Image(systemName: "arrow.up.forward.square")
                                            .font(.system(size: 11))
                                            .foregroundColor(MacPulseTheme.accent)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Buka subfolder \(sub.name) di Finder")
                                }
                            }
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
    }

    private var historySubView: some View {
        let entries = viewModel.filteredHistory(windowHours: viewModel.historyWindow.rawValue)
        let insights = viewModel.historyInsights(windowHours: viewModel.historyWindow.rawValue)
        let level = viewModel.diskSnapshot?.healthLevel(settings: viewModel.settings) ?? .healthy

        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HStack(spacing: 2) {
                        ForEach(HistoryWindow.allCases) { window in
                            let active = viewModel.historyWindow == window
                            Button {
                                viewModel.historyWindow = window
                            } label: {
                                Text(window.label)
                                    .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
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

                    Spacer()

                    Button {
                        viewModel.openHistoryCSV()
                    } label: {
                        Label("CSV", systemImage: "doc.text")
                            .font(.system(size: 10.5))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Button("Reset") {
                        viewModel.clearHistory()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Tren Pemakaian SSD")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    TelemetryLineChart(
                        entries: entries,
                        warningThreshold: viewModel.settings.storageWarningPercent,
                        accentColor: level.color
                    )
                }
                .mpPopoverCard(padding: 11, cornerRadius: MacPulseTheme.Radius.card)

                HStack(spacing: 0) {
                    overviewStatCell(
                        title: "Perubahan",
                        value: ByteFormatting.formatSignedDelta(insights.netUsedDeltaBytes),
                        color: insights.netUsedDeltaBytes > 0 ? MacPulseTheme.warning : MacPulseTheme.healthy
                    )
                    Divider().frame(height: 26).opacity(0.6)
                    let rateInt = Int64(insights.growthRatePerHourBytes)
                    overviewStatCell(
                        title: "Laju/Jam",
                        value: ByteFormatting.formatSignedDelta(rateInt),
                        color: rateInt > 0 ? MacPulseTheme.warning : MacPulseTheme.textPrimary
                    )
                    Divider().frame(height: 26).opacity(0.6)
                    let eta = viewModel.estimatedTimeToFull(windowHours: viewModel.historyWindow.rawValue)
                    overviewStatCell(
                        title: "Estimasi",
                        value: eta,
                        color: eta == "Stabil" ? MacPulseTheme.healthy : MacPulseTheme.warning
                    )
                }
                .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)

                if !entries.isEmpty {
                    let recent = Array(entries.suffix(8).reversed())
                    VStack(spacing: 0) {
                        ForEach(Array(recent.enumerated()), id: \.element.id) { idx, entry in
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(entry.usedPercent >= viewModel.settings.storageWarningPercent ? MacPulseTheme.warning : MacPulseTheme.healthy)
                                    .frame(width: 6, height: 6)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                    Text("Terbesar: \(entry.largestFolderName)")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(String(format: "%.1f%% · %@", entry.usedPercent, ByteFormatting.format(entry.freeBytes)))
                                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)

                            if idx < recent.count - 1 {
                                Divider().padding(.leading, 24).opacity(0.5)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                            .fill(MacPulseTheme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                            .strokeBorder(MacPulseTheme.border, lineWidth: 1)
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
    }

    private var storageActionsSubView: some View {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundColor(MacPulseTheme.healthy)
                    Text("Mode Aman: Menu Bar tidak pernah menghapus file secara otomatis.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(MacPulseTheme.textPrimary)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.healthySoftFill)
                )

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    quickActionTile(title: "Storage macOS", subtitle: "Kelola sistem", icon: "gearshape.fill", color: MacPulseTheme.neutralSlate) {
                        viewModel.openStorageSettings()
                    }
                    quickActionTile(title: "Buka Trash", subtitle: "Cek file terhapus", icon: "trash.fill", color: MacPulseTheme.critical) {
                        viewModel.revealInFinder(path: "\(home)/.Trash")
                    }
                    quickActionTile(title: "Downloads", subtitle: "Installer & arsip", icon: "arrow.down.circle.fill", color: MacPulseTheme.accent) {
                        viewModel.revealInFinder(path: "\(home)/Downloads")
                    }
                    quickActionTile(title: "Library Caches", subtitle: "Cache aplikasi", icon: "archivebox.fill", color: MacPulseTheme.warning) {
                        viewModel.revealInFinder(path: "\(home)/Library/Caches")
                    }
                }

                ForEach(viewModel.availableSafeCommands()) { cmd in
                    let isCopied = (viewModel.copiedCommandID == cmd.id)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(cmd.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Spacer()
                            Button {
                                viewModel.copyToClipboard(cmd.command, label: cmd.title, commandID: cmd.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                                        .font(.system(size: 9.5, weight: .semibold))
                                    Text(isCopied ? "Disalin" : "Salin")
                                        .font(.system(size: 10, weight: .medium))
                                }
                                .foregroundColor(isCopied ? MacPulseTheme.healthy : MacPulseTheme.accentOnSoft)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                        .fill(isCopied ? MacPulseTheme.healthySoftFill : MacPulseTheme.accentSoftFill)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        Text(cmd.command)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(MacPulseTheme.codeBlockText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(MacPulseTheme.codeBlockFill)
                            )
                            .textSelection(.enabled)
                    }
                    .mpPopoverCard(padding: 9, cornerRadius: MacPulseTheme.Radius.card)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Tab 3: RAM, Swap & Thermal

    private var memoryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let mem = viewModel.memorySnapshot {
                    let lvl = mem.healthLevel(settings: viewModel.settings)

                    VStack(alignment: .leading, spacing: 11) {
                        HStack(spacing: 14) {
                            CircularMetricGauge(
                                size: 84,
                                lineWidth: 7.5,
                                progress: mem.usedPercent / 100.0,
                                accentColor: lvl.strokeColor,
                                centerText: String(format: "%.0f%%", mem.usedPercent),
                                subtitle: "RAM",
                                centerFontSize: 20
                            )

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("Memori Fisik")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                    Text("Pressure: \(mem.pressure.label)")
                                        .font(.system(size: 10, weight: .semibold))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                .fill(mem.pressure.healthLevel.softFill)
                                        )
                                        .foregroundColor(mem.pressure.color)
                                }

                                Text("\(ByteFormatting.format(mem.usedBytes)) / \(ByteFormatting.formatGBCompact(mem.totalBytes))")
                                    .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)

                                Text("Tersedia: \(ByteFormatting.format(mem.freeBytes)) (termasuk cache siap lepas)")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }

                        Divider().opacity(0.6)
                        MemoryBreakdownBar(snapshot: mem)
                    }
                    .mpPopoverCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)

                    HStack(spacing: 0) {
                        let swapWarning = Double(mem.swapUsedBytes) / 1e9 >= viewModel.settings.swapWarningGB
                        overviewStatCell(
                            title: "Swap SSD",
                            value: ByteFormatting.format(mem.swapUsedBytes),
                            color: swapWarning ? MacPulseTheme.warning : MacPulseTheme.textPrimary
                        )
                        Divider().frame(height: 28).opacity(0.6)
                        overviewStatCell(
                            title: "Kapasitas Swap",
                            value: ByteFormatting.format(mem.swapTotalBytes),
                            color: MacPulseTheme.textSecondary
                        )
                        Divider().frame(height: 28).opacity(0.6)
                        overviewStatCell(
                            title: "Thermal",
                            value: mem.thermal.label,
                            color: mem.thermal.color
                        )
                    }
                    .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)

                    if mem.swapUsedBytes > 1_500_000_000 {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundColor(MacPulseTheme.warning)
                            Text("Swap aktif sebesar **\(ByteFormatting.format(mem.swapUsedBytes))** ikut memakai ruang SSD sementara saat RAM padat.")
                                .font(.system(size: 10.5))
                                .foregroundColor(MacPulseTheme.textPrimary)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.warningSoftFill)
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("Aplikasi & Proses Terboros RAM")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Spacer()
                        Button("Activity Monitor") {
                            viewModel.openActivityMonitor()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11))
                            .foregroundColor(MacPulseTheme.textSecondary)
                        TextField("Cari proses atau aplikasi...", text: $viewModel.processSearchQuery)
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
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.controlFill)
                    )

                    let procs = filteredProcesses()
                    if procs.isEmpty {
                        VStack(spacing: 6) {
                            Text("Tidak ada proses yang cocok atau akses dibatasi sistem.")
                                .font(.caption)
                                .foregroundColor(MacPulseTheme.textSecondary)
                            HStack(spacing: 8) {
                                if !viewModel.processSearchQuery.isEmpty {
                                    Button("Reset Pencarian") { viewModel.processSearchQuery = "" }
                                        .buttonStyle(.bordered).controlSize(.mini)
                                }
                                Button("Buka Activity Monitor") { viewModel.openActivityMonitor() }
                                    .buttonStyle(.bordered).controlSize(.mini)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .mpPopoverCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
                    } else {
                        let maxProcBytes = max(1, procs.first?.memoryBytes ?? 1)
                        VStack(spacing: 0) {
                            ForEach(Array(procs.enumerated()), id: \.element.id) { idx, proc in
                                let ratio = min(1.0, max(0.04, Double(proc.memoryBytes) / Double(maxProcBytes)))
                                HStack(spacing: 9) {
                                    processIconView(proc: proc, size: 26)

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(proc.name)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(ByteFormatting.format(proc.memoryBytes))
                                                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(MacPulseTheme.controlFill)
                                                Capsule()
                                                    .fill(proc.isUserApp ? MacPulseTheme.accent : MacPulseTheme.neutralSlate)
                                                    .frame(width: geo.size.width * ratio)
                                            }
                                        }
                                        .frame(height: 3.5)
                                    }

                                    if proc.isUserApp {
                                        Button("Tutup") {
                                            viewModel.quitUserApp(pid: proc.pid, name: proc.name)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .help("Tutup aplikasi secara normal")
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)

                                if idx < procs.count - 1 {
                                    Divider().padding(.leading, 45).opacity(0.5)
                                }
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                                .fill(MacPulseTheme.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                                .strokeBorder(MacPulseTheme.border, lineWidth: 1)
                        )
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func filteredProcesses() -> [ProcessMemoryItem] {
        let q = viewModel.processSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return viewModel.topProcesses }
        return viewModel.topProcesses.filter { $0.name.lowercased().contains(q) }
    }

    @ViewBuilder
    private func processIconView(proc: ProcessMemoryItem, size: CGFloat) -> some View {
        if let appIcon = NSRunningApplication(processIdentifier: proc.pid)?.icon {
            Image(nsImage: appIcon)
                .resizable()
                .frame(width: size, height: size)
                .cornerRadius(6)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(MacPulseTheme.controlFill)
                    .frame(width: size, height: size)
                Image(systemName: proc.isUserApp ? "app.fill" : "gearshape.fill")
                    .font(.system(size: size * 0.48))
                    .foregroundColor(proc.isUserApp ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
            }
        }
    }

    // MARK: - Tab 4: Baterai & Daya

    private var batteryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let batt = viewModel.batterySnapshot, batt.isAvailable {
                    let lvl = batt.healthLevel(settings: viewModel.settings)

                    HStack(spacing: 14) {
                        CircularMetricGauge(
                            size: 88,
                            lineWidth: 7.5,
                            progress: Double(batt.chargePercent) / 100.0,
                            accentColor: batt.isCharging ? MacPulseTheme.healthyStroke : lvl.strokeColor,
                            centerText: "\(batt.chargePercent)%",
                            subtitle: batt.isCharging ? "Cas" : "Baterai",
                            centerFontSize: 21
                        )

                        VStack(alignment: .leading, spacing: 4) {
                            Text(batt.statusText)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(batt.isCharging ? MacPulseTheme.healthy : lvl.color)

                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(ByteFormatting.formatWatts(batt.watts))
                                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundColor(batt.watts >= 0 ? MacPulseTheme.healthy : MacPulseTheme.textPrimary)
                                Text(batt.watts >= 0 ? "daya masuk" : "konsumsi")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }

                            if batt.isCharging {
                                Text("Estimasi penuh: \(ByteFormatting.formatMinutes(batt.timeRemainingMinutes))")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            } else if !batt.isPluggedIn {
                                Text("Estimasi sisa: \(ByteFormatting.formatMinutes(batt.timeRemainingMinutes))")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            } else {
                                Text("Daya adaptor menahan beban sistem langsung.")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .mpPopoverCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

                    if viewModel.settings.batteryHighAlertEnabled && batt.isPluggedIn && batt.chargePercent >= viewModel.settings.batteryHighThreshold {
                        HStack(spacing: 9) {
                            Image(systemName: "bolt.batteryblock.fill")
                                .foregroundColor(MacPulseTheme.warning)
                            Text("Baterai sudah **\(batt.chargePercent)%** (batas pengingat \(viewModel.settings.batteryHighThreshold)%). Anda bisa mencabut charger sekarang.")
                                .font(.system(size: 10.5))
                                .foregroundColor(MacPulseTheme.textPrimary)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.warningSoftFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .strokeBorder(MacPulseTheme.warning.opacity(0.30), lineWidth: 1)
                        )
                    }

                    HStack(spacing: 0) {
                        overviewStatCell(
                            title: "Kesehatan",
                            value: "\(batt.healthPercent)%",
                            color: batt.healthPercent >= 85 ? MacPulseTheme.healthy : MacPulseTheme.warning
                        )
                        Divider().frame(height: 28).opacity(0.6)
                        overviewStatCell(
                            title: "Siklus",
                            value: "\(batt.cycleCount)",
                            color: MacPulseTheme.textPrimary
                        )
                        Divider().frame(height: 28).opacity(0.6)
                        let tempStr = batt.temperatureCelsius != nil ? String(format: "%.1f°C", batt.temperatureCelsius!) : "-"
                        overviewStatCell(
                            title: "Suhu Baterai",
                            value: tempStr,
                            color: (batt.temperatureCelsius ?? 30) > 38 ? MacPulseTheme.warning : MacPulseTheme.textPrimary
                        )
                    }
                    .mpPopoverCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)

                    VStack(spacing: 0) {
                        detailRow(label: "Tegangan & Arus", value: String(format: "%.2f V · %d mA", batt.voltageVolts, batt.amperageMA))
                        Divider().opacity(0.5)
                        if batt.maxCapacityMah > 0 && batt.designCapacityMah > 0 {
                            detailRow(label: "Kapasitas Maks / Desain", value: "\(batt.maxCapacityMah) / \(batt.designCapacityMah) mAh")
                            Divider().opacity(0.5)
                        }
                        detailRow(label: "Adaptor Terhubung", value: batt.adapterWatts != nil ? "\(batt.adapterWatts!) W" : (batt.isPluggedIn ? "Terhubung" : "Tidak terhubung"))
                    }
                    .background(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).fill(MacPulseTheme.card))
                    .overlay(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).strokeBorder(MacPulseTheme.border, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Pengingat Baterai")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)

                        VStack(alignment: .leading, spacing: 0) {
                            Toggle("Ingatkan cabut charger di \(viewModel.settings.batteryHighThreshold)%", isOn: $viewModel.settings.batteryHighAlertEnabled)
                                .font(.system(size: 11.5, weight: .medium))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                            Divider().opacity(0.5)
                            Toggle("Peringatan baterai rendah di \(viewModel.settings.batteryLowThreshold)%", isOn: $viewModel.settings.batteryLowAlertEnabled)
                                .font(.system(size: 11.5, weight: .medium))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                        }
                        .background(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).fill(MacPulseTheme.card))
                        .overlay(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).strokeBorder(MacPulseTheme.border, lineWidth: 1))

                        PopoverBluetoothStrip(viewModel: viewModel)

                        Text("Catatan: macOS tidak mengizinkan aplikasi standar memutus daya pengisian di level hardware; MacPulse memberi notifikasi tepat waktu agar Anda bisa mencabut charger.")
                            .font(.system(size: 10))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "bolt.horizontal.circle")
                            .font(.title)
                            .foregroundColor(MacPulseTheme.textSecondary)
                        Text("Data baterai tidak terdeteksi atau dibatasi di lingkungan saat ini.")
                            .font(.caption)
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .multilineTextAlignment(.center)
                        Button("Coba Baca Ulang") { viewModel.refreshLiveTelemetry() }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                    .frame(maxWidth: .infinity, minHeight: 240)
                    .mpPopoverCard(padding: 16, cornerRadius: MacPulseTheme.Radius.card)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(MacPulseTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
    }

    // MARK: - Tab 5: Awake, Fokus & Setelan

    private var awakeTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "cup.and.saucer.fill")
                                .foregroundColor(viewModel.isAwakeActive ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Keep-Awake Pintar")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text(viewModel.isAwakeActive ? "MacBook dijaga tetap menyala" : "Nonaktif · Mengikuti pengaturan macOS")
                                    .font(.system(size: 10))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                        }
                        Spacer()
                        if viewModel.isAwakeActive {
                            Button("Matikan") {
                                viewModel.stopAwake(reason: "Keep-Awake dimatikan.")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(MacPulseTheme.accentSolidFill)
                            .controlSize(.small)
                        } else {
                            Button("Aktifkan") {
                                viewModel.startAwake(durationMinutes: 60)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(MacPulseTheme.accentSolidFill)
                            .controlSize(.small)
                        }
                    }

                    if viewModel.isAwakeActive {
                        HStack {
                            Text(viewModel.awakeRemainingSeconds != nil
                                 ? "Sisa durasi: \(ByteFormatting.formatDuration(seconds: viewModel.awakeRemainingSeconds!))"
                                 : "Berjalan tanpa batas waktu")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundColor(MacPulseTheme.accentOnSoft)
                            Spacer()
                            Text(viewModel.awakeMode.label)
                                .font(.system(size: 10))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.accentSoftFill)
                        )
                    }

                    if let stoppedMsg = viewModel.awakeAutoStoppedReason {
                        Text(stoppedMsg)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(MacPulseTheme.warning)
                    }

                    HStack(spacing: 5) {
                        awakePresetButton("15m", minutes: 15)
                        awakePresetButton("30m", minutes: 30)
                        awakePresetButton("1 Jam", minutes: 60)
                        awakePresetButton("2 Jam", minutes: 120)
                        awakePresetButton("∞", minutes: nil)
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
                    .controlSize(.small)

                    Toggle("Auto-stop saat baterai <= \(viewModel.settings.awakeAutoStopBatteryPercent)% (tidak dicas)", isOn: $viewModel.settings.awakeAutoStopBatteryEnabled)
                        .font(.system(size: 11))
                }
                .mpPopoverCard(padding: 11, cornerRadius: MacPulseTheme.Radius.card)

                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        HStack(spacing: 7) {
                            Image(systemName: "timer")
                                .foregroundColor(MacPulseTheme.accent)
                            Text("Timer Fokus")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                        }
                        Spacer()
                        Text(viewModel.focusLabel)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }

                    HStack(alignment: .center, spacing: 12) {
                        Text(ByteFormatting.formatDuration(seconds: viewModel.focusRemainingSeconds))
                            .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(viewModel.isFocusRunning ? MacPulseTheme.accent : MacPulseTheme.textPrimary)

                        Spacer()

                        if !viewModel.isFocusRunning {
                            Button("Mulai") {
                                viewModel.startOrResumeFocus()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(MacPulseTheme.accentSolidFill)
                            .controlSize(.small)
                        } else {
                            Button(viewModel.isFocusPaused ? "Lanjut" : "Jeda") {
                                viewModel.togglePauseFocus()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(MacPulseTheme.accentSolidFill)
                            .controlSize(.small)
                        }

                        Button("Reset") {
                            viewModel.resetFocus()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    let progress = viewModel.focusTotalSeconds > 0
                        ? Double(viewModel.focusTotalSeconds - viewModel.focusRemainingSeconds) / Double(viewModel.focusTotalSeconds)
                        : 0
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(MacPulseTheme.controlFill)
                            Capsule()
                                .fill(MacPulseTheme.accent)
                                .frame(width: max(0, geo.size.width * min(1, max(0, progress))))
                        }
                    }
                    .frame(height: 5)

                    HStack(spacing: 5) {
                        focusPresetButton("25m Kerja", label: "Fokus 25m", minutes: 25)
                        focusPresetButton("50m Deep", label: "Deep Work", minutes: 50)
                        focusPresetButton("15m Cepat", label: "Sprint 15m", minutes: 15)
                        focusPresetButton("5m Jeda", label: "Istirahat", minutes: 5)
                    }

                    Toggle("Otomatis nyalakan Keep-Awake saat fokus berjalan", isOn: $viewModel.focusKeepAwakeLinked)
                        .font(.system(size: 11))
                }
                .mpPopoverCard(padding: 11, cornerRadius: MacPulseTheme.Radius.card)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Pengaturan MacPulse")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)

                    VStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Gaya Menu Bar")
                                .font(.system(size: 11, weight: .medium))
                            Picker("", selection: $viewModel.settings.menuBarLayoutStyle) {
                                ForEach(MenuBarLayoutStyle.allCases) { style in
                                    Text(style.rawValue).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)

                        Divider().opacity(0.5)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Batas Peringatan SSD")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Text("\(Int(viewModel.settings.storageWarningPercent))%")
                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.warning)
                            }
                            Slider(value: $viewModel.settings.storageWarningPercent, in: 50...95, step: 5)
                                .controlSize(.small)
                        }
                        .padding(10)

                        Divider().opacity(0.5)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Batas Peringatan Swap SSD")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Text(String(format: "%.0f GB", viewModel.settings.swapWarningGB))
                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.warning)
                            }
                            Slider(value: $viewModel.settings.swapWarningGB, in: 2...12, step: 1)
                                .controlSize(.small)
                        }
                        .padding(10)

                        Divider().opacity(0.5)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Toggle("Aktifkan Notifikasi", isOn: $viewModel.settings.notificationsEnabled)
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Button("Tes") {
                                    viewModel.sendTestNotification()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                            if viewModel.settings.notificationsEnabled {
                                Picker("", selection: $viewModel.settings.notificationDensity) {
                                    ForEach(NotificationDensityMode.allCases) { mode in
                                        Text(mode.rawValue).tag(mode)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .controlSize(.small)
                            }
                        }
                        .padding(10)

                        Divider().opacity(0.5)

                        Toggle("Jalankan Saat Login", isOn: Binding(
                            get: { viewModel.launchAtLogin },
                            set: { viewModel.toggleLaunchAtLogin($0) }
                        ))
                        .font(.system(size: 11, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                    }
                    .background(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).fill(MacPulseTheme.card))
                    .overlay(RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous).strokeBorder(MacPulseTheme.border, lineWidth: 1))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func awakePresetButton(_ title: String, minutes: Int?) -> some View {
        Button {
            viewModel.startAwake(durationMinutes: minutes)
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(MacPulseTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4.5)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )
        }
        .buttonStyle(.plain)
    }

    private func focusPresetButton(_ title: String, label: String, minutes: Int) -> some View {
        let isCurrent = (viewModel.focusTotalSeconds == minutes * 60 && viewModel.focusLabel == label)
        return Button {
            viewModel.selectFocusPreset(label: label, minutes: minutes)
        } label: {
            Text(title)
                .font(.system(size: 10, weight: isCurrent ? .semibold : .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4.5)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(isCurrent ? MacPulseTheme.accentSoftFill : MacPulseTheme.controlFill)
                )
                .foregroundColor(isCurrent ? MacPulseTheme.accentOnSoft : MacPulseTheme.textPrimary)
        }
        .buttonStyle(.plain)
    }

    private func quickActionTile(
        title: String,
        subtitle: String,
        icon: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                        .frame(width: 28, height: 28)
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(color)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 9.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .mpPopoverCard(padding: 8, cornerRadius: MacPulseTheme.Radius.card)
        }
        .buttonStyle(InteractiveTileButtonStyle())
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
