import Foundation

final class FocusHistoryStore {
    let baseDirectory: URL
    let jsonURL: URL

    private let maxRecords = 500

    init(baseDirectory: URL? = nil) {
        if let customDir = baseDirectory {
            self.baseDirectory = customDir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        self.jsonURL = self.baseDirectory.appendingPathComponent("focus_history.json")
        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
    }

    func loadSessions() -> [FocusSessionRecord] {
        guard let data = try? Data(contentsOf: jsonURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([FocusSessionRecord].self, from: data)) ?? []
    }

    @discardableResult
    func recordSession(label: String, durationMinutes: Int, completedAt: Date = Date()) -> [FocusSessionRecord] {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        var list = loadSessions()
        list.append(
            FocusSessionRecord(
                id: UUID(),
                completedAt: completedAt,
                label: label,
                durationMinutes: max(1, durationMinutes)
            )
        )
        if list.count > maxRecords {
            list = Array(list.suffix(maxRecords))
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(list) {
            try? data.write(to: jsonURL, options: .atomic)
        }
        return list
    }

    func todaySummary(records: [FocusSessionRecord]) -> (sessions: Int, minutes: Int) {
        let cal = Calendar.current
        let today = records.filter { cal.isDateInToday($0.completedAt) }
        return (today.count, today.reduce(0) { $0 + $1.durationMinutes })
    }

    func weekMinutes(records: [FocusSessionRecord]) -> Int {
        let cutoff = Date().addingTimeInterval(-7 * 86400)
        return records.filter { $0.completedAt >= cutoff }.reduce(0) { $0 + $1.durationMinutes }
    }

    func streakDays(records: [FocusSessionRecord]) -> Int {
        let cal = Calendar.current
        let activeDays = Set(records.map { cal.startOfDay(for: $0.completedAt) })
        guard !activeDays.isEmpty else { return 0 }

        var streak = 0
        var checkDay = cal.startOfDay(for: Date())
        if !activeDays.contains(checkDay),
           let yesterday = cal.date(byAdding: .day, value: -1, to: checkDay),
           activeDays.contains(yesterday) {
            checkDay = yesterday
        }

        while activeDays.contains(checkDay) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: checkDay) else { break }
            checkDay = prev
        }
        return streak
    }
}
