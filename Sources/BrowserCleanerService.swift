import Foundation
import AppKit

struct BrowserCleanerService {
    static func scanBrowsers(timeBudget: TimeInterval = 4.0) -> [BrowserCleanProfile] {
        let runningBundleIDs = Set(
            NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() }
        )
        let deadline = Date().addingTimeInterval(timeBudget)

        return BrowserKind.allCases.map { browser in
            scanSingleBrowser(
                browser,
                isRunning: runningBundleIDs.contains(browser.bundleIdentifier.lowercased()),
                deadline: deadline
            )
        }
    }

    static func quitBrowser(_ browser: BrowserKind) -> Bool {
        let targetID = browser.bundleIdentifier.lowercased()
        let matches = NSWorkspace.shared.runningApplications.filter {
            $0.bundleIdentifier?.lowercased() == targetID
        }
        guard !matches.isEmpty else { return true }
        for app in matches {
            _ = app.terminate()
        }
        let deadline = Date().addingTimeInterval(1.2)
        while Date() < deadline {
            if matches.allSatisfy({ $0.isTerminated }) {
                return true
            }
            usleep(100_000)
        }
        return matches.allSatisfy({ $0.isTerminated })
    }

    private static func scanSingleBrowser(
        _ browser: BrowserKind,
        isRunning: Bool,
        deadline: Date
    ) -> BrowserCleanProfile {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        let appCandidates: [String]
        let supportDir: String?
        let cacheDirs: [String]

        switch browser {
        case .safari:
            appCandidates = ["/Applications/Safari.app", "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app"]
            supportDir = "\(home)/Library/Safari"
            cacheDirs = [
                "\(home)/Library/Caches/com.apple.Safari",
                "\(home)/Library/Containers/com.apple.Safari/Data/Library/Caches"
            ]
        case .chrome:
            appCandidates = ["/Applications/Google Chrome.app", "\(home)/Applications/Google Chrome.app"]
            supportDir = "\(home)/Library/Application Support/Google/Chrome"
            cacheDirs = ["\(home)/Library/Caches/Google/Chrome"]
        case .arc:
            appCandidates = ["/Applications/Arc.app", "\(home)/Applications/Arc.app"]
            supportDir = "\(home)/Library/Application Support/Arc/User Data"
            cacheDirs = ["\(home)/Library/Caches/Arc"]
        case .brave:
            appCandidates = ["/Applications/Brave Browser.app", "\(home)/Applications/Brave Browser.app"]
            supportDir = "\(home)/Library/Application Support/BraveSoftware/Brave-Browser"
            cacheDirs = ["\(home)/Library/Caches/BraveSoftware/Brave-Browser"]
        case .firefox:
            appCandidates = ["/Applications/Firefox.app", "\(home)/Applications/Firefox.app"]
            supportDir = "\(home)/Library/Application Support/Firefox/Profiles"
            cacheDirs = ["\(home)/Library/Caches/Firefox/Profiles"]
        case .edge:
            appCandidates = ["/Applications/Microsoft Edge.app", "\(home)/Applications/Microsoft Edge.app"]
            supportDir = "\(home)/Library/Application Support/Microsoft Edge"
            cacheDirs = ["\(home)/Library/Caches/com.microsoft.edgemac"]
        }

        let isInstalled = appCandidates.contains { fm.fileExists(atPath: $0) }
            || (supportDir.map { fm.fileExists(atPath: $0) } ?? false)
            || cacheDirs.contains { fm.fileExists(atPath: $0) }

        var categoryEntries: [BrowserCategoryEntry] = []

        // 1. Cache
        var cachePaths: [String] = []
        for cDir in cacheDirs {
            cachePaths.append(contentsOf: collectChildrenOrSelf(at: cDir))
        }
        if let supportDir, browser == .chrome || browser == .arc || browser == .brave || browser == .edge {
            for prof in chromiumProfileDirs(baseSupportDir: supportDir) {
                for sub in ["Cache", "Code Cache", "GPUCache", "Service Worker/CacheStorage"] {
                    let candidate = "\(prof)/\(sub)"
                    if fm.fileExists(atPath: candidate) {
                        cachePaths.append(candidate)
                    }
                }
            }
        }
        let cacheEval = measureSafePaths(cachePaths, deadline: deadline)
        categoryEntries.append(
            BrowserCategoryEntry(
                browser: browser,
                category: .cache,
                paths: cacheEval.validPaths,
                sizeBytes: cacheEval.totalBytes,
                itemCount: cacheEval.validPaths.count,
                requiresFullDiskAccess: false
            )
        )

        // 2. Cookies
        var cookiePaths: [String] = []
        var needsFDA = false
        switch browser {
        case .safari:
            let cookieFiles = [
                "\(home)/Library/Cookies/Cookies.binarycookies",
                "\(home)/Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies"
            ]
            cookiePaths.append(contentsOf: cookieFiles.filter { fm.fileExists(atPath: $0) })
            if fm.fileExists(atPath: "\(home)/Library/Safari") && !fm.isReadableFile(atPath: "\(home)/Library/Safari") {
                needsFDA = true
            }
        case .chrome, .arc, .brave, .edge:
            if let supportDir {
                for prof in chromiumProfileDirs(baseSupportDir: supportDir) {
                    for name in ["Cookies", "Cookies-journal"] {
                        let p = "\(prof)/\(name)"
                        if fm.fileExists(atPath: p) { cookiePaths.append(p) }
                    }
                }
            }
        case .firefox:
            if let supportDir {
                for prof in firefoxProfileDirs(profilesRoot: supportDir) {
                    for name in ["cookies.sqlite", "cookies.sqlite-wal", "cookies.sqlite-shm"] {
                        let p = "\(prof)/\(name)"
                        if fm.fileExists(atPath: p) { cookiePaths.append(p) }
                    }
                }
            }
        }
        let cookieEval = measureSafePaths(cookiePaths, deadline: deadline)
        categoryEntries.append(
            BrowserCategoryEntry(
                browser: browser,
                category: .cookies,
                paths: cookieEval.validPaths,
                sizeBytes: cookieEval.totalBytes,
                itemCount: cookieEval.validPaths.count,
                requiresFullDiskAccess: needsFDA
            )
        )

        // 3. History
        var historyPaths: [String] = []
        switch browser {
        case .safari:
            let safariDir = "\(home)/Library/Safari"
            if fm.fileExists(atPath: safariDir) && !fm.isReadableFile(atPath: safariDir) {
                needsFDA = true
            }
            for name in ["History.db", "History.db-lock", "History.db-shm", "History.db-wal", "Downloads.plist"] {
                let p = "\(safariDir)/\(name)"
                if fm.fileExists(atPath: p) { historyPaths.append(p) }
            }
        case .chrome, .arc, .brave, .edge:
            if let supportDir {
                for prof in chromiumProfileDirs(baseSupportDir: supportDir) {
                    for name in ["History", "History-journal", "Visited Links"] {
                        let p = "\(prof)/\(name)"
                        if fm.fileExists(atPath: p) { historyPaths.append(p) }
                    }
                }
            }
        case .firefox:
            if let supportDir {
                for prof in firefoxProfileDirs(profilesRoot: supportDir) {
                    for name in ["places.sqlite", "places.sqlite-wal", "places.sqlite-shm"] {
                        let p = "\(prof)/\(name)"
                        if fm.fileExists(atPath: p) { historyPaths.append(p) }
                    }
                }
            }
        }
        let historyEval = measureSafePaths(historyPaths, deadline: deadline)
        categoryEntries.append(
            BrowserCategoryEntry(
                browser: browser,
                category: .history,
                paths: historyEval.validPaths,
                sizeBytes: historyEval.totalBytes,
                itemCount: historyEval.validPaths.count,
                requiresFullDiskAccess: needsFDA
            )
        )

        return BrowserCleanProfile(
            browser: browser,
            isInstalled: isInstalled,
            isRunning: isRunning,
            categories: categoryEntries
        )
    }

    private static func chromiumProfileDirs(baseSupportDir: String) -> [String] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: URL(fileURLWithPath: baseSupportDir, isDirectory: true),
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return children.compactMap { url in
            let name = url.lastPathComponent
            guard name == "Default" || name.hasPrefix("Profile ") else { return nil }
            return url.path
        }
    }

    private static func firefoxProfileDirs(profilesRoot: String) -> [String] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: URL(fileURLWithPath: profilesRoot, isDirectory: true),
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return children.map(\.path)
    }

    private static func collectChildrenOrSelf(at path: String) -> [String] {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir), fm.isReadableFile(atPath: path) else {
            return []
        }
        if !isDir.boolValue {
            return [path]
        }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        guard let children = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return []
        }
        return children.map(\.path)
    }

    private static func measureSafePaths(_ rawPaths: [String], deadline: Date) -> (validPaths: [String], totalBytes: Int64) {
        let fm = FileManager.default
        var seen = Set<String>()
        var valid: [String] = []
        var total: Int64 = 0

        for path in rawPaths {
            if Date() > deadline { break }
            guard !seen.contains(path) else { continue }
            seen.insert(path)
            guard StorageExplorerService.isSafeToTrash(path: path), fm.fileExists(atPath: path) else { continue }

            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir) else { continue }

            let size: Int64
            if isDir.boolValue {
                size = DiskMonitorService.directoryAllocatedSize(at: URL(fileURLWithPath: path, isDirectory: true), timeBudget: 0.25).bytes
            } else {
                let vals = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey])
                size = Int64(vals?.totalFileAllocatedSize ?? vals?.fileAllocatedSize ?? vals?.fileSize ?? 0)
            }
            if size > 0 {
                valid.append(path)
                total += size
            }
        }
        return (valid, total)
    }
}
