import SwiftUI

// MARK: - Feature #2: Storage Delta Timeline

struct StorageDeltaTimelineCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let report = viewModel.computeStorageTimeline()
        let isGrowing = report.netDiskDelta > 0

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(MacPulseTheme.accent)
                        Text("Linimasa Ruang SSD (Siapa yang Bikin Penuh?)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                    }

                    if let base = report.baselineTimestamp, let latest = report.latestTimestamp, base != latest {
                        Text("Jejak pertumbuhan sejak \(base.formatted(date: .abbreviated, time: .shortened)) hingga \(latest.formatted(date: .omitted, time: .shortened)).")
                            .font(.system(size: 11))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    } else {
                        Text("Snapshot otomatis tercatat tiap 1 jam untuk melacak folder mana yang membengkak.")
                            .font(.system(size: 11))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                }

                Spacer()

                HStack(spacing: 4) {
                    ForEach(StorageTimelineWindow.allCases) { w in
                        Button(w.label) {
                            viewModel.storageTimelineWindow = w
                        }
                        .buttonStyle(.bordered)
                        .tint(viewModel.storageTimelineWindow == w ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                        .controlSize(.mini)
                    }
                }
            }

            if report.points.count >= 2 {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Perubahan Bersih (\(viewModel.storageTimelineWindow.label))")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(MacPulseTheme.textSecondary)
                        Text(ByteFormatting.formatSignedDelta(report.netDiskDelta))
                            .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(isGrowing ? MacPulseTheme.warningOnSoft : MacPulseTheme.healthy)
                    }
                    .padding(10)
                    .frame(width: 210, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(isGrowing ? MacPulseTheme.warningSoftFill : MacPulseTheme.healthySoftFill)
                    )

                    timelineStepBars(points: report.points)
                }

                let topGrowers = report.culprits.filter { $0.deltaBytes > 0 }
                if topGrowers.isEmpty {
                    Text("Tidak ada folder yang membengkak signifikan (>= 1 MB) pada jendela waktu ini.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(topGrowers.prefix(5).enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.up.right.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundColor(MacPulseTheme.warningStroke)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(ByteFormatting.format(item.startBytes)) -> \(ByteFormatting.format(item.endBytes)) · \(String(format: "%.0f%%", item.contributionPercent)) dari pertumbuhan")
                                        .font(.system(size: 10).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text(ByteFormatting.formatSignedDelta(item.deltaBytes))
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.warningOnSoft)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                            .fill(MacPulseTheme.warningSoftFill)
                                    )

                                Button("Finder") {
                                    viewModel.revealInFinder(path: item.path)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)

                                if item.canMoveToTrash {
                                    Button("Trash") {
                                        viewModel.requestMoveToTrash(
                                            name: item.name,
                                            path: item.path,
                                            sizeBytes: item.endBytes,
                                            kindLabel: "Folder Membengkak"
                                        )
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(MacPulseTheme.critical)
                                    .controlSize(.mini)
                                }
                            }
                            .padding(.vertical, 7)
                            .padding(.horizontal, 9)

                            if idx < min(topGrowers.count, 5) - 1 {
                                Divider().opacity(0.45)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.controlFill.opacity(0.5))
                    )
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "clock.badge.checkmark")
                        .foregroundColor(MacPulseTheme.accent)
                    Text("Tercatat \(report.points.count) titik waktu. Klik 'Simpan Snapshot Sekarang' di bawah untuk langsung memulai perbandingan.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func timelineStepBars(points: [StorageTimelinePoint]) -> some View {
        let steps = Array(points.dropFirst().suffix(10))
        let maxAbs = max(1_000_000, steps.map { abs($0.stepDeltaBytes) }.max() ?? 1_000_000)

        return HStack(alignment: .bottom, spacing: 6) {
            ForEach(steps) { pt in
                let ratio = max(0.16, min(1.0, Double(abs(pt.stepDeltaBytes)) / Double(maxAbs)))
                let grew = pt.stepDeltaBytes >= 0
                VStack(spacing: 3) {
                    Text(ByteFormatting.formatSignedDelta(pt.stepDeltaBytes))
                        .font(.system(size: 9, weight: .semibold).monospacedDigit())
                        .foregroundColor(grew ? MacPulseTheme.warningOnSoft : MacPulseTheme.healthy)
                        .lineLimit(1)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(grew ? MacPulseTheme.warningStroke : MacPulseTheme.healthyStroke)
                        .frame(width: 24, height: CGFloat(24.0 * ratio))
                    Text(pt.timestamp.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 8.5).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill.opacity(0.6))
        )
    }
}

