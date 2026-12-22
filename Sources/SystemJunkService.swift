import Foundation

struct SystemJunkService {
    static func scanSystemJunk(timeBudget: TimeInterval = 5.0) -> [SystemJunkGroup] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let deadline = Date().addingTimeInterval(timeBudget)

        // 1. Log Sistem & Crash Reports
        let logItems = scanDirectChildrenItems(
            directories: ["\(home)/Library/Logs", "\(home)/Library/Logs/DiagnosticReports"],
            categoryLabel: "Log Sistem",
            minBytes: 100_000,
            deadline: deadline
        )

        // 2. Lampiran Mail
        let mailItems = scanDirectChildrenItems(
            directories: [
                "\(home)/Library/Containers/com.apple.mail/Data/Library/Mail Downloads",
                "\(home)/Library/Mail Downloads"
            ],
            categoryLabel: "Lampiran Mail",
            minBytes: 100_000,
            deadline: deadline
        )

        // 3. Backup iOS Lama
        let iosBackupItems = scanDirectChildrenItems(
            directories: ["\(home)/Library/Application Support/MobileSync/Backup"],
            categoryLabel: "Backup iOS",
            minBytes: 1_000_000,
            deadline: deadline
        )

        // 4. Broken Login Items (.plist in ~/Library/LaunchAgents pointing to missing binary)
        let brokenLoginItems = scanBrokenLaunchAgents(home: home)

        // 5. Installer Lama (.dmg / .pkg >14 days in Downloads)
        let oldInstallerItems = scanOldInstallers(downloadsDir: "\(home)/Downloads", minAgeDays: 14)

        // 6. Browser Caches summary
        var browserCacheItems: [CleanupItem] = []
        let browsers = BrowserCleanerService.scanBrowsers(timeBudget: max(1.0, min(2.0, deadline.timeIntervalSinceNow)))
        for profile in browsers {
            if let cacheEntry = profile.categories.first(where: { $0.category == .cache }), cacheEntry.sizeBytes > 0 {
                for path in cacheEntry.paths {
                    let size = measurePathSize(path)
                    if size >= 500_000, StorageExplorerService.isSafeToTrash(path: path) {
                        browserCacheItems.append(
                            CleanupItem(
                                title: "\(profile.browser.displayName): \(URL(fileURLWithPath: path).lastPathComponent)",
                                subtitle: "Cache Browser",
                                categoryLabel: "Cache Browser",
                                path: path,
                                sizeBytes: size,
                                modifiedAt: nil,
                                isStale30Days: false,
                                isAppBundle: false,
                                canMoveToTrash: true
                            )
                        )
                    }
                }
            }
        }
        browserCacheItems.sort { $0.sizeBytes > $1.sizeBytes }

