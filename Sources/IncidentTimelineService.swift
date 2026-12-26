import Foundation

final class IncidentTimelineStore {
    let baseDirectory: URL
    let jsonURL: URL

    private var cachedIncidents: [SystemIncidentItem] = []
    private var lastRecordedByKind: [SystemIncidentKind: Date] = [:]
    private let retentionSeconds: TimeInterval = 7 * 24 * 3600
    private let cooldownSeconds: TimeInterval = 15 * 60
    private let maxStoredEntries = 80

    init(baseDirectory: URL? = nil) {
        if let custom = baseDirectory {
            self.baseDirectory = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        self.jsonURL = self.baseDirectory.appendingPathComponent("incidents.json")
        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
        self.cachedIncidents = loadPersisted()
    }

    static func parseDiagnosticReportFilename(_ filename: String, modifiedAt: Date, path: String) -> SystemIncidentItem? {
        let lower = filename.lowercased()
        guard lower.hasSuffix(".ips") || lower.hasSuffix(".crash") || lower.hasSuffix(".diag") else {
            return nil
        }
        guard !lower.contains(".synced") && !lower.hasPrefix("sfa-") else {
            return nil
        }

        let base = filename
            .replacingOccurrences(of: ".ips", with: "")
            .replacingOccurrences(of: ".crash", with: "")
            .replacingOccurrences(of: ".diag", with: "")
        let appName: String
        if let dashRange = base.range(of: "-202") {
            appName = String(base[..<dashRange.lowerBound])
        } else if let underRange = base.range(of: "_202") {
            appName = String(base[..<underRange.lowerBound])
        } else {
            appName = base
        }
        let cleanedName = appName.isEmpty ? filename : appName
        let kindLabel = lower.hasSuffix(".diag") ? "Laporan Diagnostik" : "Crash Aplikasi"

        return SystemIncidentItem(
            id: "diag-\(filename)",
            timestamp: modifiedAt,
            kind: .crash,
            title: "\(kindLabel): \(cleanedName)",
            detail: "Tercatat oleh macOS di DiagnosticReports (\(filename)).",
            metricLabel: lower.hasSuffix(".diag") ? "Diag" : "Crash",
            culprits: [cleanedName],
            logPath: path
        )
    }

    static func scanDiagnosticReports(maxAgeHours: Double = 168.0) -> [SystemIncidentItem] {
        let fm = FileManager.default
        let dir = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports", isDirectory: true)
        guard let files = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let cutoff = Date().addingTimeInterval(-maxAgeHours * 3600.0)
        var items: [SystemIncidentItem] = []

        for url in files {
            guard let rv = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                  rv.isRegularFile == true,
                  let modDate = rv.contentModificationDate,
                  modDate >= cutoff else {
                continue
            }
            if let item = parseDiagnosticReportFilename(url.lastPathComponent, modifiedAt: modDate, path: url.path) {
                items.append(item)
            }
        }
        return items.sorted { $0.timestamp > $1.timestamp }
    }

    @discardableResult
    func recordIncidentIfNeeded(
        kind: SystemIncidentKind,
        title: String,
        detail: String,
        metricLabel: String,
        culprits: [String],
        now: Date = Date()
    ) -> Bool {
        if let last = lastRecordedByKind[kind], now.timeIntervalSince(last) < cooldownSeconds {
            return false
        }
        lastRecordedByKind[kind] = now

        let item = SystemIncidentItem(
            id: "\(kind.rawValue)-\(Int(now.timeIntervalSince1970))",
            timestamp: now,
            kind: kind,
            title: title,
            detail: detail,
            metricLabel: metricLabel,
            culprits: Array(culprits.prefix(3)),
            logPath: nil
        )
        cachedIncidents.insert(item, at: 0)
        pruneAndPersist(now: now)
        return true
    }

    func loadCombinedTimeline(maxAgeHours: Double = 168.0) -> [SystemIncidentItem] {
        let cutoff = Date().addingTimeInterval(-maxAgeHours * 3600.0)
        let stored = cachedIncidents.filter { $0.timestamp >= cutoff }
        let crashes = Self.scanDiagnosticReports(maxAgeHours: maxAgeHours)
        return (stored + crashes).sorted { $0.timestamp > $1.timestamp }
    }

    private func pruneAndPersist(now: Date) {
        let cutoff = now.addingTimeInterval(-retentionSeconds)
        cachedIncidents = Array(
            cachedIncidents
                .filter { $0.timestamp >= cutoff }
                .sorted { $0.timestamp > $1.timestamp }
                .prefix(maxStoredEntries)
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(cachedIncidents) {
            try? data.write(to: jsonURL, options: .atomic)
        }
    }

    private func loadPersisted() -> [SystemIncidentItem] {
        guard let data = try? Data(contentsOf: jsonURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([SystemIncidentItem].self, from: data)) ?? []
    }
}
