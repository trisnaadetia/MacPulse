import Foundation
import AppKit

struct CleanerService {
    private static let orphanSafelistKeywords: [String] = [
        "apple", "com.apple", "clouddocs", "crashreporter", "mobilesync",
        "google", "antigravity", "macpulse", "homebrew", "docker", "xcode",
        "jetbrains", "microsoft", "adobe", "mozilla", "brave", "spotify",
        "discord", "slack", "zoom", "raycast", "linear", "notion",
        "figma", "vscode", "code", "webkit", "swift", "node", "pnpm", "npm"
    ]

    static func isSafeAppBundleToTrash(path: String) -> Bool {
        let fm = FileManager.default
        let home = URL(fileURLWithPath: fm.homeDirectoryForCurrentUser.path)
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path

        let canonicalURL = URL(fileURLWithPath: path)
            .resolvingSymlinksInPath()
            .standardizedFileURL
        let canonical = canonicalURL.path

        if canonical.hasPrefix("/System") {
            return false
        }
        guard canonical.hasSuffix(".app") else {
            return false
        }

        let parentPath = canonicalURL.deletingLastPathComponent().path
        let userAppsDir = "\(home)/Applications"
        guard parentPath == "/Applications" || parentPath == userAppsDir else {
            return false
        }

        let appFileName = canonicalURL.lastPathComponent.lowercased()
        if appFileName == "macpulse.app" {
            return false
        }

        let infoPlistPath = canonicalURL.appendingPathComponent("Contents/Info.plist").path
        if let plist = NSDictionary(contentsOfFile: infoPlistPath),
           let bundleID = plist["CFBundleIdentifier"] as? String {
            let lowerID = bundleID.lowercased()
            if lowerID.hasPrefix("com.apple.") || lowerID == "com.bitcorp.macpulse" {
                return false
            }
        }

        return true
    }

    static func requiresAdminPrivilegeToTrash(path: String) -> Bool {
        let fm = FileManager.default
        if let attrs = try? fm.attributesOfItem(atPath: path),
           let ownerID = attrs[.ownerAccountID] as? NSNumber,
           ownerID.intValue == 0 {
            return true
        }
        return !fm.isWritableFile(atPath: path)
    }

