import Foundation
import Darwin

final class MemoryWatchdogService {
    struct Sample: Equatable {
        let timestamp: Date
        let memoryBytes: Int64
        let name: String
        let isUserApp: Bool
    }

    private let maxRetentionSeconds: TimeInterval = 30 * 60
    private var historyByPID: [Int32: [Sample]] = [:]
    private(set) var frozenRecords: [FrozenProcessRecord] = []

    private let storeURL: URL

    private static let protectedProcessNames: Set<String> = [
        "finder", "dock", "windowserver", "loginwindow", "systemuiserver",
        "controlcenter", "notificationcenter", "macpulse", "spotlight",
        "coreaudiod", "bluetoothd", "launchd", "kernel_task",
        "terminal", "iterm2", "warp", "ghostty", "activity monitor",
        "antigravity"
    ]

    init(baseDirectory: URL? = nil) {
        let dir: URL
        if let custom = baseDirectory {
            dir = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            dir = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storeURL = dir.appendingPathComponent("frozen_pids.json")
        self.frozenRecords = Self.loadPersistedRecords(from: storeURL)
    }

    // MARK: - Memory Leak Watchdog

    @discardableResult
    func recordAndAnalyze(
        processes: [ProcessMemoryItem],
        now: Date = Date()
    ) -> [MemoryLeakSuspect] {
        let activePIDs = Set(processes.map(\.pid))
        let cutoff = now.addingTimeInterval(-maxRetentionSeconds)

        for pid in Array(historyByPID.keys) where !activePIDs.contains(pid) {
            historyByPID.removeValue(forKey: pid)
        }

        for proc in processes {
            var list = historyByPID[proc.pid] ?? []
            list.append(
                Sample(
                    timestamp: now,
                    memoryBytes: proc.memoryBytes,
                    name: proc.name,
                    isUserApp: proc.isUserApp
                )
            )
            list.removeAll { $0.timestamp < cutoff }
            historyByPID[proc.pid] = list
        }

        return Self.analyzeSamples(historyByPID)
    }

    static func analyzeSamples(
        _ history: [Int32: [Sample]],
        minSamples: Int = 4,
        minWindowSeconds: TimeInterval = 180.0,
        minGrowthBytes: Int64 = 250_000_000,
        minRateMBPerMin: Double = 12.0,
        minCurrentBytes: Int64 = 400_000_000
    ) -> [MemoryLeakSuspect] {
        var suspects: [MemoryLeakSuspect] = []

        for (pid, rawSamples) in history {
            let samples = rawSamples.sorted { $0.timestamp < $1.timestamp }
            guard samples.count >= minSamples,
                  let earliest = samples.first,
                  let latest = samples.last else {
                continue
            }

            let spanSeconds = latest.timestamp.timeIntervalSince(earliest.timestamp)
            guard spanSeconds >= minWindowSeconds else { continue }
            guard latest.memoryBytes >= minCurrentBytes else { continue }

            let growth = latest.memoryBytes - earliest.memoryBytes
            guard growth >= minGrowthBytes else { continue }

            let windowMinutes = spanSeconds / 60.0
            let rateMBPerMin = (Double(growth) / 1_000_000.0) / max(0.1, windowMinutes)
            guard rateMBPerMin >= minRateMBPerMin else { continue }

            var nonDecreasingSteps = 0
            let totalSteps = samples.count - 1
            for idx in 1..<samples.count {
                // Tolerate tiny noise up to 2 MB between consecutive polls
                if samples[idx].memoryBytes + 2_000_000 >= samples[idx - 1].memoryBytes {
                    nonDecreasingSteps += 1
                }
            }
            let monotonicRatio = Double(nonDecreasingSteps) / Double(max(1, totalSteps))
            guard monotonicRatio >= 0.6 else { continue }

            let severity: HealthLevel = (growth >= 500_000_000 || rateMBPerMin >= 25.0) ? .critical : .warning
            suspects.append(
                MemoryLeakSuspect(
                    pid: pid,
                    name: latest.name,
                    isUserApp: latest.isUserApp,
                    currentBytes: latest.memoryBytes,
                    growthBytes: growth,
                    rateMBPerMinute: rateMBPerMin,
                    windowMinutes: windowMinutes,
                    severity: severity
                )
            )
        }

        return suspects.sorted { a, b in
            if a.severity != b.severity {
                return a.severity == .critical
            }
            return a.rateMBPerMinute > b.rateMBPerMinute
        }
    }

    // MARK: - Safe Process Freeze & Thaw (SIGSTOP / SIGCONT)

    static func isSafeToFreeze(pid: Int32, processName: String, isUserApp: Bool) -> Bool {
        guard isUserApp else { return false }
        guard pid > 1 else { return false }
        guard pid != ProcessInfo.processInfo.processIdentifier else { return false }

        let normalized = processName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return false }
        if protectedProcessNames.contains(normalized) { return false }
        if normalized.hasPrefix("com.apple.") || normalized.contains("windowserver") || normalized.contains("macpulse") {
            return false
        }
        return true
    }