// MARK: - Feature #3: Memory Leak Watchdog & Safe App Freeze

struct MemoryWatchdogCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(viewModel.memoryLeakSuspects.isEmpty ? MacPulseTheme.healthy : MacPulseTheme.warning)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Memory Leak Watchdog & App Freeze")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("Melacak laju kenaikan RAM tiap proses dan membekukan sementara aplikasi berat yang sedang idle.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()

                Button {
                    viewModel.freezeHeavyIdleApps()
                } label: {
                    Label("Bekukan App Berat Idle", systemImage: "snowflake")
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
            }

            if viewModel.memoryLeakSuspects.isEmpty && viewModel.frozenProcesses.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(MacPulseTheme.healthy)
                    Text("Tidak ada kebocoran RAM signifikan (>8 MB/menit) terdeteksi dalam sesi pemantauan saat ini.")
                        .font(.system(size: 11.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill.opacity(0.6))
                )
            } else {
                if !viewModel.memoryLeakSuspects.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.memoryLeakSuspects.prefix(4).enumerated()), id: \.element.id) { idx, leak in
                            let isFrozen = viewModel.isProcessFrozen(pid: leak.pid)
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(leak.severity == .critical ? MacPulseTheme.critical : MacPulseTheme.warningStroke)

                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text(leak.name)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(MacPulseTheme.textPrimary)
                                        Text("+\(String(format: "%.1f", leak.rateMBPerMinute)) MB/mnt")
                                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                                            .foregroundColor(leak.severity == .critical ? MacPulseTheme.critical : MacPulseTheme.warningOnSoft)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(
                                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                    .fill(leak.severity == .critical ? MacPulseTheme.criticalSoftFill : MacPulseTheme.warningSoftFill)
                                            )
                                    }
                                    Text("Naik \(ByteFormatting.format(leak.growthBytes)) dalam \(String(format: "%.0f", max(1, leak.windowMinutes))) menit · Total kini \(ByteFormatting.format(leak.currentBytes))")
                                        .font(.system(size: 10.5).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }

                                Spacer()

                                if isFrozen {
                                    Button("Cairkan") {
                                        viewModel.thawFrozenProcess(pid: leak.pid)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(MacPulseTheme.healthy)
                                    .controlSize(.mini)
                                } else if MemoryWatchdogService.isSafeToFreeze(pid: leak.pid, processName: leak.name, isUserApp: leak.isUserApp) {
                                    Button("Bekukan") {
                                        viewModel.freezeUserProcess(pid: leak.pid, name: leak.name, memoryBytes: leak.currentBytes, isUserApp: leak.isUserApp)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }

                                if leak.isUserApp {
                                    Button("Tutup") {
                                        viewModel.quitUserApp(pid: leak.pid, name: leak.name)
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(MacPulseTheme.critical)
                                    .controlSize(.mini)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)

                            if idx < min(viewModel.memoryLeakSuspects.count, 4) - 1 {
                                Divider().opacity(0.45)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.controlFill.opacity(0.55))
                    )
                }

                if !viewModel.frozenProcesses.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label("Aplikasi Dibekukan Sementara (\(viewModel.frozenProcesses.count))", systemImage: "snowflake")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.accentOnSoft)
                            Spacer()
                            Button("Cairkan Semua") {
                                viewModel.thawAllFrozenProcesses()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }

                        ForEach(viewModel.frozenProcesses) { rec in
                            HStack(spacing: 8) {
                                Text(rec.name)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text("PID \(rec.pid)")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Text("CPU 0% (SIGSTOP)")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.accentOnSoft)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                            .fill(MacPulseTheme.accentSoftFill)
                                    )
                                Spacer()
                                Text(ByteFormatting.format(rec.memoryBytes))
                                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Button("Cairkan") {
                                    viewModel.thawFrozenProcess(pid: rec.pid)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(MacPulseTheme.healthy)
                                .controlSize(.mini)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.accentSoftFill.opacity(0.65))
                    )
                }
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }
}

