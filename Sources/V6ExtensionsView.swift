import AppKit
import SwiftUI

// MARK: - Feature #1: Bluetooth & Peripheral Battery Hub

struct BluetoothBatteryHubCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "airpodspro")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.accentStroke)
                Text("Baterai Bluetooth & Periferal")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)

                Spacer()

                Toggle("Notif <= \(viewModel.settings.peripheralBatteryLowThreshold)%", isOn: $viewModel.settings.peripheralBatteryAlertsEnabled)
                    .font(.system(size: 10.5))
                    .toggleStyle(.checkbox)

                Button {
                    viewModel.refreshBluetoothPeripherals()
                } label: {
                    if viewModel.isScanningPeripherals {
                        ProgressView().controlSize(.mini)
                    } else {
                        Label("Pindai", systemImage: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.isScanningPeripherals)
            }

            if viewModel.bluetoothPeripherals.isEmpty {
                Text("Tidak ada periferal Bluetooth dengan laporan baterai aktif (AirPods, Magic Mouse, Keyboard, Trackpad).")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(viewModel.bluetoothPeripherals) { device in
                        peripheralTile(device)
                    }
                }
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func peripheralTile(_ device: BluetoothPeripheralBattery) -> some View {
        let low = device.isLow(threshold: viewModel.settings.peripheralBatteryLowThreshold)
        let accent = low ? MacPulseTheme.criticalStroke : MacPulseTheme.healthyStroke
        let hasSplitBuds = (device.leftPercent != nil || device.rightPercent != nil || device.casePercent != nil)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(accent.opacity(0.16))
                        .frame(width: 28, height: 28)
                    Image(systemName: device.symbolName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(device.name)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)
                    Text("\(device.kindLabel) · \(device.transportLabel)")
                        .font(.system(size: 9.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer(minLength: 4)

                if let lowPct = device.lowestPercent {
                    Text("\(lowPct)%")
                        .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(low ? MacPulseTheme.critical : MacPulseTheme.textPrimary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(low ? MacPulseTheme.criticalSoftFill : MacPulseTheme.controlFill))
                }
            }

            if hasSplitBuds {
                HStack(spacing: 6) {
                    if let l = device.leftPercent {
                        budPill(label: "Kiri", pct: l)
                    }
                    if let r = device.rightPercent {
                        budPill(label: "Kanan", pct: r)
                    }
                    if let c = device.casePercent {
                        budPill(label: "Case", pct: c)
                    }
                }
            } else if let mainPct = device.mainPercent {
                ProgressView(value: Double(mainPct), total: 100.0)
                    .tint(accent)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }

    private func budPill(label: String, pct: Int) -> some View {
        let isLow = pct <= viewModel.settings.peripheralBatteryLowThreshold
        return HStack(spacing: 3) {
            Text(label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
            Text("\(pct)%")
                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                .foregroundColor(isLow ? MacPulseTheme.critical : MacPulseTheme.textPrimary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isLow ? MacPulseTheme.criticalSoftFill : MacPulseTheme.card.opacity(0.65))
        )
    }
}

struct PopoverBluetoothStrip: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        if !viewModel.bluetoothPeripherals.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Periferal Bluetooth")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)

                VStack(spacing: 0) {
                    ForEach(Array(viewModel.bluetoothPeripherals.prefix(3).enumerated()), id: \.element.id) { idx, dev in
                        HStack(spacing: 8) {
                            Image(systemName: dev.symbolName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(dev.isLow(threshold: viewModel.settings.peripheralBatteryLowThreshold) ? MacPulseTheme.critical : MacPulseTheme.accent)
                                .frame(width: 18)
                            Text(dev.name)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(MacPulseTheme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            if let l = dev.leftPercent, let r = dev.rightPercent {
                                Text("L \(l)% · R \(r)%")
                                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                    .foregroundColor(dev.isLow(threshold: viewModel.settings.peripheralBatteryLowThreshold) ? MacPulseTheme.critical : MacPulseTheme.textSecondary)
                            } else if let pct = dev.lowestPercent {
                                Text("\(pct)%")
                                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                    .foregroundColor(dev.isLow(threshold: viewModel.settings.peripheralBatteryLowThreshold) ? MacPulseTheme.critical : MacPulseTheme.textPrimary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        if idx < min(viewModel.bluetoothPeripherals.count, 3) - 1 {
                            Divider().padding(.leading, 36).opacity(0.45)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(MacPulseTheme.popoverCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(MacPulseTheme.border, lineWidth: 0.8)
                )
            }
        }
    }
}

// MARK: - Feature #2: APFS Local Snapshots Manager & Stale Installer Cleaner

struct APFSSnapshotsAndInstallersCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Left: APFS Local Snapshots
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    Image(systemName: "camera.metering.matrix")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.accentStroke)
                    Text("APFS Local Snapshots (\(viewModel.apfsLocalSnapshots.count))")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                    Button {
                        viewModel.refreshSnapshotsAndInstallers()
                    } label: {
                        if viewModel.isScanningSnapshotsAndInstallers {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(viewModel.isScanningSnapshotsAndInstallers)
                }

                if viewModel.apfsLocalSnapshots.isEmpty {
                    Text("Tidak ada APFS snapshot lokal tambahan di volume sistem.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 6) {
                        ForEach(viewModel.apfsLocalSnapshots) { snap in
                            HStack(spacing: 8) {
                                Image(systemName: snap.canDelete ? "clock.arrow.circlepath" : "lock.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(snap.canDelete ? MacPulseTheme.warningStroke : MacPulseTheme.textSecondary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(snap.dateTag ?? snap.name)
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .lineLimit(1)
                                    Text(snap.kindLabel)
                                        .font(.system(size: 9.5))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                                Spacer(minLength: 4)
                                if snap.canDelete {
                                    Button("Hapus") {
                                        viewModel.deleteTimeMachineSnapshot(snap)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                } else {
                                    Text("Dilindungi")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(MacPulseTheme.controlFill))
                                }
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(MacPulseTheme.controlFill)
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)

            // Right: Stale Installers in Downloads
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    Image(systemName: "shippingbox.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.warningStroke)
                    Text("Installer Lawas di Downloads (\(viewModel.staleInstallers.count))")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                    let totalBytes = viewModel.staleInstallers.reduce(Int64(0)) { $0 + $1.sizeBytes }
                    if totalBytes > 0 {
                        Text(ByteFormatting.format(totalBytes))
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.warningOnSoft)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(MacPulseTheme.warningSoftFill))
                    }
                }

                if viewModel.staleInstallers.isEmpty {
                    Text("Tidak ada file .dmg, .pkg, .xip, atau .zip >= 5 MB yang lebih tua dari 7 hari di ~/Downloads.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 6) {
                        ForEach(viewModel.staleInstallers.prefix(6)) { item in
                            HStack(spacing: 8) {
                                Text(item.fileExtension)
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundColor(MacPulseTheme.accentOnSoft)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .fill(MacPulseTheme.accentSoftFill)
                                    )
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(MacPulseTheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(ByteFormatting.format(item.sizeBytes)) · \(item.ageDays) hari lalu")
                                        .font(.system(size: 9.5).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.textSecondary)
                                }
                                Spacer(minLength: 4)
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
                                            sizeBytes: item.sizeBytes,
                                            kindLabel: "Installer Lawas"
                                        )
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                    .fill(MacPulseTheme.controlFill)
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
        }
    }
}

// MARK: - Feature #3: SSD Speed Benchmark

struct SSDSpeedBenchmarkCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let res = viewModel.diskBenchmarkResult
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Image(systemName: "gauge.with.dots.needle.67percent")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(MacPulseTheme.secondarySeries)
                        Text("Benchmark Kecepatan SSD (Baca / Tulis Sekuensial)")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                    }
                    Text("Menggunakan file uji sementara dengan bypass cache OS (F_NOCACHE) dan langsung dihapus setelah selesai.")
                        .font(.system(size: 11))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()

                Picker("", selection: $viewModel.diskBenchmarkSizeMB) {
                    Text("128 MB").tag(128)
                    Text("256 MB").tag(256)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 132)
                .disabled(viewModel.isRunningDiskBenchmark)

                Button {
                    viewModel.runDiskBenchmark()
                } label: {
                    if viewModel.isRunningDiskBenchmark {
                        ProgressView().controlSize(.mini)
                    } else {
                        Label("Mulai Benchmark", systemImage: "play.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
                .disabled(viewModel.isRunningDiskBenchmark)
            }

            if let res {
                HStack(spacing: 12) {
                    speedTile(
                        title: "Kecepatan Tulis (Write)",
                        mbps: res.writeMBps,
                        maxRef: 3500,
                        accent: MacPulseTheme.accentStroke
                    )
                    speedTile(
                        title: "Kecepatan Baca (Read)",
                        mbps: res.readMBps,
                        maxRef: 3500,
                        accent: MacPulseTheme.healthyStroke
                    )
                }

                HStack(spacing: 9) {
                    let isLowSpace = res.freeDiskPercentAtTest < 15.0
                    Image(systemName: isLowSpace ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundColor(isLowSpace ? MacPulseTheme.warningStroke : MacPulseTheme.healthyStroke)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text("Peringkat: \(res.gradeLabel)")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text("Uji \(res.sampleSizeMB) MB · Sisa SSD \(String(format: "%.1f%%", res.freeDiskPercentAtTest))")
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        Text(res.advisoryNote)
                            .font(.system(size: 10.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(res.freeDiskPercentAtTest < 15.0 ? MacPulseTheme.warningSoftFill : MacPulseTheme.controlFill)
                )
            } else {
                Text("Belum ada hasil benchmark sesi ini. Klik Mulai Benchmark untuk mengukur kecepatan SSD aktual Anda.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .padding(.vertical, 6)
            }
        }
        .mpCard(padding: 15, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func speedTile(title: String, mbps: Double, maxRef: Double, accent: Color) -> some View {
        let ratio = min(1.0, max(0.04, mbps / maxRef))
        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(MacPulseTheme.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(String(format: "%.0f", mbps))
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(accent)
                Text("MB/s")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(MacPulseTheme.gaugeTrack)
                        .frame(height: 7)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(accent)
                        .frame(width: geo.size.width * ratio, height: 7)
                }
            }
            .frame(height: 7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }
}

// MARK: - Feature #4: USB-C / Thunderbolt & Charger Inspector

struct USBAndChargerInspectorCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let batt = viewModel.batterySnapshot
        let ports = viewModel.hardwarePorts

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "cable.connector")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.accentStroke)
                Text("Inspektur USB-C / Thunderbolt & Adaptor Daya")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                Button {
                    viewModel.refreshHardwarePorts()
                } label: {
                    if viewModel.isScanningPortsHardware {
                        ProgressView().controlSize(.mini)
                    } else {
                        Label("Pindai Port", systemImage: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.isScanningPortsHardware)
            }

            HStack(spacing: 10) {
                portSummaryPill(
                    title: "Adaptor Daya",
                    value: batt?.adapterWatts.map { "\($0)W USB-C PD" } ?? (batt?.isPluggedIn == true ? "Terhubung" : "Tidak Dicas")
                )
                portSummaryPill(
                    title: "Daya Nyata",
                    value: batt.map { ByteFormatting.formatWatts($0.watts) } ?? "-"
                )
                portSummaryPill(
                    title: "Voltase / Arus",
                    value: batt.map { String(format: "%.2f V · %d mA", $0.voltageVolts, $0.amperageMA) } ?? "-"
                )
            }

            if let ports, !ports.devices.isEmpty {
                VStack(spacing: 6) {
                    ForEach(ports.devices) { dev in
                        HStack(spacing: 9) {
                            Image(systemName: dev.busType.contains("Thunderbolt") ? "bolt.fill" : "usb")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(dev.busType.contains("Thunderbolt") ? MacPulseTheme.warningStroke : MacPulseTheme.accentStroke)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(dev.name)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .lineLimit(1)
                                Text(dev.vendorName.isEmpty ? dev.busType : "\(dev.busType) · \(dev.vendorName)")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                            Spacer()
                            if let cur = dev.currentLabel {
                                Text(cur)
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                            Text(dev.speedLabel)
                                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                .foregroundColor(MacPulseTheme.accentOnSoft)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(MacPulseTheme.accentSoftFill))
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )
                    }
                }
            } else {
                Text(ports?.sourceNote ?? "Klik Pindai Port untuk melihat perangkat USB-C / Thunderbolt yang terpasang.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func portSummaryPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }
}

// MARK: - Feature #5: Privacy Guard (Live Mic/Cam + Auto-Clear Clipboard)

struct PrivacyGuardCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let p = viewModel.privacyStatus

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor((p.isCameraActive || p.isMicrophoneActive) ? MacPulseTheme.criticalStroke : MacPulseTheme.healthyStroke)
                Text("Privacy Guard (Kamera, Mikrofon & Clipboard)")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                Button("Izin Kamera") { viewModel.openPrivacySettings(pane: "Privacy_Camera") }
                    .buttonStyle(.bordered).controlSize(.mini)
                Button("Izin Mikrofon") { viewModel.openPrivacySettings(pane: "Privacy_Microphone") }
                    .buttonStyle(.bordered).controlSize(.mini)
                Button("Rekam Layar") { viewModel.openPrivacySettings(pane: "Privacy_ScreenCapture") }
                    .buttonStyle(.bordered).controlSize(.mini)
            }

            HStack(spacing: 10) {
                mediaStatusTile(
                    icon: "mic.fill",
                    title: "Mikrofon",
                    isActive: p.isMicrophoneActive,
                    activeText: "Sedang Digunakan",
                    idleText: "Standby (Aman)"
                )
                mediaStatusTile(
                    icon: "video.fill",
                    title: "Kamera",
                    isActive: p.isCameraActive,
                    activeText: "Sedang Aktif",
                    idleText: "Standby (Aman)"
                )
            }

            if !p.activeMediaApps.isEmpty {
                HStack(spacing: 6) {
                    Text("Aplikasi kandidat aktif:")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    ForEach(p.activeMediaApps, id: \.self) { appName in
                        Text(appName)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(MacPulseTheme.controlFill))
                    }
                    Spacer()
                }
            }

            Divider().opacity(0.45)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Toggle("Auto-Clear Clipboard (Hapus otomatis password/API key)", isOn: $viewModel.settings.autoClearClipboardEnabled)
                        .font(.system(size: 11.5, weight: .semibold))
                    Spacer()
                    Button("Kosongkan Sekarang") {
                        viewModel.clearClipboardNow()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                HStack(spacing: 14) {
                    Toggle("Hanya pola rahasia (token, JWT, key)", isOn: $viewModel.settings.autoClearClipboardSecretsOnly)
                        .font(.system(size: 11))
                        .disabled(!viewModel.settings.autoClearClipboardEnabled)

                    Stepper(value: $viewModel.settings.autoClearClipboardMinutes, in: 1...15) {
                        Text("Jeda: \(viewModel.settings.autoClearClipboardMinutes) menit")
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                    }
                    .disabled(!viewModel.settings.autoClearClipboardEnabled)

                    Spacer()

                    if let cd = p.clipboardCountdownSeconds {
                        Text("Hapus dlm \(ByteFormatting.formatDuration(seconds: cd))")
                            .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                            .foregroundColor(p.clipboardHasSensitivePattern ? MacPulseTheme.warningOnSoft : MacPulseTheme.accentOnSoft)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(p.clipboardHasSensitivePattern ? MacPulseTheme.warningSoftFill : MacPulseTheme.accentSoftFill))
                    } else if p.clipboardAutoClearedCount > 0 {
                        Text("Dibersihkan: \(p.clipboardAutoClearedCount)x")
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.healthy)
                    }
                }

                Text("MacPulse menganalisis pola rahasia sepenuhnya di memori lokal dan tidak pernah menyimpan, mencetak, atau mengirim isi clipboard Anda.")
                    .font(.system(size: 10))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
        }
        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func mediaStatusTile(icon: String, title: String, isActive: Bool, activeText: String, idleText: String) -> some View {
        let color = isActive ? MacPulseTheme.criticalStroke : MacPulseTheme.healthyStroke
        return HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(color.opacity(0.18))
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(color)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Text(isActive ? activeText : idleText)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(isActive ? MacPulseTheme.critical : MacPulseTheme.healthy)
            }
            Spacer()
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(isActive ? MacPulseTheme.criticalSoftFill : MacPulseTheme.controlFill)
        )
    }
}

// MARK: - Feature #6: Thermal & Crash Incident Timeline

struct IncidentTimelineCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let filtered = viewModel.incidentTimeline.filter { item in
            switch viewModel.incidentFilter {
            case .all: return true
            case .thermal: return item.kind == .thermal
            case .swap: return item.kind == .swap
            case .crash: return item.kind == .crash
            }
        }

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "clock.badge.exclamationmark")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(MacPulseTheme.warningStroke)
                Text("Linimasa Insiden Thermal, Swap & Crash (7 Hari)")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                Picker("", selection: $viewModel.incidentFilter) {
                    ForEach(IncidentFilterKind.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 240)
                Button {
                    viewModel.refreshIncidentTimeline()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if filtered.isEmpty {
                Text("Tidak ada insiden panas (>= \(Int(viewModel.settings.thermalIncidentThresholdC)) °C), lonjakan swap, maupun crash aplikasi tercatat pada filter ini.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 6) {
                    ForEach(filtered.prefix(8)) { item in
                        let accent: Color = {
                            switch item.kind {
                            case .thermal: return MacPulseTheme.warningStroke
                            case .swap: return MacPulseTheme.secondarySeries
                            case .crash: return MacPulseTheme.criticalStroke
                            }
                        }()
                        HStack(alignment: .top, spacing: 10) {
                            Text(item.metricLabel)
                                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                .foregroundColor(accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .frame(minWidth: 56)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(accent.opacity(0.14)))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text(item.detail)
                                    .font(.system(size: 10))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                    .lineLimit(2)
                                if !item.culprits.isEmpty {
                                    HStack(spacing: 4) {
                                        ForEach(item.culprits, id: \.self) { c in
                                            Text(c)
                                                .font(.system(size: 9, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(MacPulseTheme.card.opacity(0.8)))
                                        }
                                    }
                                }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(item.timestamp.formatted(date: .abbreviated, time: .shortened))
                                    .font(.system(size: 9.5).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                if let path = item.logPath {
                                    Button("Finder") {
                                        viewModel.revealInFinder(path: path)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                            }
                        }
                        .padding(9)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )
                    }
                }
            }
        }
        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
    }
}

// MARK: - Feature #7: Desktop Widget Preview & Sync Card

struct WidgetPreviewCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let score = viewModel.liveHealthScore
        let lvl = viewModel.overallHealth
        let ssdText = viewModel.diskSnapshot.map { ByteFormatting.formatGBCompact($0.rawFreeBytes) } ?? "-"
        let ramPct = viewModel.memorySnapshot.map { String(format: "%.0f%%", $0.usedPercent) } ?? "-"
        let cpuPct = viewModel.cpuSnapshot.map { String(format: "%.0f%%", $0.totalPercent) } ?? "-"
        let tempText = (viewModel.hardwareSensors?.cpuCelsius ?? viewModel.hardwareSensors?.peakCelsius).map { String(format: "%.0f°", $0) }
        let battPct = viewModel.batterySnapshot?.isAvailable == true ? "\(viewModel.batterySnapshot!.chargePercent)%" : "AC"
        let accent: Color = lvl == .critical ? MacPulseTheme.criticalStroke : (lvl == .warning ? MacPulseTheme.warningStroke : MacPulseTheme.healthyStroke)

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "widget.small.badge.plus")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(MacPulseTheme.accentStroke)
                Text("Widget Desktop & Notification Center (WidgetKit)")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                Button("Segarkan Widget") {
                    viewModel.reloadWidgetsNow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            HStack(spacing: 14) {
                // Small widget mock preview
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("MacPulse").font(.system(size: 10.5, weight: .bold)).foregroundColor(.white)
                        Spacer()
                        if let t = tempText {
                            Text(t).font(.system(size: 9, weight: .bold).monospacedDigit())
                                .foregroundColor(Color(red: 0.40, green: 0.91, blue: 0.98))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(Color.white.opacity(0.12)))
                        }
                    }
                    HStack {
                        Spacer()
                        widgetDarkArcGauge(size: 62, progress: Double(score) / 100.0, score: score, accent: accent)
                        Spacer()
                    }
                    HStack(spacing: 5) {
                        widgetMiniCell("SSD", ssdText)
                        widgetMiniCell("RAM", ramPct)
                    }
                }
                .padding(11)
                .frame(width: 152, height: 152)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 0.043, green: 0.059, blue: 0.102), Color(red: 0.078, green: 0.106, blue: 0.176)], startPoint: .topLeading, endPoint: .bottomTrailing))
                )

                // Medium widget mock preview
                HStack(spacing: 12) {
                    VStack(spacing: 4) {
                        widgetDarkArcGauge(size: 74, progress: Double(score) / 100.0, score: score, accent: accent)
                        Text(lvl.label)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(accent)
                    }
                    .frame(width: 90)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("MacPulse").font(.system(size: 11.5, weight: .bold)).foregroundColor(.white)
                            Spacer()
                            Text("Medium").font(.system(size: 9)).foregroundColor(Color.white.opacity(0.55))
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                            widgetMedCell("SSD Bebas", ssdText, Color(red: 0.35, green: 0.78, blue: 1.0))
                            widgetMedCell("RAM", ramPct, Color(red: 0.22, green: 0.88, blue: 0.68))
                            widgetMedCell("CPU · Suhu", tempText != nil ? "\(cpuPct) · \(tempText!)" : cpuPct, Color(red: 0.72, green: 0.56, blue: 1.0))
                            widgetMedCell("Baterai", battPct, Color(red: 1.0, green: 0.76, blue: 0.28))
                        }
                    }
                }
                .padding(13)
                .frame(width: 318, height: 152)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 0.043, green: 0.059, blue: 0.102), Color(red: 0.078, green: 0.106, blue: 0.176)], startPoint: .topLeading, endPoint: .bottomTrailing))
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("Cara Menambahkan")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("1. Klik kanan desktop macOS -> Edit Widget.\n2. Cari \"MacPulse\" lalu pilih Small atau Medium.\n3. Klik widget untuk langsung membuka dashboard.")
                        .font(.system(size: 10.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let synced = viewModel.widgetLastSyncedAt {
                        Text("Sinkronisasi terakhir: \(synced.formatted(date: .omitted, time: .shortened))")
                            .font(.system(size: 9.5).monospacedDigit())
                            .foregroundColor(MacPulseTheme.healthy)
                    }
                    Text("Ekstensi: MacPulseWidgets.appex")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(MacPulseTheme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func widgetDarkArcGauge(size: CGFloat, progress: Double, score: Int, accent: Color) -> some View {
        let lw = size * 0.10
        return ZStack {
            Circle()
                .trim(from: 0, to: 240.0 / 360.0)
                .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: lw, lineCap: .round))
                .rotationEffect(.degrees(150))
            Circle()
                .trim(from: 0, to: max(0.03, min(1.0, progress)) * (240.0 / 360.0))
                .stroke(
                    LinearGradient(
                        colors: [Color(red: 0.13, green: 0.83, blue: 0.93), accent],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    ),
                    style: StrokeStyle(lineWidth: lw, lineCap: .round)
                )
                .rotationEffect(.degrees(150))
            VStack(spacing: 0) {
                Text("\(score)")
                    .font(.system(size: size * 0.29, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(.white)
                Text("SKOR")
                    .font(.system(size: max(6.5, size * 0.11), weight: .bold))
                    .foregroundColor(Color.white.opacity(0.65))
            }
            .offset(y: size * 0.04)
        }
        .frame(width: size, height: size)
    }

    private func widgetMiniCell(_ label: String, _ value: String) -> some View {
        VStack(spacing: 1) {
            Text(label).font(.system(size: 7.5, weight: .bold)).foregroundColor(Color.white.opacity(0.55))
            Text(value).font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(.white).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3.5)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.08)))
    }

    private func widgetMedCell(_ title: String, _ value: String, _ accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 1.5) {
            Text(title).font(.system(size: 8.5, weight: .medium)).foregroundColor(Color.white.opacity(0.60)).lineLimit(1)
            Text(value).font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(accent).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(0.08)))
    }
}
