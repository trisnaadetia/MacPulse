import Foundation
import Darwin

struct DiskMonitorService {
    private struct TargetSpec {
        let name: String
        let path: String
        let category: FolderCategory
        let safetyNote: String
        let inspectSubfolders: Bool
        let timeBudget: TimeInterval
    }

    static func fetchDiskSnapshot() -> DiskSnapshot {
        let rootURL = URL(fileURLWithPath: "/")
        let dataPath = FileManager.default.fileExists(atPath: "/System/Volumes/Data")
            ? "/System/Volumes/Data"
            : "/"

        var totalBytes: Int64 = 0
        var rawFreeBytes: Int64 = 0
        var importantAvailableBytes: Int64 = 0

        if let values = try? rootURL.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]) {
            if let total = values.volumeTotalCapacity {
                totalBytes = Int64(total)
            }
            if let avail = values.volumeAvailableCapacity {
                rawFreeBytes = Int64(avail)
            }
            if let important = values.volumeAvailableCapacityForImportantUsage {
                importantAvailableBytes = important
            }
        }

        var fsStats = statfs()
        if statfs(dataPath, &fsStats) == 0 {
            let blockSize = Int64(fsStats.f_bsize)
            let statTotal = Int64(fsStats.f_blocks) * blockSize
            let statFree = Int64(fsStats.f_bavail) * blockSize
            if totalBytes <= 0 {
                totalBytes = statTotal
            }
            if rawFreeBytes <= 0 {
                rawFreeBytes = statFree
            }
        }

        if importantAvailableBytes < rawFreeBytes {
            importantAvailableBytes = rawFreeBytes
        }

        let usedBytes = max(0, totalBytes - rawFreeBytes)
        let purgeableBytes = max(0, importantAvailableBytes - rawFreeBytes)
        let usedPercent = totalBytes > 0
            ? min(100.0, max(0.0, (Double(usedBytes) / Double(totalBytes)) * 100.0))
            : 0.0

        let snapshots = fetchAPFSSnapshots()

        return DiskSnapshot(
            timestamp: Date(),
            totalBytes: totalBytes,
            rawFreeBytes: rawFreeBytes,
            importantAvailableBytes: importantAvailableBytes,
            usedBytes: usedBytes,
            purgeableBytes: purgeableBytes,
            usedPercent: usedPercent,
            apfsSnapshotCount: snapshots.count,
            apfsSnapshots: snapshots
        )
    }

    static func fetchAPFSSnapshots() -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        process.arguments = ["listlocalsnapshots", "/"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        let semaphore = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            semaphore.signal()
        }

        do {
            try process.run()
        } catch {
            return []
        }

        let waitResult = semaphore.wait(timeout: .now() + 3.0)
        if waitResult == .timedOut {
            process.terminate()
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: data, encoding: .utf8) else {
            return []
        }

        return output
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.hasPrefix("com.apple.") }
    }

    static func scanTrackedFolders(previousSizes: [String: Int64]) -> [FolderItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let specs: [TargetSpec] = [
            TargetSpec(
                name: "Cache Aplikasi Pengguna",
                path: "\(home)/Library/Caches",
                category: .cache,
                safetyNote: "Aman dibersihkan lewat aplikasi terkait atau perintah dry-run; aplikasi akan membuat ulang cache bila perlu.",
                inspectSubfolders: true,
                timeBudget: 2.2
            ),
            TargetSpec(
                name: "Cache Sistem",
                path: "/Library/Caches",
                category: .system,
                safetyNote: "Cache sistem macOS; periksa via Finder sebelum menyentuh isi folder.",
                inspectSubfolders: true,
                timeBudget: 1.5
            ),
            TargetSpec(
                name: "Xcode DerivedData",
                path: "\(home)/Library/Developer/Xcode/DerivedData",
                category: .developer,
                safetyNote: "Aman dihapus dari Xcode > Settings > Storage atau lewat Finder jika proyek sudah ditutup.",
                inspectSubfolders: true,
                timeBudget: 2.2
            ),
            TargetSpec(
                name: "iOS Simulators",
                path: "\(home)/Library/Developer/CoreSimulator",
                category: .developer,
                safetyNote: "Runtime dan perangkat Simulator lama sering memakan puluhan GB; cek via xcrun simctl.",
                inspectSubfolders: true,
                timeBudget: 2.2
            ),
            TargetSpec(
                name: "Xcode Archives",
                path: "\(home)/Library/Developer/Xcode/Archives",
                category: .developer,
                safetyNote: "Berisi arsip build rilis lama; pindahkan ke disk eksternal jika masih diperlukan.",
                inspectSubfolders: false,
                timeBudget: 1.5
            ),
            TargetSpec(
                name: "Application Support",
                path: "\(home)/Library/Application Support",
                category: .appData,
                safetyNote: "Menyimpan data & model aplikasi (VS Code, Docker, Slack, browser, dll). Hati-hati sebelum menghapus.",
                inspectSubfolders: true,
                timeBudget: 2.5
            ),
            TargetSpec(
                name: "App Containers",
                path: "\(home)/Library/Containers",
                category: .appData,
                safetyNote: "Data sandbox aplikasi App Store & macOS. Periksa subfolder terbesar di Finder.",
                inspectSubfolders: true,
                timeBudget: 2.2
            ),
            TargetSpec(
                name: "Log Sistem Pengguna",
                path: "\(home)/Library/Logs",
                category: .cache,
                safetyNote: "Berisi file log diagnostik & crash report aplikasi.",
                inspectSubfolders: true,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Downloads",
                path: "\(home)/Downloads",
                category: .userFiles,
                safetyNote: "Sering menumpuk installer (.dmg, .pkg), arsip .zip, dan file unduhan lama.",
                inspectSubfolders: true,
                timeBudget: 1.8
            ),
            TargetSpec(
                name: "Desktop",
                path: "\(home)/Desktop",
                category: .userFiles,
                safetyNote: "Periksa screenshot, rekaman layar, atau file besar yang tertinggal di Desktop.",
                inspectSubfolders: false,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Documents",
                path: "\(home)/Documents",
                category: .userFiles,
                safetyNote: "Dokumen pribadi dan folder kerja Anda.",
                inspectSubfolders: true,
                timeBudget: 1.8
            ),
            TargetSpec(
                name: "Movies",
                path: "\(home)/Movies",
                category: .userFiles,
                safetyNote: "Video, rekaman layar, atau library editor video.",
                inspectSubfolders: false,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Trash (Sampah)",
                path: "\(home)/.Trash",
                category: .userFiles,
                safetyNote: "File yang sudah dihapus tapi belum dikosongkan dari Trash masih memakan ruang SSD.",
                inspectSubfolders: false,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Cache CLI (~/.cache)",
                path: "\(home)/.cache",
                category: .cache,
                safetyNote: "Cache tool CLI (pip, uv, huggingface, Playwright, dll).",
                inspectSubfolders: true,
                timeBudget: 1.8
            ),
            TargetSpec(
                name: "NPM Cache",
                path: "\(home)/.npm",
                category: .developer,
                safetyNote: "Cache paket Node.js/npm; bisa diperiksa dengan `npm cache verify`.",
                inspectSubfolders: false,
                timeBudget: 1.5
            ),
            TargetSpec(
                name: "PNPM Store",
                path: "\(home)/.pnpm-store",
                category: .developer,
                safetyNote: "Store paket pnpm global.",
                inspectSubfolders: false,
                timeBudget: 1.5
            ),
            TargetSpec(
                name: "PNPM Library Store",
                path: "\(home)/Library/pnpm",
                category: .developer,
                safetyNote: "Store & cache pnpm di Library.",
                inspectSubfolders: false,
                timeBudget: 1.5
            ),
            TargetSpec(
                name: "Gradle Cache",
                path: "\(home)/.gradle",
                category: .developer,
                safetyNote: "Cache dependency Android/Java Gradle; versi lama sering menumpuk.",
                inspectSubfolders: true,
                timeBudget: 1.8
            ),
            TargetSpec(
                name: "Maven Cache",
                path: "\(home)/.m2",
                category: .developer,
                safetyNote: "Repositori lokal Maven.",
                inspectSubfolders: false,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Cargo (Rust) Cache",
                path: "\(home)/.cargo",
                category: .developer,
                safetyNote: "Cache crate & registry Rust Cargo.",
                inspectSubfolders: false,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Docker Data",
                path: "\(home)/.docker",
                category: .developer,
                safetyNote: "Konfigurasi/cache Docker. Cek image & volume tak terpakai via `docker system df`.",
                inspectSubfolders: false,
                timeBudget: 1.2
            ),
            TargetSpec(
                name: "Homebrew Cache",
                path: "\(home)/Library/Caches/Homebrew",
                category: .developer,
                safetyNote: "Arsip installer Homebrew; cek dengan `brew cleanup --dry-run`.",
                inspectSubfolders: false,
                timeBudget: 1.2
            )
        ]

        let fm = FileManager.default
        var results: [FolderItem] = []

        for spec in specs {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: spec.path, isDirectory: &isDir), isDir.boolValue else {
                continue
            }
            guard fm.isReadableFile(atPath: spec.path) else {
                continue
            }

            let url = URL(fileURLWithPath: spec.path, isDirectory: true)
            let scanResult: (bytes: Int64, partial: Bool, subfolders: [SubfolderItem])
            if spec.inspectSubfolders {
                scanResult = scanContainerWithTopSubfolders(at: url, totalBudget: spec.timeBudget)
            } else {
                let res = directoryAllocatedSize(at: url, timeBudget: spec.timeBudget)
                scanResult = (res.bytes, res.partial, [])
            }

            let prev = previousSizes[spec.path]
            let delta = prev != nil ? (scanResult.bytes - prev!) : 0

            results.append(
                FolderItem(
                    name: spec.name,
                    path: spec.path,
                    category: spec.category,
                    sizeBytes: scanResult.bytes,
                    deltaBytes: delta,
                    safetyNote: spec.safetyNote,
                    isPartialScan: scanResult.partial,
                    subfolders: scanResult.subfolders
                )
            )
        }

        return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private static func scanContainerWithTopSubfolders(
        at url: URL,
        totalBudget: TimeInterval
    ) -> (bytes: Int64, partial: Bool, subfolders: [SubfolderItem]) {
        let fm = FileManager.default
        let startTime = Date()
        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey
        ]

        guard let children = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: []
        ) else {
            let fallback = directoryAllocatedSize(at: url, timeBudget: totalBudget)
            return (fallback.bytes, fallback.partial, [])
        }

        var totalBytes: Int64 = 0
        var anyPartial = false
        var subfolderList: [SubfolderItem] = []

        let childCount = max(1, children.count)
        let defaultChildBudget = max(0.20, totalBudget / Double(min(childCount, 12)))

        for child in children {
            let elapsed = Date().timeIntervalSince(startTime)
            if elapsed >= totalBudget {
                anyPartial = true
                break
            }

            let remaining = max(0.12, totalBudget - elapsed)
            let values = try? child.resourceValues(forKeys: Set(keys))
            if values?.isSymbolicLink == true {
                continue
            }

            if values?.isDirectory == true {
                let budget = min(defaultChildBudget, remaining)
                let res = directoryAllocatedSize(at: child, timeBudget: budget)
                totalBytes += res.bytes
                if res.partial { anyPartial = true }
                if res.bytes > 0 {
                    subfolderList.append(
                        SubfolderItem(
                            name: child.lastPathComponent,
                            path: child.path,
                            sizeBytes: res.bytes
                        )
                    )
                }
            } else {
                let fileSize = Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
                totalBytes += fileSize
            }
        }

        let topSubfolders = Array(subfolderList.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(5))
        return (totalBytes, anyPartial, topSubfolders)
    }

    static func directoryAllocatedSize(
        at url: URL,
        timeBudget: TimeInterval = 2.0
    ) -> (bytes: Int64, partial: Bool) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .isRegularFileKey,
            .isSymbolicLinkKey
        ]

        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) else {
            return (0, false)
        }

        let deadline = Date().addingTimeInterval(timeBudget)
        var total: Int64 = 0
        var partial = false
        var counter = 0

        while let item = enumerator.nextObject() as? URL {
            autoreleasepool {
                counter += 1
                if counter % 256 == 0, Date() > deadline {
                    partial = true
                }
                if partial { return }

                guard let values = try? item.resourceValues(forKeys: Set(keys)) else {
                    return
                }
                if values.isSymbolicLink == true {
                    enumerator.skipDescendants()
                    return
                }
                if values.isRegularFile == true {
                    let size = values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0
                    total += Int64(size)
                }
            }
            if partial { break }
        }

        return (total, partial)
    }
}