// MARK: - Feature #4: Per-App Live Network Radar

struct LiveNetworkRadarCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let items = viewModel.sortedNetworkRadarItems()

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("Radar Jaringan Per Proses")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)

                Spacer()

                Button {
                    viewModel.toggleHotspotQuotaMode()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "personalhotspot")
                            .font(.system(size: 10))
                        Text("Mode Hotspot")
                            .font(.system(size: 10, weight: .semibold))
                    }
                }
                .buttonStyle(.bordered)
                .tint(viewModel.settings.hotspotQuotaModeEnabled ? MacPulseTheme.warning : MacPulseTheme.neutralSlate)
                .controlSize(.mini)

                ForEach(NetworkRadarSortMode.allCases) { mode in
                    Button(mode.rawValue) {
                        viewModel.networkRadarSortMode = mode
                    }
                    .buttonStyle(.bordered)
                    .tint(viewModel.networkRadarSortMode == mode ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                    .controlSize(.mini)
                }
            }

            if items.isEmpty {
                Text(viewModel.isScanningNetworkDetails
                     ? "Mengambil sampel nettop..."
                     : "Belum ada lalu lintas proses signifikan atau dibatasi sandbox.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 90, alignment: .center)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.prefix(5).enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 7) {
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 5) {
                                    Text(item.processName)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .lineLimit(1)
                                    if item.isSuspiciousBackground {
                                        Text("Sedot Latar")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(MacPulseTheme.warningOnSoft)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1.5)
                                            .background(
                                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                    .fill(MacPulseTheme.warningSoftFill)
                                            )
                                    }
                                }
                                Text("Sesi: ↓ \(ByteFormatting.format(item.bytesIn)) · ↑ \(ByteFormatting.format(item.bytesOut))")
                                    .font(.system(size: 9.5).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 1) {
                                Text("↓ \(ByteFormatting.formatBytesPerSec(item.downloadBytesPerSec))")
                                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.accent)
                                Text("↑ \(ByteFormatting.formatBytesPerSec(item.uploadBytesPerSec))")
                                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                                    .foregroundColor(item.uploadBytesPerSec > 200_000 ? MacPulseTheme.warningOnSoft : MacPulseTheme.textSecondary)
                            }
                        }
                        .padding(.vertical, 5)

                        if idx < min(items.count, 5) - 1 {
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }
}

// MARK: - Feature #6: Battery Drain Estimator & Smart Context Profile

struct BatteryDrainEstimatorCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Estimator Pemboros Baterai Per Aplikasi")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("Estimasi kontribusi daya proses aktif dan potensi tambahan durasi baterai jika proses ditutup.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                Spacer()
                if viewModel.batteryDrainItems.first?.isEstimateOnPluggedIn == true {
                    Text("Simulasi Beban Saat Ini")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(MacPulseTheme.accentOnSoft)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                .fill(MacPulseTheme.accentSoftFill)
                        )
                }
            }

            if viewModel.batteryDrainItems.isEmpty {
                Text("Belum ada proses dengan beban CPU signifikan saat ini. Daya MacBook dalam kondisi hemat.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(viewModel.batteryDrainItems.enumerated()), id: \.element.id) { idx, item in
                        let isFrozen = viewModel.isProcessFrozen(pid: item.pid)
                        HStack(spacing: 10) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 11.5))
                                .foregroundColor(item.estimatedWatts >= 4.0 ? MacPulseTheme.warningStroke : MacPulseTheme.accent)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .lineLimit(1)
                                Text(String(format: "CPU %.1f%% · RAM %@", item.cpuPercent, ByteFormatting.format(item.memoryBytes)))
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }

                            Spacer()

                            Text(String(format: "~%.1f W", item.estimatedWatts))
                                .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                .foregroundColor(item.estimatedWatts >= 4.0 ? MacPulseTheme.warningOnSoft : MacPulseTheme.textPrimary)

                            if item.estimatedMinutesSaved > 0 {
                                Text("Hemat +\(item.estimatedMinutesSaved) mnt")
                                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.healthy)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                            .fill(MacPulseTheme.healthySoftFill)
                                    )
                            }

                            if isFrozen {
                                Button("Cairkan") {
                                    viewModel.thawFrozenProcess(pid: item.pid)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(MacPulseTheme.healthy)
                                .controlSize(.mini)
                            } else if MemoryWatchdogService.isSafeToFreeze(pid: item.pid, processName: item.name, isUserApp: item.isUserApp) {
                                Button("Bekukan") {
                                    viewModel.freezeUserProcess(pid: item.pid, name: item.name, memoryBytes: item.memoryBytes, isUserApp: item.isUserApp)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }

                            if item.isUserApp {
                                Button("Tutup") {
                                    viewModel.quitUserApp(pid: item.pid, name: item.name)
                                }
                                .buttonStyle(.bordered)
                                .tint(MacPulseTheme.critical)
                                .controlSize(.mini)
                            }
                        }
                        .padding(.vertical, 7)
                        .padding(.horizontal, 8)

                        if idx < viewModel.batteryDrainItems.count - 1 {
                            Divider().opacity(0.45)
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
}

struct SmartContextProfileCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let state = viewModel.smartContextState

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(MacPulseTheme.accentSoftFill)
                        .frame(width: 34, height: 34)
                    Image(systemName: state.activeProfile.systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(MacPulseTheme.accentOnSoft)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Profil Konteks: \(state.activeProfile.rawValue)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text(state.isManualOverride ? "Manual" : "Otomatis")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.accentOnSoft)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(MacPulseTheme.accentSoftFill)
                            )
                    }
                    Text(state.triggerReason)
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()
            }

            HStack(spacing: 5) {
                ForEach([SmartContextProfileKind.auto, .meeting, .coding, .batterySaver, .normal]) { kind in
                    let active = viewModel.settings.manualContextProfileOverride == kind
                    Button(kind.rawValue) {
                        viewModel.setManualContextProfile(kind)
                    }
                    .buttonStyle(.bordered)
                    .tint(active ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                    .controlSize(.mini)
                }
            }

            Text(state.activeProfile.shortDescription)
                .font(.system(size: 10.5))
                .foregroundColor(MacPulseTheme.textSecondary)
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }
}

// MARK: - Feature v3.1: Native Speed Test & Responsiveness (Apple networkQuality)