    static func terminateRunningAppIfNeeded(appPath: String) {
        let canonical = URL(fileURLWithPath: appPath)
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path
        let plistPath = URL(fileURLWithPath: canonical).appendingPathComponent("Contents/Info.plist").path
        let bundleID = (NSDictionary(contentsOfFile: plistPath)?["CFBundleIdentifier"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let runningApps = NSWorkspace.shared.runningApplications.filter { app in
            if let bundleID, let runningID = app.bundleIdentifier, runningID.caseInsensitiveCompare(bundleID) == .orderedSame {
                return true
            }
            if let urlPath = app.bundleURL?.resolvingSymlinksInPath().standardizedFileURL.path {
                return urlPath == canonical
            }
            return false
        }

        guard !runningApps.isEmpty else { return }
        for app in runningApps {
            _ = app.terminate()
        }

        let deadline = Date().addingTimeInterval(0.8)
        while Date() < deadline {
            if runningApps.allSatisfy({ $0.isTerminated }) {
                break
            }
            usleep(100_000)
        }
    }

    static func recycleViaWorkspace(url: URL, timeout: TimeInterval = 45.0) -> (success: Bool, errorMessage: String?) {
        let sem = DispatchSemaphore(value: 0)
        var recycleError: Error?

        NSWorkspace.shared.recycle([url]) { _, error in
            recycleError = error
            sem.signal()
        }

        if sem.wait(timeout: .now() + timeout) == .timedOut {
            return (false, "Pemindahan ke Trash via Finder melewati batas waktu.")
        }

        if let recycleError {
            return (false, recycleError.localizedDescription)
        }
        if FileManager.default.fileExists(atPath: url.path) {
            return (false, "File masih ada setelah pemindahan Finder recycle.")
        }
        return (true, nil)
    }

    private static func shellSingleQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func moveAppToTrashWithAdminPrompt(appPath: String) -> (success: Bool, cancelled: Bool, errorMessage: String?) {
        guard isSafeAppBundleToTrash(path: appPath) else {
            return (false, false, "Bundel aplikasi ini dilindungi sistem dan tidak dapat dipindahkan ke Trash.")
        }

        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let trashDir = "\(home)/.Trash"
        try? fm.createDirectory(atPath: trashDir, withIntermediateDirectories: true)

        let srcURL = URL(fileURLWithPath: appPath)
        let baseName = srcURL.lastPathComponent
        let stem = srcURL.deletingPathExtension().lastPathComponent
        var destPath = "\(trashDir)/\(baseName)"
        if fm.fileExists(atPath: destPath) {
            let stamp = Int(Date().timeIntervalSince1970)
            destPath = "\(trashDir)/\(stem)-\(stamp).app"
        }

        let shellCmd = "/bin/mv -- \(shellSingleQuote(appPath)) \(shellSingleQuote(destPath))"
        let appleScriptEscaped = shellCmd
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(appleScriptEscaped)\" with administrator privileges"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let errPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errPipe

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
        } catch {
            return (false, false, "Gagal meminta otorisasi administrator macOS: \(error.localizedDescription)")
        }

        if sem.wait(timeout: .now() + 90.0) == .timedOut {
            process.terminate()
            return (false, false, "Dialog otorisasi administrator melewati batas waktu.")
        }

        let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if process.terminationStatus != 0 {
            let lowerErr = errText.lowercased()
            if lowerErr.contains("-128") || lowerErr.contains("user canceled") || lowerErr.contains("cancelled") {
                return (false, true, "Otorisasi administrator dibatalkan oleh pengguna.")
            }
            return (false, false, errText.isEmpty ? "Gagal memindahkan aplikasi dengan hak administrator." : errText)
        }

        if fm.fileExists(atPath: appPath) {
            return (false, false, "Aplikasi masih berada di folder asal setelah dipindahkan.")
        }
        return (true, false, nil)
    }

    static func moveCleanupItemToTrashWithFallback(_ item: CleanupItem) -> (success: Bool, cancelled: Bool, errorMessage: String?) {
        let fm = FileManager.default
        let targetURL = URL(fileURLWithPath: item.path)

        if item.isAppBundle {
            guard isSafeAppBundleToTrash(path: item.path) else {
                return (false, false, "Bundel aplikasi ini dilindungi sistem dan tidak dapat dipindahkan ke Trash.")
            }

            terminateRunningAppIfNeeded(appPath: item.path)

            var directError: String?
            do {
                var trashedURL: NSURL?
                try fm.trashItem(at: targetURL, resultingItemURL: &trashedURL)
                if !fm.fileExists(atPath: item.path) {
                    return (true, false, nil)
                }
            } catch {
                directError = error.localizedDescription
            }

            let recycleRes = recycleViaWorkspace(url: targetURL)
            if recycleRes.success {
                return (true, false, nil)
            }

            let adminRes = moveAppToTrashWithAdminPrompt(appPath: item.path)
            if adminRes.success || adminRes.cancelled {
                return adminRes
            }

            let combined = adminRes.errorMessage ?? recycleRes.errorMessage ?? directError ?? "Izin sistem macOS menolak pemindahan bundel aplikasi."
            return (false, false, combined)
        } else {
            guard StorageExplorerService.isSafeToTrash(path: item.path) else {
                return (false, false, "Path ini dilindungi dan tidak dapat dipindahkan ke Trash dari MacPulse.")
            }

            var directError: String?
            do {
                _ = try StorageExplorerService.moveToTrashSafely(path: item.path)
                if !fm.fileExists(atPath: item.path) {
                    return (true, false, nil)
                }
            } catch {
                directError = error.localizedDescription
            }

            let recycleRes = recycleViaWorkspace(url: targetURL)
            if recycleRes.success {
                return (true, false, nil)
            }

            return (false, false, recycleRes.errorMessage ?? directError ?? "Gagal memindahkan item ke Trash.")
        }
    }

    @discardableResult
    static func moveCleanupItemToTrashSafely(_ item: CleanupItem) throws -> URL? {
        if item.isAppBundle {
            guard isSafeAppBundleToTrash(path: item.path) else {
                throw NSError(
                    domain: "com.bitcorp.MacPulse",
                    code: 403,
                    userInfo: [NSLocalizedDescriptionKey: "Bundel aplikasi ini dilindungi sistem dan tidak dapat dipindahkan ke Trash."]
                )
            }
            let targetURL = URL(fileURLWithPath: item.path)
            var trashedURL: NSURL?
            try FileManager.default.trashItem(at: targetURL, resultingItemURL: &trashedURL)
            return trashedURL as URL?
        } else {
            return try StorageExplorerService.moveToTrashSafely(path: item.path)
        }
    }

    static func scanSmartDevCleanup(timeBudget: TimeInterval = 5.0) -> [CleanupItem] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let staleCutoff = Date().addingTimeInterval(-30.0 * 86400.0)
        var results: [CleanupItem] = []
        var seenPaths = Set<String>()

        let toolchainTargets: [(name: String, subtitle: String, path: String)] = [
            ("Xcode DerivedData", "Cache kompilasi Xcode yang dapat dibangun ulang", "\(home)/Library/Developer/Xcode/DerivedData"),
            ("Homebrew Cache", "Arsip installer paket Homebrew lama", "\(home)/Library/Caches/Homebrew"),
            ("NPM Cache", "Cache paket Node (~/.npm)", "\(home)/.npm"),
            ("PNPM Store", "Penyimpanan paket PNPM global", "\(home)/Library/pnpm/store"),
            ("Gradle Cache", "Cache build & dependensi Gradle", "\(home)/.gradle/caches"),
            ("Cargo Registry Cache", "Cache crate Rust (~/.cargo)", "\(home)/.cargo/registry/cache"),
            ("Pip Cache", "Cache paket Python (~/.cache/pip)", "\(home)/.cache/pip"),
            ("CocoaPods Cache", "Cache pod iOS/macOS (~Library/Caches/CocoaPods)", "\(home)/Library/Caches/CocoaPods")
        ]

        let deadline = Date().addingTimeInterval(timeBudget)

        for target in toolchainTargets {
            if Date() > deadline { break }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: target.path, isDirectory: &isDir), isDir.boolValue, fm.isReadableFile(atPath: target.path) else {
                continue
            }
            guard StorageExplorerService.isSafeToTrash(path: target.path) else { continue }
            let url = URL(fileURLWithPath: target.path, isDirectory: true)
            let res = DiskMonitorService.directoryAllocatedSize(at: url, timeBudget: 0.45)
            guard res.bytes >= 5_000_000 else { continue }
            let attrs = try? fm.attributesOfItem(atPath: target.path)
            let modDate = attrs?[.modificationDate] as? Date
            let isStale = modDate.map { $0 < staleCutoff } ?? false

            seenPaths.insert(target.path)
            results.append(
                CleanupItem(
                    title: target.name,
                    subtitle: target.subtitle,
                    categoryLabel: "Cache Toolchain",
                    path: target.path,
                    sizeBytes: res.bytes,
                    modifiedAt: modDate,
                    isStale30Days: isStale,
                    isAppBundle: false,
                    canMoveToTrash: true
                )
            )
        }