    func freezeProcess(
        pid: Int32,
        name: String,
        memoryBytes: Int64,
        isUserApp: Bool
    ) -> (success: Bool, message: String, record: FrozenProcessRecord?) {
        guard Self.isSafeToFreeze(pid: pid, processName: name, isUserApp: isUserApp) else {
            return (false, "Proses sistem atau penting (\(name)) dilindungi dari Freeze.", nil)
        }
        if frozenRecords.contains(where: { $0.pid == pid }) {
            return (false, "\(name) sudah dalam status dibekukan.", nil)
        }
        guard Darwin.kill(pid, 0) == 0 else {
            return (false, "Proses \(name) (PID \(pid)) sudah tidak aktif.", nil)
        }
        guard Darwin.kill(pid, SIGSTOP) == 0 else {
            return (false, "Gagal membekukan \(name): izin proses ditolak sistem.", nil)
        }

        let record = FrozenProcessRecord(
            pid: pid,
            name: name,
            memoryBytes: memoryBytes,
            frozenAt: Date()
        )
        frozenRecords.append(record)
        persistRecords()
        return (true, "\(name) dibekukan sementara (CPU 0%). Klik Cairkan kapan saja.", record)
    }

    func thawProcess(pid: Int32) -> (success: Bool, message: String) {
        let matched = frozenRecords.first(where: { $0.pid == pid })
        let label = matched?.name ?? "PID \(pid)"
        let alive = (Darwin.kill(pid, 0) == 0)
        var resumed = false
        if alive {
            resumed = (Darwin.kill(pid, SIGCONT) == 0)
        }
        frozenRecords.removeAll { $0.pid == pid }
        persistRecords()

        if !alive {
            return (true, "\(label) sudah ditutup sebelumnya dan dihapus dari daftar beku.")
        }
        if resumed {
            return (true, "\(label) berhasil dicairkan kembali.")
        }
        return (false, "Gagal mencairkan \(label) (PID \(pid)).")
    }

    @discardableResult
    func thawAllProcesses() -> Int {
        var recordsToThaw = frozenRecords
        let persisted = Self.loadPersistedRecords(from: storeURL)
        for rec in persisted where !recordsToThaw.contains(where: { $0.pid == rec.pid }) {
            recordsToThaw.append(rec)
        }

        var count = 0
        for rec in recordsToThaw {
            if Darwin.kill(rec.pid, 0) == 0 {
                if Darwin.kill(rec.pid, SIGCONT) == 0 {
                    count += 1
                }
            }
        }
        frozenRecords.removeAll()
        persistRecords()
        return count
    }

    func recoverStaleFrozenProcesses() {
        let stale = Self.loadPersistedRecords(from: storeURL)
        guard !stale.isEmpty else { return }
        for rec in stale {
            if Darwin.kill(rec.pid, 0) == 0 {
                _ = Darwin.kill(rec.pid, SIGCONT)
            }
        }
        frozenRecords.removeAll()
        persistRecords()
    }

    func pruneExitedFrozenProcesses() {
        let beforeCount = frozenRecords.count
        frozenRecords.removeAll { Darwin.kill($0.pid, 0) != 0 }
        if frozenRecords.count != beforeCount {
            persistRecords()
        }
    }

    private func persistRecords() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(frozenRecords) {
            try? data.write(to: storeURL, options: .atomic)
        }
    }

    private static func loadPersistedRecords(from url: URL) -> [FrozenProcessRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([FrozenProcessRecord].self, from: data)) ?? []
    }
}
