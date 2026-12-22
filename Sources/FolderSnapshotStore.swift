import Foundation

final class FolderSnapshotStore {
    let baseDirectory: URL
    let jsonURL: URL

    private let maxSnapshots = 168
    private let maxAgeSeconds: TimeInterval = 30 * 24 * 3600

    init(baseDirectory: URL? = nil) {
        if let customDir = baseDirectory {
            self.baseDirectory = customDir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        self.jsonURL = self.baseDirectory.appendingPathComponent("folder_snapshots.json")
        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
    }

    func loadSnapshots() -> [FolderTreeSnapshot] {
        guard let data = try? Data(contentsOf: jsonURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([FolderTreeSnapshot].self, from: data)) ?? []
    }

    @discardableResult
    func recordSnapshot(disk: DiskSnapshot, folders: [FolderItem], force: Bool = false) -> [FolderTreeSnapshot] {
        guard !folders.isEmpty else { return loadSnapshots() }
        var snapshots = loadSnapshots()

        if !force, let last = snapshots.last {
            let elapsed = disk.timestamp.timeIntervalSince(last.timestamp)
            if elapsed < 3600 {
                return snapshots
            }
        }

        let records = folders.map {
            FolderSizeRecord(name: $0.name, path: $0.path, sizeBytes: $0.sizeBytes)
        }
        let snap = FolderTreeSnapshot(
            id: UUID(),
            timestamp: disk.timestamp,
            totalUsedBytes: disk.usedBytes,
            freeBytes: disk.rawFreeBytes,
            folders: records
        )
        snapshots.append(snap)

        let cutoff = Date().addingTimeInterval(-maxAgeSeconds)
        snapshots = snapshots.filter { $0.timestamp >= cutoff }
        if snapshots.count > maxSnapshots {
            snapshots = Array(snapshots.suffix(maxSnapshots))
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(snapshots) {
            try? data.write(to: jsonURL, options: .atomic)
        }

        return snapshots
    }

    static func computeDiff(
        baseline: FolderTreeSnapshot,
        current: FolderTreeSnapshot
    ) -> (netDiskDelta: Int64, items: [FolderDiffItem]) {
        let netDiskDelta = current.totalUsedBytes - baseline.totalUsedBytes
        var beforeByPath: [String: FolderSizeRecord] = [:]
        var afterByPath: [String: FolderSizeRecord] = [:]

        for item in baseline.folders { beforeByPath[item.path] = item }
        for item in current.folders { afterByPath[item.path] = item }

        let allPaths = Set(beforeByPath.keys).union(afterByPath.keys)
        var diffs: [FolderDiffItem] = []

        for path in allPaths {
            let beforeRec = beforeByPath[path]
            let afterRec = afterByPath[path]
            let beforeB = beforeRec?.sizeBytes ?? 0
            let afterB = afterRec?.sizeBytes ?? 0
            let delta = afterB - beforeB
            if abs(delta) < 1_000_000 { continue }

            diffs.append(
                FolderDiffItem(
                    name: afterRec?.name ?? beforeRec?.name ?? URL(fileURLWithPath: path).lastPathComponent,
                    path: path,
                    beforeBytes: beforeB,
                    afterBytes: afterB,
                    deltaBytes: delta
                )
            )
        }

        return (netDiskDelta, diffs.sorted { abs($0.deltaBytes) > abs($1.deltaBytes) })
    }

    static func computeTimeline(
        snapshots: [FolderTreeSnapshot],
        windowHours: Double
    ) -> StorageTimelineReport {
        let sorted = snapshots.sorted { $0.timestamp < $1.timestamp }
        guard let latest = sorted.last else {
            return StorageTimelineReport(
                windowHours: windowHours,
                netDiskDelta: 0,
                points: [],
                culprits: [],
                baselineTimestamp: nil,
                latestTimestamp: nil
            )
        }

        let cutoff = latest.timestamp.addingTimeInterval(-windowHours * 3600.0)
        var inWindow = sorted.filter { $0.timestamp >= cutoff }
        if inWindow.count < 2 && sorted.count >= 2 {
            inWindow = Array(sorted.suffix(2))
        }

        guard let baseline = inWindow.first, inWindow.count >= 2 else {
            let singlePoint = StorageTimelinePoint(
                id: latest.id,
                timestamp: latest.timestamp,
                usedBytes: latest.totalUsedBytes,
                freeBytes: latest.freeBytes,
                stepDeltaBytes: 0,
                topMoverName: nil,
                topMoverDeltaBytes: 0
            )
            return StorageTimelineReport(
                windowHours: windowHours,
                netDiskDelta: 0,
                points: [singlePoint],
                culprits: [],
                baselineTimestamp: latest.timestamp,
                latestTimestamp: latest.timestamp
            )
        }

        var timelinePoints: [StorageTimelinePoint] = []
        for idx in 0..<inWindow.count {
            let curr = inWindow[idx]
            if idx == 0 {
                timelinePoints.append(
                    StorageTimelinePoint(
                        id: curr.id,
                        timestamp: curr.timestamp,
                        usedBytes: curr.totalUsedBytes,
                        freeBytes: curr.freeBytes,
                        stepDeltaBytes: 0,
                        topMoverName: nil,
                        topMoverDeltaBytes: 0
                    )
                )
            } else {
                let prev = inWindow[idx - 1]
                let stepDelta = curr.totalUsedBytes - prev.totalUsedBytes
                let diff = computeDiff(baseline: prev, current: curr)
                let topMover = diff.items.first
                timelinePoints.append(
                    StorageTimelinePoint(
                        id: curr.id,
                        timestamp: curr.timestamp,
                        usedBytes: curr.totalUsedBytes,
                        freeBytes: curr.freeBytes,
                        stepDeltaBytes: stepDelta,
                        topMoverName: topMover?.name,
                        topMoverDeltaBytes: topMover?.deltaBytes ?? 0
                    )
                )
            }
        }

        let overallDiff = computeDiff(baseline: baseline, current: latest)
        let positiveTotal = overallDiff.items
            .filter { $0.deltaBytes > 0 }
            .reduce(Int64(0)) { $0 + $1.deltaBytes }
        let denominator = Double(max(1, positiveTotal))

        let sortedItems = overallDiff.items.sorted { a, b in
            if (a.deltaBytes > 0) != (b.deltaBytes > 0) {
                return a.deltaBytes > 0
            }
            return abs(a.deltaBytes) > abs(b.deltaBytes)
        }

        let culprits: [StorageDeltaCulprit] = sortedItems.map { item in
            let share: Double = item.deltaBytes > 0
                ? min(100.0, max(0.0, (Double(item.deltaBytes) / denominator) * 100.0))
                : 0.0
            return StorageDeltaCulprit(
                name: item.name,
                path: item.path,
                startBytes: item.beforeBytes,
                endBytes: item.afterBytes,
                deltaBytes: item.deltaBytes,
                contributionPercent: share,
                canMoveToTrash: StorageExplorerService.isSafeToTrash(path: item.path)
            )
        }

        return StorageTimelineReport(
            windowHours: windowHours,
            netDiskDelta: overallDiff.netDiskDelta,
            points: timelinePoints,
            culprits: culprits,
            baselineTimestamp: baseline.timestamp,
            latestTimestamp: latest.timestamp
        )
    }
}
