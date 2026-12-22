import Foundation

struct StorageExplorerService {
    private static let protectedRelativePaths: Set<String> = [
        "",
        "Desktop",
        "Documents",
        "Downloads",
        "Library",
        "Movies",
        "Music",
        "Pictures",
        "Applications",
        "Public",
        ".Trash",
        ".ssh",
        ".gnupg",
        ".zshrc",
        ".zprofile",
        ".bash_profile",
        ".bashrc",
        "Library/Keychains",
        "Library/Preferences",
        "Library/Application Support",
        "Library/Containers",
        "Library/Caches",
        "Library/Developer",
        "Library/LaunchAgents"
    ]

    static func isSafeToTrash(path: String) -> Bool {
        let fm = FileManager.default
        let home = URL(fileURLWithPath: fm.homeDirectoryForCurrentUser.path)
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path

        let canonical = URL(fileURLWithPath: path)
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path

        guard canonical.hasPrefix(home + "/") else {
            return false
        }

        let rel = String(canonical.dropFirst(home.count + 1))
        if protectedRelativePaths.contains(rel) {
            return false
        }
        if rel.hasPrefix(".ssh/") || rel.hasPrefix(".gnupg/") || rel.hasPrefix("Library/Keychains/") || rel.hasPrefix(".Trash/") {
            return false
        }
        return true
    }

    @discardableResult
    static func moveToTrashSafely(path: String) throws -> URL? {
        guard isSafeToTrash(path: path) else {
            throw NSError(
                domain: "com.bitcorp.MacPulse",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "Path ini dilindungi dan tidak dapat dipindahkan ke Trash dari MacPulse."]
            )
        }

