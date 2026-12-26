import Foundation

struct SnapshotAndInstallerService {
    static func isValidTimeMachineDateTag(_ tag: String) -> Bool {
        // Strict YYYY-MM-DD-HHMMSS validation to prevent argument injection
        guard tag.count == 17 else { return false }
        let chars = Array(tag)
        for (idx, ch) in chars.enumerated() {
            if idx == 4 || idx == 7 || idx == 10 {
                if ch != "-" { return false }
            } else {
                if !ch.isASCII || !ch.isNumber { return false }
            }
        }
        return true
    }

    static func parseLocalSnapshotsOutput(_ output: String) -> [APFSLocalSnapshotItem] {
        var items: [APFSLocalSnapshotItem] = []
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty,
                  !line.lowercased().hasPrefix("snapshots for disk") else {
                continue
            }

            if line.hasPrefix("com.apple.TimeMachine.") && line.hasSuffix(".local") {
                let withoutPrefix = String(line.dropFirst("com.apple.TimeMachine.".count))
                let dateTag = String(withoutPrefix.dropLast(".local".count))
                let valid = isValidTimeMachineDateTag(dateTag)
                items.append(
                    APFSLocalSnapshotItem(
                        id: line,
                        name: line,
                        dateTag: valid ? dateTag : nil,
                        kindLabel: "Time Machine Lokal",
                        canDelete: valid
                    )
                )
            } else if line.hasPrefix("com.apple.os.update-") {
                items.append(
                    APFSLocalSnapshotItem(
                        id: line,
                        name: line,
                        dateTag: nil,
                        kindLabel: "Snapshot Update macOS (Dilindungi)",
                        canDelete: false
                    )
                )
            } else if line.hasPrefix("com.apple.") || line.contains(".") {
                items.append(
                    APFSLocalSnapshotItem(
                        id: line,
                        name: line,
                        dateTag: nil,
                        kindLabel: "Snapshot Sistem (Dilindungi)",
                        canDelete: false
                    )
                )
            }
        }
        return items.sorted { a, b in
            if a.canDelete != b.canDelete { return a.canDelete }
            return a.name > b.name
        }
    }

    static func fetchLocalSnapshots() -> [APFSLocalSnapshotItem] {
        let tmutilPath = "/usr/bin/tmutil"
        guard FileManager.default.isExecutableFile(atPath: tmutilPath) else { return [] }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: tmutilPath)
        proc.arguments = ["listlocalsnapshots", "/"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice

        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }
        do {
            try proc.run()
        } catch {
            return []
        }
        if sem.wait(timeout: .now() + 3.0) == .timedOut {
            proc.terminate()
            return []
        }
        guard proc.terminationStatus == 0 else { return [] }
        let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return parseLocalSnapshotsOutput(output)
    }

    static func deleteTimeMachineSnapshot(dateTag: String) -> (success: Bool, message: String) {
        guard isValidTimeMachineDateTag(dateTag) else {
            return (false, "Tag snapshot tidak valid atau dilindungi sistem.")
        }
        let tmutilPath = "/usr/bin/tmutil"
        guard FileManager.default.isExecutableFile(atPath: tmutilPath) else {
            return (false, "Utilitas /usr/bin/tmutil tidak ditemukan.")
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: tmutilPath)
        proc.arguments = ["deletelocalsnapshots", dateTag]
        let pipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = errPipe

        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }
        do {
            try proc.run()
        } catch {
            return (false, "Gagal menjalankan tmutil: \(error.localizedDescription)")
        }
        if sem.wait(timeout: .now() + 15.0) == .timedOut {
            proc.terminate()
            return (false, "Penghapusan snapshot melebihi batas waktu 15 detik.")
        }
        if proc.terminationStatus == 0 {
            return (true, "Snapshot Time Machine lokal \(dateTag) berhasil dihapus.")
        }
        let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hint = errText.isEmpty ? "Mungkin memerlukan izin administrator." : errText
        return (false, "Gagal menghapus snapshot \(dateTag): \(hint)")
    }

    static func scanStaleInstallers(
        downloadsURL: URL? = nil,
        minSizeBytes: Int64 = 5_000_000,
        staleDays: Int = 7,
        now: Date = Date()
    ) -> [StaleInstallerItem] {
        let fm = FileManager.default
        let rootURL = downloadsURL ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
        guard fm.fileExists(atPath: rootURL.path) else { return [] }

        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isDirectoryKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .contentModificationDateKey
        ]
        let targetExts: Set<String> = ["dmg", "pkg", "mpkg", "xip", "zip"]

        var items: [StaleInstallerItem] = []

        func scanDir(_ dirURL: URL, depth: Int) {
            guard depth <= 2,
                  let children = try? fm.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else {
                return
            }
            for url in children {
                guard let rv = try? url.resourceValues(forKeys: Set(keys)) else { continue }
                if rv.isDirectory == true {
                    if depth < 2 {
                        scanDir(url, depth: depth + 1)
                    }
                    continue
                }
                guard rv.isRegularFile == true else { continue }

                let lowerName = url.lastPathComponent.lowercased()
                let isTarGz = lowerName.hasSuffix(".tar.gz")
                let ext = isTarGz ? "tar.gz" : url.pathExtension.lowercased()
                guard isTarGz || targetExts.contains(ext) else { continue }

                let size = Int64(rv.totalFileAllocatedSize ?? rv.fileSize ?? 0)
                guard size >= minSizeBytes else { continue }

                let modDate = rv.contentModificationDate ?? now
                let ageDays = max(0, Int(now.timeIntervalSince(modDate) / 86400.0))
                guard ageDays >= staleDays else { continue }

                let path = url.path
                items.append(
                    StaleInstallerItem(
                        id: path,
                        name: url.lastPathComponent,
                        path: path,
                        fileExtension: ext.uppercased(),
                        sizeBytes: size,
                        modifiedAt: modDate,
                        ageDays: ageDays,
                        canMoveToTrash: StorageExplorerService.isSafeToTrash(path: path)
                    )
                )
            }
        }

        scanDir(rootURL, depth: 0)
        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
