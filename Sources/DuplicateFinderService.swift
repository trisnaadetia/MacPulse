import Foundation
import CryptoKit

struct DuplicateFinderService {
    static func scanDuplicates(
        roots: [String]? = nil,
        minSizeBytes: Int64 = 1_000_000,
        timeBudget: TimeInterval = 7.0
    ) -> [DuplicateGroup] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let targetRoots = roots ?? [
            "\(home)/Downloads",
            "\(home)/Desktop",
            "\(home)/Documents",
            "\(home)/Movies",
            "\(home)/Pictures"
        ]

        let deadline = Date().addingTimeInterval(timeBudget)
        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .contentModificationDateKey
        ]

        struct CandidateFile {
            let url: URL
            let logicalSize: Int64
            let modifiedAt: Date?
        }

        // Stage 1: Group regular files by exact logical byte size
        var sizeBuckets: [Int64: [CandidateFile]] = [:]

        for rootPath in targetRoots {
            if Date() > deadline { break }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: rootPath, isDirectory: &isDir), isDir.boolValue, fm.isReadableFile(atPath: rootPath) else {
                continue
            }

            guard let enumerator = fm.enumerator(
                at: URL(fileURLWithPath: rootPath, isDirectory: true),
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles],
                errorHandler: { _, _ in true }
            ) else { continue }

            var counter = 0
            while let item = enumerator.nextObject() as? URL {
                var stopNow = false
                autoreleasepool {
                    counter += 1
                    if counter % 256 == 0, Date() > deadline {
                        stopNow = true
                        return
                    }
                    let name = item.lastPathComponent
                    if name == ".Trash" || name == "node_modules" || name == ".git" || item.pathExtension.lowercased() == "app" {
                        enumerator.skipDescendants()
                        return
                    }
                    guard let vals = try? item.resourceValues(forKeys: Set(keys)) else { return }
                    if vals.isSymbolicLink == true {
                        enumerator.skipDescendants()
                        return
                    }
                    guard vals.isRegularFile == true else { return }
                    let logicalSize = Int64(vals.fileSize ?? vals.totalFileAllocatedSize ?? 0)
                    guard logicalSize >= minSizeBytes else { return }

                    sizeBuckets[logicalSize, default: []].append(
                        CandidateFile(url: item, logicalSize: logicalSize, modifiedAt: vals.contentModificationDate)
                    )
                }
                if stopNow { break }
            }
        }

        // Stage 2: Partial 64 KB prefix hash for same-size buckets with count >= 2
        var partialBuckets: [String: [CandidateFile]] = [:]
        for (size, candidates) in sizeBuckets where candidates.count >= 2 {
            if Date() > deadline { break }
            for item in candidates {
                if Date() > deadline { break }
                guard let prefixHash = partialSHA256Hex(url: item.url, maxBytes: 65_536) else { continue }
                let key = "\(size)-\(prefixHash)"
                partialBuckets[key, default: []].append(item)
            }
        }

        // Stage 3: Streaming full SHA-256 hash only for partial-hash collisions
        var fullBuckets: [String: [CandidateFile]] = [:]
        for (_, candidates) in partialBuckets where candidates.count >= 2 {
            if Date() > deadline { break }
            for item in candidates {
                if Date() > deadline { break }
                guard let fullHash = fullSHA256Hex(url: item.url) else { continue }
                fullBuckets[fullHash, default: []].append(item)
            }
        }

        var groups: [DuplicateGroup] = []
        for (hash, items) in fullBuckets where items.count >= 2 {
            let sortedFiles = items
                .sorted { a, b in
                    let da = a.modifiedAt ?? .distantPast
                    let db = b.modifiedAt ?? .distantPast
                    if da != db { return da > db }
                    return a.url.path.count < b.url.path.count
                }
                .map { item in
                    DuplicateFileEntry(
                        name: item.url.lastPathComponent,
                        path: item.url.path,
                        sizeBytes: item.logicalSize,
                        modifiedAt: item.modifiedAt,
                        canMoveToTrash: StorageExplorerService.isSafeToTrash(path: item.url.path)
                    )
                }

            let unitSize = items.first?.logicalSize ?? 0
            groups.append(
                DuplicateGroup(
                    sha256: hash,
                    fileSizeBytes: unitSize,
                    files: sortedFiles
                )
            )
        }

        return Array(groups.sorted { $0.reclaimableBytes > $1.reclaimableBytes }.prefix(50))
    }

    private static func partialSHA256Hex(url: URL, maxBytes: Int) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: maxBytes) else { return nil }
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func fullSHA256Hex(url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: 262_144)
            if chunk.isEmpty { return false }
            hasher.update(data: chunk)
            return true
        }) {}
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