        return [
            SystemJunkGroup(
                kind: .browserCaches,
                summary: "Cache sementara dari Safari, Chrome, Arc, Brave, Firefox, dan Edge.",
                icon: "globe",
                defaultSelected: true,
                items: browserCacheItems
            ),
            SystemJunkGroup(
                kind: .logs,
                summary: "Log aplikasi dan laporan crash diagnostik di ~/Library/Logs.",
                icon: "doc.text.magnifyingglass",
                defaultSelected: true,
                items: logItems
            ),
            SystemJunkGroup(
                kind: .oldInstallers,
                summary: "Installer .dmg dan .pkg di Downloads yang lebih dari 14 hari.",
                icon: "shippingbox.fill",
                defaultSelected: true,
                items: oldInstallerItems
            ),
            SystemJunkGroup(
                kind: .mailDownloads,
                summary: "Salinan cache lampiran Apple Mail yang sudah pernah dibuka.",
                icon: "envelope.fill",
                defaultSelected: true,
                items: mailItems
            ),
            SystemJunkGroup(
                kind: .brokenLoginItems,
                summary: "File LaunchAgent pengguna yang target aplikasinya sudah tidak ada.",
                icon: "exclamationmark.arrow.triangle.2.circlepath",
                defaultSelected: true,
                items: brokenLoginItems
            ),
            SystemJunkGroup(
                kind: .iosBackups,
                summary: "Backup iPhone/iPad lokal (opsional, tidak dicentang otomatis).",
                icon: "iphone",
                defaultSelected: false,
                items: iosBackupItems
            )
        ]
    }

    private static func scanDirectChildrenItems(
        directories: [String],
        categoryLabel: String,
        minBytes: Int64,
        deadline: Date
    ) -> [CleanupItem] {
        let fm = FileManager.default
        var results: [CleanupItem] = []

        for dir in directories {
            if Date() > deadline { break }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: dir, isDirectory: &isDir), isDir.boolValue, fm.isReadableFile(atPath: dir) else {
                continue
            }
            guard let children = try? fm.contentsOfDirectory(
                at: URL(fileURLWithPath: dir, isDirectory: true),
                includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for child in children {
                if Date() > deadline { break }
                if child.lastPathComponent == "DiagnosticReports" && dir.hasSuffix("/Logs") {
                    continue
                }
                guard StorageExplorerService.isSafeToTrash(path: child.path) else { continue }
                let size = measurePathSize(child.path)
                guard size >= minBytes else { continue }
                let vals = try? child.resourceValues(forKeys: [.contentModificationDateKey])

                results.append(
                    CleanupItem(
                        title: child.lastPathComponent,
                        subtitle: categoryLabel,
                        categoryLabel: categoryLabel,
                        path: child.path,
                        sizeBytes: size,
                        modifiedAt: vals?.contentModificationDate,
                        isStale30Days: false,
                        isAppBundle: false,
                        canMoveToTrash: true
                    )
                )
            }
        }

        return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private static func scanBrokenLaunchAgents(home: String) -> [CleanupItem] {
        let fm = FileManager.default
        let agentsDir = "\(home)/Library/LaunchAgents"
        guard let files = try? fm.contentsOfDirectory(
            at: URL(fileURLWithPath: agentsDir, isDirectory: true),
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var broken: [CleanupItem] = []
        for file in files where file.pathExtension.lowercased() == "plist" {
            guard StorageExplorerService.isSafeToTrash(path: file.path),
                  let dict = NSDictionary(contentsOf: file) else { continue }
            let label = (dict["Label"] as? String) ?? file.deletingPathExtension().lastPathComponent
            if StartupAgentService.isProtectedAgent(label: label, plistPath: file.path) { continue }

            let prog = (dict["Program"] as? String) ?? (dict["ProgramArguments"] as? [String])?.first
            guard let progPath = prog, progPath.hasPrefix("/") else { continue }

            if !fm.fileExists(atPath: progPath) {
                let vals = try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey])
                let sz = Int64(max(4096, vals?.totalFileAllocatedSize ?? vals?.fileSize ?? 4096))
                broken.append(
                    CleanupItem(
                        title: file.lastPathComponent,
                        subtitle: "Target tidak ditemukan: \(progPath)",
                        categoryLabel: "Broken Login Item",
                        path: file.path,
                        sizeBytes: sz,
                        modifiedAt: vals?.contentModificationDate,
                        isStale30Days: false,
                        isAppBundle: false,
                        canMoveToTrash: true
                    )
                )
            }
        }
        return broken
    }

    private static func scanOldInstallers(downloadsDir: String, minAgeDays: Int) -> [CleanupItem] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: URL(fileURLWithPath: downloadsDir, isDirectory: true),
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let cutoff = Date().addingTimeInterval(-Double(minAgeDays) * 86400.0)
        var items: [CleanupItem] = []

        for child in children {
            let ext = child.pathExtension.lowercased()
            guard ext == "dmg" || ext == "pkg" else { continue }
            guard StorageExplorerService.isSafeToTrash(path: child.path) else { continue }
            guard let vals = try? child.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey]),
                  vals.isRegularFile == true else { continue }
            let modDate = vals.contentModificationDate
            guard let modDate, modDate < cutoff else { continue }
            let size = Int64(vals.totalFileAllocatedSize ?? vals.fileSize ?? 0)
            guard size > 0 else { continue }

            items.append(
                CleanupItem(
                    title: child.lastPathComponent,
                    subtitle: "Installer lama di Downloads (>14 hari)",
                    categoryLabel: "Installer Lama",
                    path: child.path,
                    sizeBytes: size,
                    modifiedAt: modDate,
                    isStale30Days: true,
                    isAppBundle: false,
                    canMoveToTrash: true
                )
            )
        }

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private static func measurePathSize(_ path: String) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else { return 0 }
        let url = URL(fileURLWithPath: path)
        if isDir.boolValue {
            return DiskMonitorService.directoryAllocatedSize(at: url, timeBudget: 0.25).bytes
        }
        let vals = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey])
        return Int64(vals?.totalFileAllocatedSize ?? vals?.fileAllocatedSize ?? vals?.fileSize ?? 0)
    }
}
