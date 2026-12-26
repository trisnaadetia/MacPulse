import SwiftUI

struct CommandPaletteEntry: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let shortcutHint: String
    let action: () -> Void
}

struct CommandPaletteOverlay: View {
    @ObservedObject var viewModel: MacPulseViewModel

    private var entries: [CommandPaletteEntry] {
        var list: [CommandPaletteEntry] = []

        for tab in DesktopTab.allCases {
            list.append(
                CommandPaletteEntry(
                    id: "tab-\(tab.id)",
                    title: "Buka \(tab.rawValue)",
                    subtitle: "Navigasi · \(tab.group.rawValue)",
                    icon: tab.systemImage,
                    shortcutHint: "⌘\(tab.shortcutDigit.character)",
                    action: {
                        viewModel.desktopTab = tab
                        viewModel.closeCommandPalette()
                    }
                )
            )
        }

        list.append(
            CommandPaletteEntry(
                id: "act-refresh",
                title: "Refresh Semua Telemetri",
                subtitle: "Perbarui CPU, RAM, SSD, Baterai, dan Folder",
                icon: "arrow.clockwise",
                shortcutHint: "⌘R",
                action: {
                    viewModel.refreshAll(forceHistoryLog: true)
                    viewModel.scanListeningPorts()
                    viewModel.scanDockerStatus()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-treemap",
                title: "Tampilkan Treemap Storage",
                subtitle: "Peta visual blok penyimpanan di Storage Explorer",
                icon: "square.grid.3x2.fill",
                shortcutHint: "",
                action: {
                    viewModel.desktopTab = .storage
                    viewModel.desktopStorageSubTab = .explorer
                    viewModel.explorerViewMode = .treemap
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-cleaner",
                title: "Pindai Pembersih (Dev & Sisa Aplikasi)",
                subtitle: "Cari cache toolchain, proyek >30 hari, dan orphan ~/Library",
                icon: "archivebox.fill",
                shortcutHint: "⌘5",
                action: {
                    viewModel.desktopTab = .cleaner
                    viewModel.scanSmartDevCleanup()
                    viewModel.scanInstalledApps()
                    viewModel.scanOrphans()
                    viewModel.closeCommandPalette()
                }
            )
        )

        if viewModel.isAwakeActive {
            list.append(
                CommandPaletteEntry(
                    id: "act-awake-off",
                    title: "Matikan Keep-Awake",
                    subtitle: "Kembalikan mode tidur normal MacBook",
                    icon: "moon.zzz.fill",
                    shortcutHint: "",
                    action: {
                        viewModel.stopAwake(reason: "Keep-Awake dimatikan lewat Command Palette.")
                        viewModel.closeCommandPalette()
                    }
                )
            )
        } else {
            list.append(
                CommandPaletteEntry(
                    id: "act-awake-30",
                    title: "Aktifkan Keep-Awake 30 Menit",
                    subtitle: "Cegah Mac tidur selama 30 menit",
                    icon: "cup.and.saucer.fill",
                    shortcutHint: "",
                    action: {
                        viewModel.startAwake(durationMinutes: 30)
                        viewModel.closeCommandPalette()
                    }
                )
            )
            list.append(
                CommandPaletteEntry(
                    id: "act-awake-60",
                    title: "Aktifkan Keep-Awake 1 Jam",
                    subtitle: "Cegah Mac tidur selama 60 menit",
                    icon: "cup.and.saucer.fill",
                    shortcutHint: "",
                    action: {
                        viewModel.startAwake(durationMinutes: 60)
                        viewModel.closeCommandPalette()
                    }
                )
            )
        }

        list.append(
            CommandPaletteEntry(
                id: "act-focus-25",
                title: "Mulai Timer Fokus 25 Menit",
                subtitle: "Sesi fokus kerja dengan Keep-Awake terhubung",
                icon: "timer",
                shortcutHint: "⌘7",
                action: {
                    viewModel.selectFocusPreset(label: "Fokus 25m", minutes: 25)
                    viewModel.startOrResumeFocus()
                    viewModel.desktopTab = .focus
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-duplicates",
                title: "Pindai File Duplikat (SHA-256)",
                subtitle: "Temukan file kembar di Downloads, Desktop, dan Documents",
                icon: "doc.on.doc.fill",
                shortcutHint: "⌘5",
                action: {
                    viewModel.desktopTab = .cleaner
                    viewModel.cleanerSubTab = .duplicates
                    viewModel.scanDuplicates()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-startup",
                title: "Buka Startup Agents (LaunchAgents)",
                subtitle: "Kelola agen latar yang berjalan saat Mac menyala",
                icon: "gearshape.2.fill",
                shortcutHint: "⌘8",
                action: {
                    viewModel.desktopTab = .startupAgents
                    viewModel.scanLaunchAgents()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-snapshot-diff",
                title: "Simpan Snapshot Folder (Diff)",
                subtitle: "Catat ukuran folder sekarang untuk perbandingan Storage Diff",
                icon: "camera.aperture",
                shortcutHint: "⌘2",
                action: {
                    viewModel.saveManualFolderSnapshot()
                    viewModel.desktopTab = .storage
                    viewModel.desktopStorageSubTab = .history
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-wifi-check",
                title: "Cek Kesehatan Wi-Fi & Ping",
                subtitle: "Ukur sinyal RSSI, kecepatan tautan, dan jaringan per proses",
                icon: "wifi",
                shortcutHint: "⌘3",
                action: {
                    viewModel.desktopTab = .telemetry
                    viewModel.refreshNetworkDetails()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-smart-clean",
                title: "Jalankan Smart Clean (System Junk)",
                subtitle: "Pindai log diagnostik, Mail downloads, installer lama, & broken login items",
                icon: "sparkles",
                shortcutHint: "⌘5",
                action: {
                    viewModel.desktopTab = .cleaner
                    viewModel.cleanerSubTab = .smartClean
                    viewModel.scanSystemJunk()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-browser-clean",
                title: "Bersihkan Cache & Cookie Browser",
                subtitle: "Safari, Chrome, Arc, Brave, Firefox, dan Microsoft Edge",
                icon: "globe",
                shortcutHint: "⌘5",
                action: {
                    viewModel.desktopTab = .cleaner
                    viewModel.cleanerSubTab = .browser
                    viewModel.scanBrowsers()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-photo-finder",
                title: "Cari Foto Mirip & Buram",
                subtitle: "Deteksi foto kembar perceptual (dHash) dan foto kurang tajam",
                icon: "photo.on.rectangle.angled",
                shortcutHint: "⌘5",
                action: {
                    viewModel.desktopTab = .cleaner
                    viewModel.cleanerSubTab = .photos
                    viewModel.scanPhotos()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-ssd-timeline",
                title: "Lihat Timeline Pembengkakan SSD",
                subtitle: "Lacak folder mana yang bikin SSD penuh hari ini",
                icon: "clock.arrow.circlepath",
                shortcutHint: "⌘2",
                action: {
                    viewModel.desktopTab = .storage
                    viewModel.desktopStorageSubTab = .history
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-memory-watchdog",
                title: "Cek Memory Leak & App Freeze",
                subtitle: "Deteksi kenaikan RAM tak wajar dan bekukan aplikasi idle berat",
                icon: "waveform.path.ecg",
                shortcutHint: "⌘3",
                action: {
                    viewModel.desktopTab = .telemetry
                    viewModel.refreshNetworkDetails()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-speed-test",
                title: "Jalankan Uji Kecepatan Internet (Speed Test)",
                subtitle: "Ukur Mbps unduh/unggah & Bufferbloat RPM lewat Apple networkQuality",
                icon: "speedometer",
                shortcutHint: "⌘3",
                action: {
                    viewModel.desktopTab = .telemetry
                    viewModel.runSpeedTest()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-ssd-smart",
                title: "Cek Kesehatan SSD (S.M.A.R.T. & TBW)",
                subtitle: "Pantau sisa umur NAND, total tertulis TBW, jam nyala, dan suhu SSD",
                icon: "internaldrive.fill",
                shortcutHint: "⌘2",
                action: {
                    viewModel.desktopTab = .storage
                    viewModel.desktopStorageSubTab = .smartHealth
                    viewModel.refreshSSDHealth()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-network-doctor",
                title: "Jalankan Network Doctor & Benchmark DNS",
                subtitle: "Bandingkan ping router, internet, dan Cloudflare/Google/Quad9 DNS",
                icon: "stethoscope",
                shortcutHint: "⌘3",
                action: {
                    viewModel.desktopTab = .telemetry
                    viewModel.runNetworkDoctor()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-flush-dns",
                title: "Flush DNS Cache",
                subtitle: "Bersihkan cache DNS macOS agar resolusi domain kembali segar",
                icon: "arrow.triangle.2.circlepath",
                shortcutHint: "",
                action: {
                    viewModel.flushDNSCache()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-export-report",
                title: "Ekspor Laporan Kesehatan Mac (.md)",
                subtitle: "Simpan snapshot SSD, TBW, RAM, suhu, dan jaringan ke file Markdown",
                icon: "doc.text.fill",
                shortcutHint: "",
                action: {
                    viewModel.exportHealthReportToFile()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-copy-report",
                title: "Salin Laporan Kesehatan ke Clipboard",
                subtitle: "Format Markdown siap tempel untuk catatan atau troubleshooting",
                icon: "doc.on.clipboard",
                shortcutHint: "",
                action: {
                    viewModel.copyHealthReportToClipboard()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-check-updates",
                title: "Cek Pembaruan MacPulse di GitHub",
                subtitle: "Periksa versi rilis terbaru di repositori trisnaadetia/MacPulse",
                icon: "arrow.down.circle",
                shortcutHint: "",
                action: {
                    viewModel.desktopTab = .settings
                    viewModel.checkForUpdates()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-privacy-hub",
                title: "Buka Privasi, Kamera/Mikrofon & Linimasa Insiden",
                subtitle: "Pantau mic/kamera aktif, auto-clear clipboard, panas, dan crash",
                icon: "lock.shield.fill",
                shortcutHint: "⌘0",
                action: {
                    viewModel.desktopTab = .privacy
                    viewModel.refreshIncidentTimeline()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-ssd-benchmark",
                title: "Jalankan Benchmark Kecepatan SSD (Baca/Tulis)",
                subtitle: "Ukur MB/s sekuensial NVMe dengan file sementara F_NOCACHE",
                icon: "gauge.with.dots.needle.67percent",
                shortcutHint: "⌘2",
                action: {
                    viewModel.desktopTab = .storage
                    viewModel.desktopStorageSubTab = .smartHealth
                    viewModel.runDiskBenchmark()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-bluetooth-hub",
                title: "Cek Baterai Bluetooth & USB-C / Thunderbolt",
                subtitle: "AirPods, Magic Mouse/Keyboard, daya charger, dan kecepatan port",
                icon: "airpodspro",
                shortcutHint: "⌘4",
                action: {
                    viewModel.desktopTab = .battery
                    viewModel.refreshBluetoothPeripherals()
                    viewModel.refreshHardwarePorts()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-clear-clipboard",
                title: "Kosongkan Clipboard Sekarang",
                subtitle: "Hapus segera teks, password, atau API key dari clipboard",
                icon: "trash.slash",
                shortcutHint: "",
                action: {
                    viewModel.clearClipboardNow()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-reload-widgets",
                title: "Segarkan Widget Desktop MacPulse",
                subtitle: "Sinkronisasi data terbaru ke MacPulseWidgets.appex",
                icon: "widget.small",
                shortcutHint: "",
                action: {
                    viewModel.reloadWidgetsNow()
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-hotspot-mode",
                title: viewModel.settings.hotspotQuotaModeEnabled ? "Matikan Mode Hotspot (Radar Kuota)" : "Aktifkan Mode Hotspot (Radar Kuota)",
                subtitle: "Pantau aplikasi latar belakang penyedot kuota internet",
                icon: "personalhotspot",
                shortcutHint: "",
                action: {
                    viewModel.toggleHotspotQuotaMode()
                    viewModel.desktopTab = .telemetry
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-notch-hud",
                title: viewModel.settings.notchHUDEnabled ? "Matikan Notch Hover HUD" : "Aktifkan Notch Hover HUD",
                subtitle: "Tampilkan pil interaktif saat kursor menyentuh tepi atas layar",
                icon: "menubar.rectangle",
                shortcutHint: "",
                action: {
                    viewModel.toggleNotchHUD()
                    viewModel.closeCommandPalette()
                }
            )
        )

        if !viewModel.frozenProcesses.isEmpty {
            list.append(
                CommandPaletteEntry(
                    id: "act-thaw-all",
                    title: "Cairkan Semua Aplikasi Dibekukan (\(viewModel.frozenProcesses.count))",
                    subtitle: "Lanjutkan kembali seluruh proses yang sedang dijeda (SIGCONT)",
                    icon: "sun.max.fill",
                    shortcutHint: "",
                    action: {
                        viewModel.thawAllFrozenProcesses()
                        viewModel.closeCommandPalette()
                    }
                )
            )
        }

        list.append(
            CommandPaletteEntry(
                id: "act-context-profile",
                title: "Ganti Profil Konteks (Meeting / Coding / Otomatis)",
                subtitle: "Atur profil Keep-Awake dan pemantauan cerdas di Fokus & Awake",
                icon: "sparkles",
                shortcutHint: "⌘7",
                action: {
                    viewModel.desktopTab = .focus
                    viewModel.closeCommandPalette()
                }
            )
        )

        list.append(
            CommandPaletteEntry(
                id: "act-audit",
                title: "Putar Ulang Onboarding & Quick Health Audit",
                subtitle: "Periksa izin macOS dan hitung skor kesehatan Mac",
                icon: "stethoscope",
                shortcutHint: "",
                action: {
                    viewModel.closeCommandPalette()
                    viewModel.replayOnboarding()
                }
            )
        )

        for folder in viewModel.folders.prefix(4) {
            list.append(
                CommandPaletteEntry(
                    id: "fld-\(folder.id)",
                    title: "Buka \(folder.name) di Finder",
                    subtitle: "\(ByteFormatting.format(folder.sizeBytes)) · \(folder.path)",
                    icon: "folder.fill",
                    shortcutHint: "",
                    action: {
                        viewModel.revealInFinder(path: folder.path)
                        viewModel.closeCommandPalette()
                    }
                )
            )
        }

        for port in viewModel.listeningPorts.prefix(4) {
            list.append(
                CommandPaletteEntry(
                    id: "port-\(port.id)",
                    title: "Salin http://localhost:\(port.port) (\(port.processName))",
                    subtitle: "PID \(port.pid) · Alamat \(port.address)",
                    icon: "network",
                    shortcutHint: "",
                    action: {
                        viewModel.copyToClipboard("http://localhost:\(port.port)", label: "URL Port :\(port.port)")
                        viewModel.closeCommandPalette()
                    }
                )
            )
        }

        let q = viewModel.commandPaletteQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return list }
        return list.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }

    var body: some View {
        let filtered = entries

        ZStack(alignment: .top) {
            Color.black.opacity(0.42)
                .onTapGesture { viewModel.closeCommandPalette() }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(MacPulseTheme.accent)

                    TextField("Cari tab, perintah cepat, folder, atau port localhost...", text: $viewModel.commandPaletteQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .onSubmit {
                            if let first = filtered.first {
                                first.action()
                            }
                        }

                    Button {
                        viewModel.closeCommandPalette()
                    } label: {
                        Text("Esc")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(MacPulseTheme.controlFill)
                            )
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tutup Command Palette")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Divider().opacity(0.6)

                ScrollView {
                    VStack(spacing: 3) {
                        if filtered.isEmpty {
                            Text("Tidak ada aksi yang cocok.")
                                .font(.system(size: 12))
                                .foregroundColor(MacPulseTheme.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 80)
                        } else {
                            ForEach(filtered.prefix(12)) { entry in
                                Button(action: entry.action) {
                                    HStack(spacing: 10) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                .fill(MacPulseTheme.controlFill)
                                                .frame(width: 28, height: 28)
                                            Image(systemName: entry.icon)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.accent)
                                        }
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(entry.title)
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundColor(MacPulseTheme.textPrimary)
                                                .lineLimit(1)
                                            Text(entry.subtitle)
                                                .font(.system(size: 10.5))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        if !entry.shortcutHint.isEmpty {
                                            Text(entry.shortcutHint)
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                        .fill(MacPulseTheme.controlFill)
                                                )
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                            .fill(Color.clear)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: 340)
            }
            .frame(width: 520)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 18, y: 8)
            .padding(.top, 64)
        }
        .onExitCommand { viewModel.closeCommandPalette() }
    }
}
