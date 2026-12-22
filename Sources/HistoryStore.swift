import Foundation

struct HistoryInsights {
    let netUsedDeltaBytes: Int64
    let growthRatePerHourBytes: Double
    let topGrowingFolderName: String?
    let topGrowingDeltaBytes: Int64
    let entryCount: Int
}

final class HistoryStore {
    let baseDirectory: URL
    let jsonURL: URL
    let csvURL: URL

    private let maxEntries = 2016
    private let maxAgeSeconds: TimeInterval = 7 * 24 * 3600

    init(baseDirectory: URL? = nil) {
        if let customDir = baseDirectory {
            self.baseDirectory = customDir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        self.jsonURL = self.baseDirectory.appendingPathComponent("history.json")
        self.csvURL = self.baseDirectory.appendingPathComponent("disk_history.csv")
        ensureDirectoryExists()
    }

    private func ensureDirectoryExists() {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    func loadEntries() -> [HistoryEntry] {
        guard let data = try? Data(contentsOf: jsonURL) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([HistoryEntry].self, from: data)) ?? []
    }

    @discardableResult
    func recordIfNeeded(
        snapshot: DiskSnapshot,
        folders: [FolderItem],
        minIntervalSeconds: TimeInterval = 300,
        minDeltaBytes: Int64 = 50_000_000,
        force: Bool = false
    ) -> [HistoryEntry] {
        ensureDirectoryExists()
        var entries = loadEntries()

        if !force, let last = entries.last {
            let elapsed = snapshot.timestamp.timeIntervalSince(last.timestamp)
            let deltaFromLast = abs(snapshot.usedBytes - last.usedBytes)
            if elapsed < minIntervalSeconds && deltaFromLast < minDeltaBytes {
                return entries
            }
        }

        let deltaUsedBytes: Int64 = entries.last != nil ? (snapshot.usedBytes - entries.last!.usedBytes) : 0
        let largest = folders.max(by: { $0.sizeBytes < $1.sizeBytes })
        let fastestGrowing = folders
            .filter { $0.deltaBytes > 0 }
            .max(by: { $0.deltaBytes < $1.deltaBytes })

        let entry = HistoryEntry(
            timestamp: snapshot.timestamp,
            totalBytes: snapshot.totalBytes,
            usedBytes: snapshot.usedBytes,
            freeBytes: snapshot.rawFreeBytes,
            purgeableBytes: snapshot.purgeableBytes,
            usedPercent: snapshot.usedPercent,
            deltaUsedBytes: deltaUsedBytes,
            largestFolderName: largest?.name ?? "-",
            largestFolderBytes: largest?.sizeBytes ?? 0,
            fastestGrowingName: fastestGrowing?.name ?? "-",
            fastestGrowingDeltaBytes: fastestGrowing?.deltaBytes ?? 0
        )

        entries.append(entry)

        let cutoff = Date().addingTimeInterval(-maxAgeSeconds)
        entries = entries.filter { $0.timestamp >= cutoff }
        if entries.count > maxEntries {
            entries = Array(entries.suffix(maxEntries))
        }

        saveEntries(entries)
        appendCSV(entry)
        return entries
    }

    func computeInsights(entries: [HistoryEntry], windowHours: Double) -> HistoryInsights {
        let cutoff = Date().addingTimeInterval(-windowHours * 3600.0)
        let filtered = entries.filter { $0.timestamp >= cutoff }.sorted { $0.timestamp < $1.timestamp }

        guard let first = filtered.first, let last = filtered.last else {
            return HistoryInsights(
                netUsedDeltaBytes: 0,
                growthRatePerHourBytes: 0,
                topGrowingFolderName: nil,
                topGrowingDeltaBytes: 0,
                entryCount: 0
            )
        }

        let netDelta = last.usedBytes - first.usedBytes
        let hours = max(0.05, last.timestamp.timeIntervalSince(first.timestamp) / 3600.0)
        let rate = filtered.count >= 2 ? (Double(netDelta) / hours) : 0

        var growthTotals: [String: Int64] = [:]
        for item in filtered where item.fastestGrowingDeltaBytes > 0 && item.fastestGrowingName != "-" {
            growthTotals[item.fastestGrowingName, default: 0] += item.fastestGrowingDeltaBytes
        }
        let topGrower = growthTotals.max(by: { $0.value < $1.value })

        return HistoryInsights(
            netUsedDeltaBytes: netDelta,
            growthRatePerHourBytes: rate,
            topGrowingFolderName: topGrower?.key,
            topGrowingDeltaBytes: topGrower?.value ?? 0,
            entryCount: filtered.count
        )
    }

    func clearHistory() {
        try? FileManager.default.removeItem(at: jsonURL)
        try? FileManager.default.removeItem(at: csvURL)
    }

    private func saveEntries(_ entries: [HistoryEntry]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: jsonURL, options: .atomic)
        }
    }

    private func appendCSV(_ entry: HistoryEntry) {
        let iso = ISO8601DateFormatter()
        let ts = iso.string(from: entry.timestamp)
        let header = "timestamp,used_percent,used_gb,free_gb,purgeable_gb,delta_used_mb,largest_folder,fastest_growing_folder,fastest_growing_delta_mb\n"

        let row = String(
            format: "%@,%.2f,%.2f,%.2f,%.2f,%.2f,%@,%@,%.2f\n",
            ts,
            entry.usedPercent,
            ByteFormatting.toGB(entry.usedBytes),
            ByteFormatting.toGB(entry.freeBytes),
            ByteFormatting.toGB(entry.purgeableBytes),
            ByteFormatting.toMB(entry.deltaUsedBytes),
            csvEscape(entry.largestFolderName),
            csvEscape(entry.fastestGrowingName),
            ByteFormatting.toMB(entry.fastestGrowingDeltaBytes)
        )

        if !FileManager.default.fileExists(atPath: csvURL.path) {
            try? (header + row).write(to: csvURL, atomically: true, encoding: .utf8)
            return
        }

        if let handle = try? FileHandle(forWritingTo: csvURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            if let data = row.data(using: .utf8) {
                try? handle.write(contentsOf: data)
            }
        }
    }

    private func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }
}
