import SwiftUI

// MARK: - Feature #1: SSD Health (S.M.A.R.T.) & TBW Monitor

struct SSDHealthCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let ssd = viewModel.ssdHealth
        let level = ssd?.healthLevel ?? .healthy

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Image(systemName: "internaldrive.fill")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(level.strokeColor)
                        Text("Kesehatan SSD (S.M.A.R.T.) & Umur Pakai (TBW)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                    }
                    Text(ssd?.modelName ?? "Memindai status S.M.A.R.T. dan keausan NAND...")
                        .font(.system(size: 11.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Spacer()

                if let ssd {
                    Text(ssd.smartStatusLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(level.onSoftColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(level.softFill))
                        .overlay(Capsule().strokeBorder(level.strokeColor.opacity(0.28), lineWidth: 0.7))
                }

                Button {
                    viewModel.refreshSSDHealth()
                } label: {
                    if viewModel.isScanningSSDHealth {
                        ProgressView().controlSize(.mini)
                    } else {
                        Label("Muat Ulang", systemImage: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.isScanningSSDHealth)
            }

            if let ssd, ssd.isAvailable {
                HStack(spacing: 16) {
                    ArcScoreGauge(
                        size: 116,
                        lineWidth: 10,
                        progress: Double(ssd.healthRemainingPercent) / 100.0,
                        accentColor: level.strokeColor,
                        secondaryColor: MacPulseTheme.accentStroke,
                        centerText: "\(ssd.healthRemainingPercent)%",
                        subtitle: "SISA UMUR",
                        centerFontSize: 27
                    )

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ssdStatTile(
                            title: "Total Tertulis (TBW)",
                            value: ssd.isDetailedNVMe ? String(format: "%.2f TB", ssd.tbwTerabytes) : "Terbatas",
                            hint: ssd.isDetailedNVMe ? ByteFormatting.format(ssd.dataUnitsWrittenBytes) : "Butuh NVMe UserClient",
                            accent: MacPulseTheme.accentStroke
                        )
                        ssdStatTile(
                            title: "Total Dibaca",
                            value: ssd.isDetailedNVMe ? String(format: "%.2f TB", ssd.totalReadTerabytes) : "-",
                            hint: ssd.isDetailedNVMe ? ByteFormatting.format(ssd.dataUnitsReadBytes) : "Data dasar diskutil",
                            accent: MacPulseTheme.secondarySeries
                        )
                        ssdStatTile(
                            title: "Keausan NAND",
                            value: ssd.isDetailedNVMe ? "\(ssd.percentageUsed)%" : "-",
                            hint: "Cadangan sel: \(ssd.availableSparePercent)%",
                            accent: level.strokeColor
                        )
                        ssdStatTile(
                            title: "Suhu SSD",
                            value: ssd.temperatureCelsius.map { String(format: "%.1f °C", $0) } ?? "-",
                            hint: "Aman < 65 °C",
                            accent: (ssd.temperatureCelsius ?? 0) >= 65 ? MacPulseTheme.warningStroke : MacPulseTheme.healthyStroke
                        )
                        ssdStatTile(
                            title: "Jam Nyala (POH)",
                            value: ssd.isDetailedNVMe ? "\(ssd.powerOnHours) jam" : "-",
                            hint: "\(ssd.powerCycles) siklus daya",
                            accent: MacPulseTheme.textPrimary
                        )
                        ssdStatTile(
                            title: "Unsafe Shutdown",
                            value: ssd.isDetailedNVMe ? "\(ssd.unsafeShutdowns) kali" : "-",
                            hint: "Media error: \(ssd.mediaErrors)",
                            accent: ssd.mediaErrors > 0 ? MacPulseTheme.criticalStroke : MacPulseTheme.healthyStroke
                        )
                    }
                }

                let swapGB = Double(viewModel.memorySnapshot?.swapUsedBytes ?? 0) / 1_000_000_000.0
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: swapGB >= 4.0 ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(swapGB >= 4.0 ? MacPulseTheme.warningStroke : MacPulseTheme.healthyStroke)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(swapGB >= 4.0 ? "Perhatian Dampak Swap Terhadap SSD" : "Kondisi Penulisan SSD Terkendali")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text(swapGB >= 4.0
                             ? String(format: "Swap SSD saat ini %.2f GB. Beban Swap tinggi mempercepat kenaikan TBW jika berlangsung terus-menerus. Pertimbangkan menutup atau membekukan aplikasi RAM berat.", swapGB)
                             : "Jaga ruang kosong SSD minimal 15 sampai 20% agar wear-leveling controller bekerja optimal. \(ssd.sourceNote)")
                            .font(.system(size: 10.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(swapGB >= 4.0 ? MacPulseTheme.warningSoftFill : MacPulseTheme.controlFill)
                )
            } else {
                Text(ssd?.sourceNote ?? "Belum ada data S.M.A.R.T. Klik Muat Ulang untuk mencoba membaca ulang.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .padding(.vertical, 16)
            }
        }
        .mpCard(padding: 15, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func ssdStatTile(title: String, value: String, hint: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(hint)
                .font(.system(size: 9.5).monospacedDigit())
                .foregroundColor(MacPulseTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }
}

// MARK: - Feature #2: Detailed Hardware Temperature Sensors & SMC Fans

struct HardwareSensorsCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let sensors = viewModel.hardwareSensors

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "thermometer.medium")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(tempColor(sensors?.peakCelsius))
                Text("Sensor Suhu (°C) & Monitor Kipas (SMC)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Spacer()
                if let peak = sensors?.peakCelsius {
                    Text(String(format: "Puncak %.1f °C", peak))
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundColor(tempColor(peak))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(tempColor(peak).opacity(0.14)))
                }
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                sensorTempTile(label: "CPU / SoC", celsius: sensors?.cpuCelsius, icon: "cpu")
                sensorTempTile(label: "GPU", celsius: sensors?.gpuCelsius, icon: "sparkles.tv")
                sensorTempTile(label: "SSD NAND", celsius: sensors?.ssdCelsius, icon: "internaldrive")
                sensorTempTile(label: "Baterai", celsius: sensors?.batteryCelsius, icon: "battery.75percent")
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tren Suhu Real-Time")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    InlineSparkline(
                        points: viewModel.tempHistory,
                        color: tempColor(sensors?.peakCelsius),
                        width: nil,
                        height: 26
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text("Pendinginan / Kipas SMC")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textSecondary)

                    if let sensors, !sensors.fans.isEmpty {
                        ForEach(sensors.fans) { fan in
                            HStack(spacing: 6) {
                                Image(systemName: "fanblades.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.accentStroke)
                                Text("Kipas \(fan.index + 1)")
                                    .font(.system(size: 10.5, weight: .medium))
                                Spacer()
                                Text(String(format: "%.0f RPM", fan.currentRPM))
                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }
                            ProgressView(value: fan.speedPercent, total: 100.0)
                                .tint(MacPulseTheme.accentStroke)
                        }
                    } else if sensors?.isFanless == true {
                        HStack(spacing: 6) {
                            Image(systemName: "wind")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.healthyStroke)
                            Text("Desain Tanpa Kipas (Fanless)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                        }
                    } else {
                        Text("Data RPM kipas tidak tersedia di sandbox/model ini.")
                            .font(.system(size: 10.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                }
                .frame(width: 245, alignment: .leading)
                .padding(9)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )
            }

            if let note = sensors?.sourceNote, !note.isEmpty {
                Text(note)
                    .font(.system(size: 10))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func tempColor(_ celsius: Double?) -> Color {
        guard let c = celsius else { return MacPulseTheme.textSecondary }
        if c >= 85 { return MacPulseTheme.criticalStroke }
        if c >= 70 { return MacPulseTheme.warningStroke }
        return MacPulseTheme.healthyStroke
    }

    private func sensorTempTile(label: String, celsius: Double?, icon: String) -> some View {
        let color = tempColor(celsius)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textSecondary)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .lineLimit(1)
            }
            Text(celsius.map { String(format: "%.1f °C", $0) } ?? "-")
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(celsius == nil ? MacPulseTheme.textSecondary : color)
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

// MARK: - Feature #3: Network Doctor & DNS Benchmark

struct NetworkDoctorCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let report = viewModel.networkDoctorReport

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "stethoscope")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.accentStroke)
                Text("Network Doctor & Benchmark DNS")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(MacPulseTheme.textPrimary)

                Spacer()

                Button {
                    viewModel.flushDNSCache()
                } label: {
                    Label("Flush DNS Cache", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.runNetworkDoctor()
                } label: {
                    if viewModel.isRunningNetworkDoctor {
                        ProgressView().controlSize(.mini)
                    } else {
                        Label("Jalankan Diagnosis", systemImage: "play.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
                .disabled(viewModel.isRunningNetworkDoctor)
            }

            if let report {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: report.diagnosisLevel == .healthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(report.diagnosisLevel.strokeColor)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(report.diagnosisTitle)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text(report.diagnosisDetail)
                            .font(.system(size: 10.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(report.diagnosisLevel.softFill)
                )

                HStack(spacing: 8) {
                    netMiniTile(
                        title: "Ping Router (\(report.gatewayIP ?? "Gateway"))",
                        value: report.gatewayPingMs.map { String(format: "%.1f ms", $0) } ?? "Tidak tersedia"
                    )
                    netMiniTile(
                        title: "Ping Internet (1.1.1.1)",
                        value: report.internetPingMs.map { String(format: "%.1f ms", $0) } ?? "Timeout"
                    )
                    netMiniTile(
                        title: "DNS Aktif",
                        value: report.currentDNSServers.isEmpty ? "Default ISP" : report.currentDNSServers.prefix(2).joined(separator: ", ")
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    let maxMs = max(30.0, report.dnsBenchmarks.compactMap(\.latencyMs).max() ?? 30.0)
                    ForEach(report.dnsBenchmarks) { item in
                        HStack(spacing: 10) {
                            HStack(spacing: 5) {
                                Text(item.name)
                                    .font(.system(size: 11, weight: item.isFastest ? .bold : .medium))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                    .lineLimit(1)
                                if item.isFastest {
                                    Text("Tercepat")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundColor(MacPulseTheme.healthy)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(MacPulseTheme.healthySoftFill))
                                }
                            }
                            .frame(width: 215, alignment: .leading)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(MacPulseTheme.gaugeTrack)
                                        .frame(height: 8)
                                    if let ms = item.latencyMs {
                                        let ratio = min(1.0, max(0.06, ms / maxMs))
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(item.isFastest ? MacPulseTheme.healthyStroke : MacPulseTheme.accentStroke)
                                            .frame(width: geo.size.width * ratio, height: 8)
                                    }
                                }
                                .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 14)

                            Text(item.latencyMs.map { String(format: "%.0f ms", $0) } ?? "Timeout")
                                .font(.system(size: 11, weight: .bold).monospacedDigit())
                                .foregroundColor(item.latencyMs == nil ? MacPulseTheme.textSecondary : MacPulseTheme.textPrimary)
                                .frame(width: 60, alignment: .trailing)
                        }
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )
            } else {
                Text("Bandingkan latensi router lokal vs internet serta kecepatan DNS (ISP, Cloudflare, Google, Quad9) untuk menemukan penyebab koneksi terasa lambat.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
        }
        .mpCard(padding: 13, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func netMiniTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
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
}

// MARK: - Features #5, #6, #7, #8: Maintenance Digest, Updates, Shortcuts & Report Export

struct AutomationAndReportSettingsCard: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ekosistem, Otomatisasi Shortcuts & Laporan Kesehatan")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(MacPulseTheme.textPrimary)

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    // #5 Smart Maintenance Digest
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle("Ringkasan Pemeliharaan Mingguan (Notifikasi Beraksi)", isOn: $viewModel.settings.maintenanceDigestEnabled)
                            .font(.system(size: 11.5, weight: .semibold))
                            .disabled(!viewModel.settings.notificationsEnabled)
                        HStack {
                            Text("Ambang sampah aman + Trash")
                                .font(.system(size: 10.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                            Spacer()
                            Text(String(format: "%.0f GB", viewModel.settings.maintenanceDigestThresholdGB))
                                .font(.system(size: 11, weight: .bold).monospacedDigit())
                                .foregroundColor(MacPulseTheme.accent)
                        }
                        Slider(value: $viewModel.settings.maintenanceDigestThresholdGB, in: 2...20, step: 1)
                            .disabled(!viewModel.settings.notificationsEnabled || !viewModel.settings.maintenanceDigestEnabled)
                    }

                    Divider().opacity(0.45)

                    // #6 GitHub Update Checker
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Pembaruan MacPulse (GitHub Releases)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text("Versi terpasang: v\(viewModel.appVersionString)")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                            }
                            Spacer()
                            Button {
                                viewModel.checkForUpdates()
                            } label: {
                                if viewModel.isCheckingUpdates {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Text("Cek Pembaruan")
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isCheckingUpdates)
                        }

                        if let update = viewModel.updateCheckResult {
                            HStack(spacing: 8) {
                                Text(update.statusMessage)
                                    .font(.system(size: 10.5))
                                    .foregroundColor(update.hasUpdate ? MacPulseTheme.healthy : MacPulseTheme.textSecondary)
                                Spacer()
                                if update.hasUpdate, let urlStr = update.releaseURL, let url = URL(string: urlStr) {
                                    Button("Buka Rilis") {
                                        NSWorkspace.shared.open(url)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                            }
                        }
                    }

                    Divider().opacity(0.45)

                    // #8 Export Health Snapshot Report
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Ekspor Laporan Kesehatan Mac")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text("Simpan snapshot SSD, TBW, suhu, RAM, dan jaringan ke Markdown.")
                                .font(.system(size: 10.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        Spacer()
                        Button("Salin") {
                            viewModel.copyHealthReportToClipboard()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button("Ekspor .md") {
                            viewModel.exportHealthReportToFile()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(MacPulseTheme.accentSolidFill)
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider().opacity(0.45)

                // #7 Apple Shortcuts & Deep-Link URLs
                VStack(alignment: .leading, spacing: 6) {
                    Text("Apple Shortcuts & Deep-Link (macpulse://)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Text("Salin tautan berikut ke Apple Shortcuts, Raycast, atau Alfred untuk otomatisasi 1-klik.")
                        .font(.system(size: 10.5))
                        .foregroundColor(MacPulseTheme.textSecondary)

                    ForEach(DeepLinkRouter.sampleLinks, id: \.url) { link in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(link.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                                Text(link.url)
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(MacPulseTheme.accent)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button("Salin") {
                                viewModel.copyDeepLinkURL(link.url)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
        }
    }
}
