import SwiftUI
import AppKit

struct CleanerView: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        VStack(spacing: 0) {
            heroSummaryCard
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 10)

            subTabBar
                .padding(.horizontal, 18)
                .padding(.bottom, 10)

            if let errMsg = viewModel.cleanerActionError {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(MacPulseTheme.critical)
                    Text(errMsg)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(2)
                    Spacer()
                    Button("Buka Privasi App") {
                        viewModel.openAppManagementPrivacySettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Button {
                        viewModel.cleanerActionError = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tutup pesan error pembersih")
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.criticalSoftFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .strokeBorder(MacPulseTheme.criticalStroke.opacity(0.28), lineWidth: 0.8)
                )
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }

            Group {
                switch viewModel.cleanerSubTab {
                case .smartClean:
                    SmartCleanPane(viewModel: viewModel)
                case .browser:
                    BrowserCleanerPane(viewModel: viewModel)
                case .photos:
                    PhotoCleanerPane(viewModel: viewModel)
                case .devCleanup:
                    devCleanupPane
                case .uninstaller:
                    appUninstallerPane
                case .orphans:
                    orphansPane
                case .duplicates:
                    duplicatesPane
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var heroSummaryCard: some View {
        let smartBytes = viewModel.systemJunkGroups.reduce(Int64(0)) { $0 + max(0, $1.totalBytes) }
        let devBytes = viewModel.devCleanupItems.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
        let dupBytes = viewModel.duplicateGroups.reduce(Int64(0)) { $0 + max(0, $1.reclaimableBytes) }
        let photoBytes = viewModel.similarPhotoGroups.reduce(Int64(0)) { $0 + max(0, $1.reclaimableBytes) }
        let isAnyScanning = viewModel.isScanningSystemJunk || viewModel.isScanningBrowsers || viewModel.isScanningPhotos || viewModel.isScanningDevCleanup || viewModel.isScanningInstalledApps || viewModel.isScanningOrphans || viewModel.isScanningDuplicates

        return HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(MacPulseTheme.accentSoftFill)
                    .frame(width: 52, height: 52)
                Image(systemName: "archivebox.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(MacPulseTheme.accentOnSoft)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("POTENSI RUANG AMAN")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.5)
                    .foregroundColor(MacPulseTheme.textSecondary)

                Text(ByteFormatting.format(viewModel.totalReclaimableBytes))
                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(MacPulseTheme.textPrimary)

                HStack(spacing: 6) {
                    breakdownChip(label: "Smart Clean", value: ByteFormatting.format(smartBytes), tint: MacPulseTheme.accentSoftFill, textColor: MacPulseTheme.accentOnSoft)
                    breakdownChip(label: "Dev", value: ByteFormatting.format(devBytes), tint: MacPulseTheme.warningSoftFill, textColor: MacPulseTheme.warningOnSoft)
                    breakdownChip(label: "Duplikat", value: ByteFormatting.format(dupBytes), tint: MacPulseTheme.healthySoftFill, textColor: MacPulseTheme.healthy)
                    breakdownChip(label: "Foto", value: ByteFormatting.format(photoBytes), tint: MacPulseTheme.controlFill, textColor: MacPulseTheme.textSecondary)
                }
            }

            Spacer()

            Button {
                viewModel.scanSystemJunk()
                viewModel.scanBrowsers()
                viewModel.scanPhotos()
                viewModel.scanSmartDevCleanup()
                viewModel.scanInstalledApps()
                viewModel.scanOrphans()
                viewModel.scanDuplicates()
            } label: {
                HStack(spacing: 6) {
                    if isAnyScanning {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    Text(isAnyScanning ? "Memindai..." : "Pindai Semua")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.accentSolidFill)
                )
                .foregroundColor(.white)
            }
            .buttonStyle(InteractiveTileButtonStyle())
            .disabled(isAnyScanning)
        }
        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func breakdownChip(label: String, value: String, tint: Color, textColor: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
            Text(value)
                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                .fill(tint)
        )
        .foregroundColor(textColor)
    }

    private var subTabBar: some View {
        HStack(spacing: 3) {
            ForEach(CleanerSubTab.allCases) { sub in
                let active = viewModel.cleanerSubTab == sub
                Button {
                    viewModel.cleanerSubTab = sub
                    if sub == .smartClean && viewModel.systemJunkGroups.isEmpty { viewModel.scanSystemJunk() }
                    if sub == .browser && viewModel.browserProfiles.isEmpty { viewModel.scanBrowsers() }
                    if sub == .photos && viewModel.similarPhotoGroups.isEmpty && viewModel.blurryPhotos.isEmpty && viewModel.scannedPhotoCount == 0 {
                        viewModel.scanPhotos()
                    }
                } label: {
                    Text(sub.rawValue)
                        .font(.system(size: 11, weight: active ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .fill(active ? MacPulseTheme.card : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                .strokeBorder(active ? MacPulseTheme.border : Color.clear, lineWidth: 0.8)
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
    }

    // MARK: - 1. Smart Dev Cleanup

    private var devCleanupPane: some View {
        let filtered = viewModel.devCleanupStaleOnly
            ? viewModel.devCleanupItems.filter(\.isStale30Days)
            : viewModel.devCleanupItems
        let selectedItems = filtered.filter { viewModel.selectedCleanupIDs.contains($0.id) }

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Toggle("Hanya Proyek & Cache >30 Hari", isOn: $viewModel.devCleanupStaleOnly)
                    .font(.system(size: 11.5, weight: .medium))

                Spacer()

                if !filtered.isEmpty {
                    Button("Pilih Semua") {
                        for item in filtered {
                            viewModel.selectedCleanupIDs.insert(item.id)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Kosongkan Pilihan") {
                        for item in filtered {
                            viewModel.selectedCleanupIDs.remove(item.id)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Button("Pindai Ulang") {
                    viewModel.scanSmartDevCleanup()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 6) {
                    if viewModel.isScanningDevCleanup && filtered.isEmpty {
                        ProgressView("Memindai cache developer & proyek lama...")
                            .frame(maxWidth: .infinity, minHeight: 220)
                    } else if filtered.isEmpty {
                        emptyCleanerCard(
                            icon: "checkmark.seal.fill",
                            title: viewModel.devCleanupStaleOnly ? "Tidak Ada Proyek >30 Hari" : "Belum Ada Cache Developer Besar",
                            detail: "Tidak ditemukan cache toolchain atau artefak proyek di atas 5 MB pada kriteria ini.",
                            actionTitle: "Pindai Ulang"
                        ) {
                            viewModel.scanSmartDevCleanup()
                        }
                    } else {
                        ForEach(filtered) { item in
                            cleanupItemRow(item: item)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }

            if !selectedItems.isEmpty {
                batchSelectionBar(selectedItems: selectedItems, buttonTitle: "Pindahkan Terpilih ke Trash")
            }
        }
    }

    // MARK: - 2. App Uninstaller

    private var appUninstallerPane: some View {
        let selectedApp = viewModel.installedApps.first { $0.id == viewModel.selectedUninstallAppID }

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Aplikasi Terpasang (\(viewModel.installedApps.count))")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    Spacer()
                    Button {
                        viewModel.scanInstalledApps()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .accessibilityLabel("Muat ulang daftar aplikasi")
                }

                if viewModel.isScanningInstalledApps && viewModel.installedApps.isEmpty {
                    ProgressView("Memindai /Applications...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.installedApps.isEmpty {
                    emptyCleanerCard(
                        icon: "app.dashed",
                        title: "Tidak Ada Aplikasi Pihak Ketiga",
                        detail: "Aplikasi sistem macOS dilindungi otomatis. Tidak ada aplikasi non-Apple terdeteksi.",
                        actionTitle: "Pindai Ulang"
                    ) {
                        viewModel.scanInstalledApps()
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 5) {
                            ForEach(viewModel.installedApps) { app in
                                let active = app.id == viewModel.selectedUninstallAppID
                                Button {
                                    viewModel.selectInstalledApp(app)
                                } label: {
                                    HStack(spacing: 9) {
                                        appBundleIcon(path: app.path, size: 28)
                                        VStack(alignment: .leading, spacing: 1) {
                                            HStack(spacing: 5) {
                                                Text(app.name)
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundColor(active ? MacPulseTheme.accentOnSoft : MacPulseTheme.textPrimary)
                                                    .lineLimit(1)
                                                if CleanerService.requiresAdminPrivilegeToTrash(path: app.path) {
                                                    Text("Admin")
                                                        .font(.system(size: 8.5, weight: .semibold))
                                                        .padding(.horizontal, 5)
                                                        .padding(.vertical, 1)
                                                        .background(
                                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                                .fill(MacPulseTheme.warningSoftFill)
                                                        )
                                                        .foregroundColor(MacPulseTheme.warningOnSoft)
                                                }
                                            }
                                            Text("v\(app.version)")
                                                .font(.system(size: 10))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                        }
                                        Spacer()
                                        Text(ByteFormatting.format(app.sizeBytes))
                                            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                                            .foregroundColor(MacPulseTheme.textPrimary)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                            .fill(active ? MacPulseTheme.accentSoftFill : MacPulseTheme.card)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                                            .strokeBorder(active ? MacPulseTheme.accent.opacity(0.35) : MacPulseTheme.border, lineWidth: 0.8)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .frame(width: 280)

            VStack(alignment: .leading, spacing: 10) {
                if let app = selectedApp {
                    HStack(spacing: 12) {
                        appBundleIcon(path: app.path, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.name)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text(app.bundleIdentifier ?? app.path)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(MacPulseTheme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button("Finder") {
                            viewModel.revealInFinder(path: app.path)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)

                    HStack {
                        Text("File Terkait di ~/Library (\(viewModel.selectedAppLeftovers.count))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Spacer()
                        if !viewModel.selectedAppLeftovers.isEmpty {
                            Button("Pilih Semua") {
                                for item in viewModel.selectedAppLeftovers {
                                    viewModel.selectedCleanupIDs.insert(item.id)
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }

                    ScrollView {
                        VStack(spacing: 6) {
                            if viewModel.isScanningAppLeftovers {
                                ProgressView("Mencari file dukungan & cache terkait...")
                                    .frame(maxWidth: .infinity, minHeight: 160)
                            } else if viewModel.selectedAppLeftovers.isEmpty {
                                Text("Tidak ditemukan folder pendukung terpisah di ~/Library untuk aplikasi ini.")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                    .frame(maxWidth: .infinity, minHeight: 120)
                            } else {
                                ForEach(viewModel.selectedAppLeftovers) { item in
                                    cleanupItemRow(item: item)
                                }
                            }
                        }
                    }

                    let chosenLeftovers = viewModel.selectedAppLeftovers.filter { viewModel.selectedCleanupIDs.contains($0.id) }
                    let appBundleItem = CleanupItem(
                        title: "\(app.name).app",
                        subtitle: "Bundel Aplikasi Utama",
                        categoryLabel: "Aplikasi",
                        path: app.path,
                        sizeBytes: app.sizeBytes,
                        modifiedAt: nil,
                        isStale30Days: false,
                        isAppBundle: true,
                        canMoveToTrash: CleanerService.isSafeAppBundleToTrash(path: app.path)
                    )
                    let uninstallBatch = (appBundleItem.canMoveToTrash ? [appBundleItem] : []) + chosenLeftovers
                    let totalUninstallBytes = uninstallBatch.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }

                    HStack {
                        if viewModel.isTrashingBatch {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("Memindahkan item ke Trash (menunggu otorisasi macOS jika diminta)...")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Total Dipindahkan ke Trash")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(MacPulseTheme.textSecondary)
                                Text("\(uninstallBatch.count) item · \(ByteFormatting.format(totalUninstallBytes))")
                                    .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundColor(MacPulseTheme.textPrimary)
                            }
                        }
                        Spacer()
                        Button("Uninstall ke Trash") {
                            viewModel.requestBatchMoveToTrash(items: uninstallBatch)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(MacPulseTheme.criticalSolidFill)
                        .controlSize(.regular)
                        .disabled(uninstallBatch.isEmpty || viewModel.isTrashingBatch)
                    }
                    .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
                } else {
                    emptyCleanerCard(
                        icon: "hand.point.left.fill",
                        title: "Pilih Aplikasi di Sebelah Kiri",
                        detail: "MacPulse akan memindai Application Support, Caches, Containers, Preferences, dan Logs yang terkait sebelum uninstall.",
                        actionTitle: nil
                    ) {}
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    // MARK: - 3. Sisa Aplikasi Terhapus (Orphans)

    private var orphansPane: some View {
        let selectedOrphans = viewModel.orphanItems.filter { viewModel.selectedCleanupIDs.contains($0.id) }

        return VStack(spacing: 0) {
            HStack {
                Text("Folder di ~/Library yang aplikasinya tidak lagi ditemukan di Mac Anda.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
                Spacer()
                Button("Pindai Sisa") {
                    viewModel.scanOrphans()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 6) {
                    if viewModel.isScanningOrphans && viewModel.orphanItems.isEmpty {
                        ProgressView("Memindai ~/Library untuk sisa aplikasi terhapus...")
                            .frame(maxWidth: .infinity, minHeight: 220)
                    } else if viewModel.orphanItems.isEmpty {
                        emptyCleanerCard(
                            icon: "sparkles",
                            title: "Tidak Ada Sisa Aplikasi Terhapus",
                            detail: "Tidak ditemukan folder yatim di atas 5 MB di ~/Library yang aman dipindahkan.",
                            actionTitle: "Pindai Ulang"
                        ) {
                            viewModel.scanOrphans()
                        }
                    } else {
                        ForEach(viewModel.orphanItems) { item in
                            cleanupItemRow(item: item)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }

            if !selectedOrphans.isEmpty {
                batchSelectionBar(selectedItems: selectedOrphans, buttonTitle: "Pindahkan Terpilih ke Trash")
            }
        }
    }

    // MARK: - 4. File Duplikat (SHA-256 Bertahap)

    private var duplicatesPane: some View {
        let allDupEntries = viewModel.duplicateGroups.flatMap(\.files)
        let selectedDupItems: [CleanupItem] = allDupEntries.compactMap { entry in
            guard viewModel.selectedCleanupIDs.contains(entry.id) else { return nil }
            return CleanupItem(
                title: entry.name,
                subtitle: "File Duplikat Identik",
                categoryLabel: "Duplikat",
                path: entry.path,
                sizeBytes: entry.sizeBytes,
                modifiedAt: entry.modifiedAt,
                isStale30Days: false,
                isAppBundle: false,
                canMoveToTrash: entry.canMoveToTrash
            )
        }

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Min:")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(MacPulseTheme.textSecondary)
                ForEach([1, 5, 20], id: \.self) { mb in
                    let active = viewModel.duplicateMinMB == mb
                    Button("\(mb) MB") {
                        viewModel.duplicateMinMB = mb
                        viewModel.scanDuplicates()
                    }
                    .buttonStyle(.bordered)
                    .tint(active ? MacPulseTheme.accentSolidFill : MacPulseTheme.neutralSlate)
                    .controlSize(.small)
                }

                Spacer()

                Button("Pilih Folder...") {
                    viewModel.chooseCustomDuplicateRoot()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                if !viewModel.duplicateGroups.isEmpty {
                    Button("Pilih Duplikat Otomatis") {
                        viewModel.autoSelectDuplicateFiles()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Button("Pindai Duplikat") {
                    viewModel.scanDuplicates()
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.small)
                .disabled(viewModel.isScanningDuplicates)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 9) {
                    if viewModel.isScanningDuplicates && viewModel.duplicateGroups.isEmpty {
                        ProgressView("Memindai file kembar (Ukuran -> Hash Parsial -> SHA-256)...")
                            .frame(maxWidth: .infinity, minHeight: 220)
                    } else if viewModel.duplicateGroups.isEmpty {
                        emptyCleanerCard(
                            icon: "doc.on.doc.fill",
                            title: "Belum Ada File Duplikat >= \(viewModel.duplicateMinMB) MB",
                            detail: "Memindai Downloads, Desktop, Documents, Movies, dan Pictures menggunakan verifikasi SHA-256.",
                            actionTitle: "Pindai Sekarang"
                        ) {
                            viewModel.scanDuplicates()
                        }
                    } else {
                        ForEach(viewModel.duplicateGroups) { group in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    Text("\(group.files.count) Salinan Identik")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(MacPulseTheme.textPrimary)

                                    Text("SHA-256: \(String(group.sha256.prefix(8)))")
                                        .font(.system(size: 10, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                .fill(MacPulseTheme.controlFill)
                                        )
                                        .foregroundColor(MacPulseTheme.textSecondary)

                                    Spacer()

                                    Text("Hemat hingga \(ByteFormatting.format(group.reclaimableBytes))")
                                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                        .foregroundColor(MacPulseTheme.healthy)
                                }

                                ForEach(Array(group.files.enumerated()), id: \.element.id) { idx, file in
                                    let isSelected = viewModel.selectedCleanupIDs.contains(file.id)
                                    let isOriginalKeep = (idx == 0)
                                    HStack(spacing: 9) {
                                        Button {
                                            viewModel.toggleCleanupSelection(id: file.id)
                                        } label: {
                                            Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                                                .font(.system(size: 14.5))
                                                .foregroundColor(isSelected ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Pilih duplikat \(file.name)")

                                        VStack(alignment: .leading, spacing: 1) {
                                            HStack(spacing: 6) {
                                                Text(file.name)
                                                    .font(.system(size: 11.5, weight: .semibold))
                                                    .foregroundColor(MacPulseTheme.textPrimary)
                                                    .lineLimit(1)
                                                if isOriginalKeep {
                                                    Text("Asli")
                                                        .font(.system(size: 9.5, weight: .bold))
                                                        .padding(.horizontal, 6)
                                                        .padding(.vertical, 1)
                                                        .background(
                                                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                                                .fill(MacPulseTheme.healthySoftFill)
                                                        )
                                                        .foregroundColor(MacPulseTheme.healthy)
                                                }
                                            }
                                            Text(abbreviatedPath(file.path))
                                                .font(.system(size: 10, design: .monospaced))
                                                .foregroundColor(MacPulseTheme.textSecondary)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Text(ByteFormatting.formatRelativeAge(file.modifiedAt))
                                            .font(.system(size: 10))
                                            .foregroundColor(MacPulseTheme.textSecondary)

                                        Text(ByteFormatting.format(file.sizeBytes))
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                            .foregroundColor(MacPulseTheme.textPrimary)

                                        Button("Finder") {
                                            viewModel.revealInFinder(path: file.path)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                            .mpCard(padding: 12, cornerRadius: MacPulseTheme.Radius.card)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }

            if !selectedDupItems.isEmpty {
                batchSelectionBar(selectedItems: selectedDupItems, buttonTitle: "Pindahkan Terpilih ke Trash")
            }
        }
    }

    // MARK: - Shared Row & Bars

    private func cleanupItemRow(item: CleanupItem) -> some View {
        let isSelected = viewModel.selectedCleanupIDs.contains(item.id)
        return HStack(spacing: 10) {
            Button {
                viewModel.toggleCleanupSelection(id: item.id)
            } label: {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 15))
                    .foregroundColor(isSelected ? MacPulseTheme.accent : MacPulseTheme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pilih \(item.title)")

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)

                    if item.isStale30Days {
                        Text(">30 hari")
                            .font(.system(size: 9.5, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(MacPulseTheme.warningSoftFill)
                            )
                            .foregroundColor(MacPulseTheme.warningOnSoft)
                    }

                    Text(item.categoryLabel)
                        .font(.system(size: 9.5, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                .fill(MacPulseTheme.controlFill)
                        )
                        .foregroundColor(MacPulseTheme.textSecondary)
                }

                Text(abbreviatedPath(item.path))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(ByteFormatting.formatRelativeAge(item.modifiedAt))
                .font(.system(size: 10.5))
                .foregroundColor(MacPulseTheme.textSecondary)

            Text(ByteFormatting.format(item.sizeBytes))
                .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
                .frame(width: 74, alignment: .trailing)

            Button("Finder") {
                viewModel.revealInFinder(path: item.path)
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .mpCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func batchSelectionBar(selectedItems: [CleanupItem], buttonTitle: String) -> some View {
        let total = selectedItems.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
        return HStack(spacing: 12) {
            Text("\(selectedItems.count) item · \(ByteFormatting.format(total)) dipilih")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
            Spacer()
            Button(buttonTitle) {
                viewModel.requestBatchMoveToTrash(items: selectedItems)
            }
            .buttonStyle(.borderedProminent)
            .tint(MacPulseTheme.criticalSolidFill)
            .controlSize(.regular)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(MacPulseTheme.card)
        .overlay(Divider().opacity(0.6), alignment: .top)
    }

    private func emptyCleanerCard(icon: String, title: String, detail: String, actionTitle: String?, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(MacPulseTheme.accent)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(MacPulseTheme.textPrimary)
            Text(detail)
                .font(.system(size: 11))
                .foregroundColor(MacPulseTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            if let actionTitle {
                Button(actionTitle, action: action)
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

    @ViewBuilder
    private func appBundleIcon(path: String, size: CGFloat) -> some View {
        let icon = NSWorkspace.shared.icon(forFile: path)
        Image(nsImage: icon)
            .resizable()
            .frame(width: size, height: size)
            .cornerRadius(size * 0.22)
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