struct SpeedTestCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                Image(systemName: "speedometer")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(MacPulseTheme.accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Uji Kecepatan & Responsivitas (Apple networkQuality)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("Mengukur Unduh/Unggah Mbps, idle latency, dan Bufferbloat (RPM) secara native tanpa situs pihak ketiga.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()

                HStack(spacing: 4) {
                    ForEach(SpeedTestMode.allCases) { m in
                        Button(m.rawValue) {
                            viewModel.speedTestMode = m
                        }
                        .buttonStyle(.bordered)
                        .tint(viewModel.speedTestMode == m ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                        .controlSize(.mini)
                        .disabled(viewModel.isRunningSpeedTest)
                    }
                }

                if viewModel.isRunningSpeedTest {
                    Button {
                        viewModel.cancelSpeedTest()
                    } label: {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.mini)
                            Text("Batal")
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(MacPulseTheme.critical)
                    .controlSize(.small)
                } else {
                    Button {
                        viewModel.runSpeedTest()
                    } label: {
                        Label("Mulai Speed Test", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.accentSolidFill)
                    .controlSize(.small)
                }
            }

            if let err = viewModel.speedTestError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(MacPulseTheme.warning)
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                }
                .padding(9)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.warningSoftFill)
                )
            }

            if viewModel.isRunningSpeedTest {
                HStack(spacing: 9) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Sedang menjalankan pengujian Apple networkQuality (\(viewModel.speedTestMode.rawValue)) sekitar 10-20 detik...")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.accentSoftFill.opacity(0.65))
                )
            }

            if let result = viewModel.latestSpeedTest {
                HStack(spacing: 10) {
                    speedMetricBox(
                        title: "Unduh (Download)",
                        value: String(format: "%.1f Mbps", result.downloadMbps),
                        subtitle: result.dlFlows > 0 ? "\(result.dlFlows) aliran aktif" : "Antarmuka \(result.interfaceName)",
                        accent: MacPulseTheme.accent
                    )
                    speedMetricBox(
                        title: "Unggah (Upload)",
                        value: String(format: "%.1f Mbps", result.uploadMbps),
                        subtitle: result.ulFlows > 0 ? "\(result.ulFlows) aliran aktif" : "Mode \(result.mode)",
                        accent: MacPulseTheme.secondarySeries
                    )
                    speedMetricBox(
                        title: "Responsivitas (RPM)",
                        value: "\(result.responsivenessRPM) RPM",
                        subtitle: result.responsivenessLabel,
                        accent: result.responsivenessHealth.onSoftColor,
                        badgeFill: result.responsivenessHealth.softFill
                    )
                    speedMetricBox(
                        title: "Idle Latency",
                        value: result.idleLatencyMs.map { String(format: "%.1f ms", $0) } ?? "-",
                        subtitle: "Antarmuka \(result.interfaceName) · \(result.timestamp.formatted(date: .omitted, time: .shortened))",
                        accent: MacPulseTheme.textPrimary
                    )
                }

                HStack(spacing: 8) {
                    Image(systemName: result.responsivenessHealth == .healthy ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(result.responsivenessHealth.onSoftColor)
                    Text(result.diagnosisSummary)
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(result.responsivenessHealth.softFill.opacity(0.7))
                )

                if viewModel.speedTestHistory.count > 1 {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Riwayat Uji Terbaru")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textSecondary)

                        ForEach(Array(viewModel.speedTestHistory.prefix(3).enumerated()), id: \.element.id) { idx, entry in
                            HStack(spacing: 10) {
                                Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened))
                                    .font(.system(size: 10.5).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Text(entry.mode)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.accentOnSoft)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                            .fill(MacPulseTheme.accentSoftFill)
                                    )
                                Spacer()
                                Text(String(format: "↓ %.1f Mbps · ↑ %.1f Mbps", entry.downloadMbps, entry.uploadMbps))
                                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text("\(entry.responsivenessRPM) RPM")
                                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                    .foregroundColor(entry.responsivenessHealth.onSoftColor)
                                    .frame(width: 72, alignment: .trailing)
                            }
                            .padding(.vertical, 3)

                            if idx < min(viewModel.speedTestHistory.count, 3) - 1 {
                                Divider().opacity(0.35)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            } else if !viewModel.isRunningSpeedTest {
                HStack(spacing: 8) {
                    Image(systemName: "network")
                        .foregroundColor(MacPulseTheme.accent)
                    Text("Klik 'Mulai Speed Test' untuk menguji kecepatan unduh/unggah nyata sekaligus mendeteksi lag akibat bufferbloat lewat utilitas resmi macOS.")
                        .font(.system(size: 11.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill.opacity(0.6))
                )
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func speedMetricBox(
        title: String,
        value: String,
        subtitle: String,
        accent: Color,
        badgeFill: Color? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(accent)
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(badgeFill != nil ? accent : MacPulseTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(badgeFill?.opacity(0.55) ?? MacPulseTheme.controlFill)
        )
    }
}