        let targetURL = URL(fileURLWithPath: path)
        var trashedURL: NSURL?
        try FileManager.default.trashItem(at: targetURL, resultingItemURL: &trashedURL)
        return trashedURL as URL?
    }

    static func scanDirectoryChildren(at directoryPath: String, totalBudget: TimeInterval = 5.0) -> [ExplorerEntry] {
        scanDirectoryChildrenWithResult(at: directoryPath, totalBudget: totalBudget).entries
    }

    static func scanDirectoryChildrenWithResult(
        at directoryPath: String,
        totalBudget: TimeInterval = 5.0
    ) -> (entries: [ExplorerEntry], errorMessage: String?) {
        let fm = FileManager.default
        var isDirFlag: ObjCBool = false
        guard fm.fileExists(atPath: directoryPath, isDirectory: &isDirFlag), isDirFlag.boolValue else {
            return ([], "Folder tidak ditemukan: \(directoryPath)")
        }
        guard fm.isReadableFile(atPath: directoryPath) else {
            return ([], "Akses baca ke folder ini ditolak oleh izin privasi macOS.")
        }

        let rootURL = URL(fileURLWithPath: directoryPath, isDirectory: true)
        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .contentModificationDateKey
        ]

        let children: [URL]
        do {
            children = try fm.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: keys,
                options: []
            )
        } catch {
            return ([], "Gagal membaca isi folder: \(error.localizedDescription)")
        }

        let start = Date()
        let childBudget = max(0.18, totalBudget / Double(max(1, min(children.count, 16))))
        var entries: [ExplorerEntry] = []

        for child in children {
            let elapsed = Date().timeIntervalSince(start)
            if elapsed >= totalBudget { break }
            let remaining = max(0.10, totalBudget - elapsed)

            let values = try? child.resourceValues(forKeys: Set(keys))
            if values?.isSymbolicLink == true { continue }

            let isDir = (values?.isDirectory == true)
            let modDate = values?.contentModificationDate
            var sizeBytes: Int64 = 0
            var isPartial = false

            if isDir {
                if child.lastPathComponent == ".Trash" {
                    continue
                }
                let res = DiskMonitorService.directoryAllocatedSize(at: child, timeBudget: min(childBudget, remaining))
                sizeBytes = res.bytes
                isPartial = res.partial
            } else {
                sizeBytes = Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
            }

            if sizeBytes <= 0 && !isDir { continue }

            entries.append(
                ExplorerEntry(
                    name: child.lastPathComponent,
                    path: child.path,
                    isDirectory: isDir,
                    sizeBytes: sizeBytes,
                    modifiedAt: modDate,
                    isPartialScan: isPartial,
                    canMoveToTrash: isSafeToTrash(path: child.path)
                )
            )
        }

        return (entries.sorted { $0.sizeBytes > $1.sizeBytes }, nil)
    }

    static func findLargeFiles(
        minSizeBytes: Int64 = 100_000_000,
        customRoot: String? = nil,
        timeBudget: TimeInterval = 6.0
    ) -> [LargeFileItem] {
        findLargeFilesWithResult(minSizeBytes: minSizeBytes, customRoot: customRoot, timeBudget: timeBudget).files
    }

    static func findLargeFilesWithResult(
        minSizeBytes: Int64 = 100_000_000,
        customRoot: String? = nil,
        timeBudget: TimeInterval = 6.0
    ) -> (files: [LargeFileItem], errorMessage: String?) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        let roots: [String]
        if let customRoot {
            roots = [customRoot]
        } else {
            roots = [
                "\(home)/Downloads",
                "\(home)/Desktop",
                "\(home)/Documents",
                "\(home)/Movies",
                "\(home)/Library/Caches",
                "\(home)/.cache",
                "\(home)/Library/Containers/com.docker.docker"
            ]
        }

        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .contentModificationDateKey
        ]

        let deadline = Date().addingTimeInterval(timeBudget)
        var results: [LargeFileItem] = []
        var readableRootCount = 0

        for root in roots {
            if Date() > deadline { break }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue, fm.isReadableFile(atPath: root) else {
                continue
            }
            readableRootCount += 1

            guard let enumerator = fm.enumerator(
                at: URL(fileURLWithPath: root, isDirectory: true),
                includingPropertiesForKeys: keys,
                options: [],
                errorHandler: { _, _ in true }
            ) else { continue }

            var counter = 0
            while let item = enumerator.nextObject() as? URL {
                var shouldBreak = false
                autoreleasepool {
                    counter += 1
                    if counter % 256 == 0, Date() > deadline {
                        shouldBreak = true
                        return
                    }
                    let last = item.lastPathComponent
                    if last == ".Trash" || last == "node_modules" {
                        enumerator.skipDescendants()
                        return
                    }
                    guard let values = try? item.resourceValues(forKeys: Set(keys)) else { return }
                    if values.isSymbolicLink == true {
                        enumerator.skipDescendants()
                        return
                    }
                    if values.isRegularFile == true {
                        let size = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
                        if size >= minSizeBytes {
                            results.append(
                                LargeFileItem(
                                    name: last,
                                    path: item.path,
                                    sizeBytes: size,
                                    fileExtension: item.pathExtension.lowercased(),
                                    modifiedAt: values.contentModificationDate,
                                    canMoveToTrash: isSafeToTrash(path: item.path)
                                )
                            )
                        }
                    }
                }
                if shouldBreak { break }
            }
        }

        if readableRootCount == 0 {
            return ([], "Tidak ada folder target yang dapat dibaca (periksa izin akses disk macOS).")
        }
        return (Array(results.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(60)), nil)
    }

    static func scanDeveloperArtifacts(
        customRoot: String? = nil,
        timeBudget: TimeInterval = 6.0
    ) -> [DevArtifactItem] {
        scanDeveloperArtifactsWithResult(customRoot: customRoot, timeBudget: timeBudget).artifacts
    }

    static func scanDeveloperArtifactsWithResult(
        customRoot: String? = nil,
        timeBudget: TimeInterval = 6.0
    ) -> (artifacts: [DevArtifactItem], errorMessage: String?) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        let roots: [String]
        if let customRoot {
            roots = [customRoot]
        } else {
            roots = [
                "\(home)/Projects",
                "\(home)/Developer",
                "\(home)/Code",
                "\(home)/Workspace",
                "\(home)/Documents",
                "\(home)/Desktop",
                "\(home)/.gemini/antigravity/scratch"
            ]
        }

        let targetNames: Set<String> = [
            "node_modules", ".next", "dist", "build", ".venv", "venv",
            "target", ".gradle", "DerivedData", "Pods", ".nuxt", ".turbo"
        ]

        let deadline = Date().addingTimeInterval(timeBudget)
        var artifacts: [DevArtifactItem] = []

        func walk(dir: URL, depth: Int) {
            if depth > 4 || Date() > deadline { return }
            let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]
            guard let children = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys, options: []) else {
                return
            }

            for child in children {
                if Date() > deadline { break }
                let values = try? child.resourceValues(forKeys: Set(keys))
                if values?.isSymbolicLink == true || values?.isDirectory != true { continue }

                let name = child.lastPathComponent
                if name == ".git" || name == ".Trash" { continue }

                if targetNames.contains(name) {
                    let res = DiskMonitorService.directoryAllocatedSize(at: child, timeBudget: 1.2)
                    if res.bytes >= 5_000_000 {
                        let projectName = dir.lastPathComponent
                        artifacts.append(
                            DevArtifactItem(
                                projectName: projectName,
                                artifactKind: name,
                                path: child.path,
                                sizeBytes: res.bytes,
                                modifiedAt: values?.contentModificationDate,
                                canMoveToTrash: isSafeToTrash(path: child.path)
                            )
                        )
                    }
                    // Do not descend into matched artifact directories
                    continue
                }

                walk(dir: child, depth: depth + 1)
            }
        }

        var readableRootCount = 0
        for root in roots {
            if Date() > deadline { break }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue, fm.isReadableFile(atPath: root) else {
                continue
            }
            readableRootCount += 1
            walk(dir: URL(fileURLWithPath: root, isDirectory: true), depth: 0)
        }

        if readableRootCount == 0 {
            return ([], "Folder proyek default tidak ditemukan atau tidak memiliki izin baca. Pilih folder proyek secara manual.")
        }
        return (Array(artifacts.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(60)), nil)
    }
}