        let remainingBudget = max(1.2, deadline.timeIntervalSinceNow)
        let projectArtifacts = StorageExplorerService.scanDeveloperArtifacts(timeBudget: min(3.0, remainingBudget))
        for art in projectArtifacts {
            if seenPaths.contains(art.path) { continue }
            guard art.canMoveToTrash else { continue }
            seenPaths.insert(art.path)
            let isStale = art.modifiedAt.map { $0 < staleCutoff } ?? false
            results.append(
                CleanupItem(
                    title: "\(art.projectName)/\(art.artifactKind)",
                    subtitle: isStale ? "Artefak proyek tidak aktif (>30 hari)" : "Artefak build/dependensi proyek",
                    categoryLabel: art.artifactKind,
                    path: art.path,
                    sizeBytes: art.sizeBytes,
                    modifiedAt: art.modifiedAt,
                    isStale30Days: isStale,
                    isAppBundle: false,
                    canMoveToTrash: true
                )
            )
        }

        return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    static func scanInstalledApps(timeBudget: TimeInterval = 4.0) -> [InstalledAppInfo] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let appDirs = ["/Applications", "\(home)/Applications"]
        let deadline = Date().addingTimeInterval(timeBudget)
        var apps: [InstalledAppInfo] = []

        for dir in appDirs {
            guard let items = try? fm.contentsOfDirectory(
                at: URL(fileURLWithPath: dir, isDirectory: true),
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for itemURL in items {
                if Date() > deadline { break }
                guard itemURL.pathExtension.lowercased() == "app" else { continue }
                guard isSafeAppBundleToTrash(path: itemURL.path) else { continue }

                let infoPlistURL = itemURL.appendingPathComponent("Contents/Info.plist")
                let plist = NSDictionary(contentsOf: infoPlistURL)
                let rawName = (plist?["CFBundleDisplayName"] as? String)
                    ?? (plist?["CFBundleName"] as? String)
                    ?? itemURL.deletingPathExtension().lastPathComponent
                let bundleID = plist?["CFBundleIdentifier"] as? String
                let version = (plist?["CFBundleShortVersionString"] as? String) ?? "-"

                let remaining = max(0.08, min(0.35, deadline.timeIntervalSinceNow))
                let sizeRes = DiskMonitorService.directoryAllocatedSize(at: itemURL, timeBudget: remaining)

                apps.append(
                    InstalledAppInfo(
                        name: rawName,
                        bundleIdentifier: bundleID,
                        version: version,
                        path: itemURL.path,
                        sizeBytes: sizeRes.bytes,
                        relatedItems: []
                    )
                )
            }
        }

        return apps.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    static func findRelatedFiles(for app: InstalledAppInfo) -> [CleanupItem] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        let libraryDirs: [(label: String, path: String)] = [
            ("Application Support", "\(home)/Library/Application Support"),
            ("Caches", "\(home)/Library/Caches"),
            ("Containers", "\(home)/Library/Containers"),
            ("Preferences", "\(home)/Library/Preferences"),
            ("Logs", "\(home)/Library/Logs"),
            ("Saved State", "\(home)/Library/Saved Application State"),
            ("HTTPStorages", "\(home)/Library/HTTPStorages"),
            ("WebKit", "\(home)/Library/WebKit")
        ]

        let cleanName = app.name
            .replacingOccurrences(of: ".app", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let compactName = cleanName.replacingOccurrences(of: " ", with: "")
        let bundleIDLower = app.bundleIdentifier?.lowercased()

        var matches: [CleanupItem] = []

        for dirInfo in libraryDirs {
            let dirURL = URL(fileURLWithPath: dirInfo.path, isDirectory: true)
            guard let children = try? fm.contentsOfDirectory(
                at: dirURL,
                includingPropertiesForKeys: [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for child in children {
                let entryNameLower = child.lastPathComponent.lowercased()
                var matched = false

                if let bundleIDLower, !bundleIDLower.isEmpty {
                    if entryNameLower.contains(bundleIDLower) || bundleIDLower.hasPrefix(entryNameLower.replacingOccurrences(of: ".plist", with: "")) && entryNameLower.count >= 8 {
                        matched = true
                    }
                }
                if !matched && cleanName.count >= 4 {
                    if entryNameLower == cleanName || entryNameLower.hasPrefix(cleanName + ".") || entryNameLower.hasPrefix(cleanName + " ") {
                        matched = true
                    } else if compactName.count >= 5 && entryNameLower.replacingOccurrences(of: " ", with: "").contains(compactName) {
                        matched = true
                    }
                }

                guard matched, StorageExplorerService.isSafeToTrash(path: child.path) else { continue }

                let vals = try? child.resourceValues(forKeys: [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .contentModificationDateKey])
                let sizeBytes: Int64
                if vals?.isDirectory == true {
                    sizeBytes = DiskMonitorService.directoryAllocatedSize(at: child, timeBudget: 0.35).bytes
                } else {
                    sizeBytes = Int64(vals?.totalFileAllocatedSize ?? vals?.fileAllocatedSize ?? 0)
                }

                matches.append(
                    CleanupItem(
                        title: child.lastPathComponent,
                        subtitle: dirInfo.label,
                        categoryLabel: dirInfo.label,
                        path: child.path,
                        sizeBytes: max(0, sizeBytes),
                        modifiedAt: vals?.contentModificationDate,
                        isStale30Days: false,
                        isAppBundle: false,
                        canMoveToTrash: true
                    )
                )
            }
        }

        return matches.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    static func scanOrphanedAppData(timeBudget: TimeInterval = 4.0) -> [CleanupItem] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let deadline = Date().addingTimeInterval(timeBudget)

        var installedKeywords = Set<String>()
        let appRoots = ["/Applications", "/System/Applications", "/System/Applications/Utilities", "\(home)/Applications"]
        for root in appRoots {
            guard let items = try? fm.contentsOfDirectory(
                at: URL(fileURLWithPath: root, isDirectory: true),
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for appURL in items where appURL.pathExtension.lowercased() == "app" {
                let rawName = appURL.deletingPathExtension().lastPathComponent.lowercased()
                if rawName.count >= 3 {
                    installedKeywords.insert(rawName)
                    installedKeywords.insert(rawName.replacingOccurrences(of: " ", with: ""))
                }
                if let plist = NSDictionary(contentsOf: appURL.appendingPathComponent("Contents/Info.plist")),
                   let bid = plist["CFBundleIdentifier"] as? String {
                    let lowerBID = bid.lowercased()
                    installedKeywords.insert(lowerBID)
                    for part in lowerBID.split(separator: ".") where part.count >= 4 && part != "com" && part != "org" && part != "net" && part != "app" {
                        installedKeywords.insert(String(part))
                    }
                }
            }
        }

        let scanDirs: [(label: String, path: String)] = [
            ("Application Support", "\(home)/Library/Application Support"),
            ("Caches", "\(home)/Library/Caches"),
            ("Containers", "\(home)/Library/Containers"),
            ("Saved State", "\(home)/Library/Saved Application State")
        ]

        var orphans: [CleanupItem] = []

        for dirInfo in scanDirs {
            if Date() > deadline { break }
            let url = URL(fileURLWithPath: dirInfo.path, isDirectory: true)
            guard let children = try? fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for child in children {
                if Date() > deadline { break }
                let vals = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey])
                if vals?.isSymbolicLink == true || vals?.isDirectory != true { continue }
                guard StorageExplorerService.isSafeToTrash(path: child.path) else { continue }

                let folderName = child.lastPathComponent
                let lowerName = folderName.lowercased()
                let compactFolder = lowerName.replacingOccurrences(of: " ", with: "")

                let isSafelisted = orphanSafelistKeywords.contains { kw in
                    lowerName.contains(kw) || compactFolder.contains(kw)
                }
                if isSafelisted { continue }

                let matchesInstalled = installedKeywords.contains { kw in
                    lowerName.contains(kw) || compactFolder.contains(kw) || kw.contains(compactFolder)
                }
                if matchesInstalled { continue }

                let res = DiskMonitorService.directoryAllocatedSize(at: child, timeBudget: 0.25)
                guard res.bytes >= 5_000_000 else { continue }

                let modDate = vals?.contentModificationDate
                let isStale = modDate.map { $0 < Date().addingTimeInterval(-30.0 * 86400.0) } ?? false

                orphans.append(
                    CleanupItem(
                        title: folderName,
                        subtitle: "Sisa di \(dirInfo.label) (aplikasi tidak terpasang)",
                        categoryLabel: dirInfo.label,
                        path: child.path,
                        sizeBytes: res.bytes,
                        modifiedAt: modDate,
                        isStale30Days: isStale,
                        isAppBundle: false,
                        canMoveToTrash: true
                    )
                )
            }
        }

        return orphans.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
