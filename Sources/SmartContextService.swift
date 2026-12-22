import Foundation

struct SmartContextService {
    static let meetingKeywords = [
        "zoom", "microsoft teams", "teams", "facetime", "obs",
        "webex", "discord", "loom", "google meet"
    ]

    static let codingKeywords = [
        "xcode", "docker", "code", "cursor", "android studio",
        "xcodebuild", "swiftc", "cargo", "ffmpeg", "gradle", "node"
    ]

    static func detectContextProfile(
        runningAppNames: [String],
        processes: [ProcessMemoryItem],
        battery: BatterySnapshot?,
        memory: MemorySnapshot?,
        settings: MacPulseSettings
    ) -> SmartContextState {
        if !settings.smartContextProfilesEnabled {
            return SmartContextState(
                activeProfile: .normal,
                isManualOverride: false,
                triggerReason: "Profil konteks otomatis dinonaktifkan di Pengaturan.",
                recommendedAwakeMode: nil,
                suppressNonCriticalAlerts: false
            )
        }

        if settings.manualContextProfileOverride != .auto {
            let mode = settings.manualContextProfileOverride
            let awakeRecommendation: AwakeMode?
            switch mode {
            case .meeting: awakeRecommendation = .displayAndSystem
            case .coding: awakeRecommendation = .systemOnly
            case .batterySaver, .normal, .auto: awakeRecommendation = nil
            }
            return SmartContextState(
                activeProfile: mode,
                isManualOverride: true,
                triggerReason: "Dipilih manual oleh pengguna (\(mode.rawValue)).",
                recommendedAwakeMode: awakeRecommendation,
                suppressNonCriticalAlerts: (mode == .meeting)
            )
        }

        // Priority 1: Low battery (unplugged <= 25%) or elevated thermal
        if let batt = battery, batt.isAvailable && !batt.isPluggedIn && batt.chargePercent <= 25 {
            return SmartContextState(
                activeProfile: .batterySaver,
                isManualOverride: false,
                triggerReason: "Baterai \(batt.chargePercent)% (tidak dicas): profil Hemat Daya aktif.",
                recommendedAwakeMode: nil,
                suppressNonCriticalAlerts: false
            )
        }

        if let mem = memory, (mem.thermal == .serious || mem.thermal == .critical) {
            return SmartContextState(
                activeProfile: .batterySaver,
                isManualOverride: false,
                triggerReason: "Suhu MacBook \(mem.thermal.label): Keep-Awake ditahan agar suhu turun.",
                recommendedAwakeMode: nil,
                suppressNonCriticalAlerts: false
            )
        }

        let normalizedApps = runningAppNames.map { $0.lowercased() }
        let normalizedProcs = processes.map { $0.name.lowercased() }
        let allNames = normalizedApps + normalizedProcs

        // Priority 2: Meeting / Screen Sharing / Recording
        if let matchedMeeting = findMatchedKeyword(in: allNames, keywords: meetingKeywords) {
            return SmartContextState(
                activeProfile: .meeting,
                isManualOverride: false,
                triggerReason: "Terdeteksi aplikasi panggilan/rekam layar (\(matchedMeeting)).",
                recommendedAwakeMode: .displayAndSystem,
                suppressNonCriticalAlerts: true
            )
        }

        // Priority 3: Coding / Heavy Build
        if let matchedCoding = findMatchedKeyword(in: allNames, keywords: codingKeywords) {
            return SmartContextState(
                activeProfile: .coding,
                isManualOverride: false,
                triggerReason: "Terdeteksi lingkungan dev/build aktif (\(matchedCoding)).",
                recommendedAwakeMode: .systemOnly,
                suppressNonCriticalAlerts: false
            )
        }

        if let hotDev = processes.first(where: { $0.cpuPercent >= 55.0 && $0.isUserApp }) {
            return SmartContextState(
                activeProfile: .coding,
                isManualOverride: false,
                triggerReason: "Beban CPU tinggi terdeteksi pada \(hotDev.name) (\(String(format: "%.0f%%", hotDev.cpuPercent))).",
                recommendedAwakeMode: .systemOnly,
                suppressNonCriticalAlerts: false
            )
        }

        return SmartContextState(
            activeProfile: .normal,
            isManualOverride: false,
            triggerReason: "Aktivitas harian standar tanpa pemicu khusus.",
            recommendedAwakeMode: nil,
            suppressNonCriticalAlerts: false
        )
    }

    static func estimateProcessBatteryDrains(
        battery: BatterySnapshot?,
        processes: [ProcessMemoryItem],
        totalCPUPercent: Double,
        limit: Int = 6
    ) -> [ProcessBatteryDrainItem] {
        var candidates = processes.filter { $0.cpuPercent >= 1.5 }
        if candidates.isEmpty {
            candidates = Array(processes.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(5))
                .filter { $0.cpuPercent > 0.2 }
        }
        guard !candidates.isEmpty else { return [] }

        let isUnpluggedDischarging = (battery?.isAvailable == true && battery?.isPluggedIn == false && abs(battery?.watts ?? 0) >= 2.0)
        let systemWatts: Double
        let isEstimateOnPluggedIn: Bool
        if isUnpluggedDischarging, let battWatts = battery?.watts {
            systemWatts = max(5.0, abs(battWatts))
            isEstimateOnPluggedIn = false
        } else {
            systemWatts = max(6.5, 5.5 + max(0.0, totalCPUPercent) * 0.18)
            isEstimateOnPluggedIn = true
        }

        // Subtract baseline display/board idle watts (~3.5 W) and allocate proportionally by CPU share
        let variablePoolWatts = max(2.0, systemWatts - 3.5)
        let cpuWeightSum = max(1.0, candidates.reduce(0.0) { $0 + max(0.5, $1.cpuPercent) })

        let remainingWh: Double
        if let batt = battery, batt.isAvailable, batt.currentCapacityMah > 0 {
            let volts = max(10.0, batt.voltageVolts > 1.0 ? batt.voltageVolts : 11.4)
            remainingWh = (Double(batt.currentCapacityMah) * volts) / 1000.0
        } else {
            remainingWh = 45.0
        }

        let currentRuntimeMin = (remainingWh / max(4.0, systemWatts)) * 60.0

        let items: [ProcessBatteryDrainItem] = candidates.map { proc in
            let share = min(0.75, max(0.5, proc.cpuPercent) / cpuWeightSum)
            let estWatts = max(0.3, variablePoolWatts * share)
            let reducedSystemWatts = max(3.5, systemWatts - estWatts)
            let improvedRuntimeMin = (remainingWh / reducedSystemWatts) * 60.0
            let savedMinutes = Int(max(0.0, min(240.0, (improvedRuntimeMin - currentRuntimeMin).rounded())))

            return ProcessBatteryDrainItem(
                pid: proc.pid,
                name: proc.name,
                isUserApp: proc.isUserApp,
                cpuPercent: proc.cpuPercent,
                memoryBytes: proc.memoryBytes,
                estimatedWatts: estWatts,
                estimatedMinutesSaved: savedMinutes,
                isEstimateOnPluggedIn: isEstimateOnPluggedIn
            )
        }

        return Array(
            items.sorted {
                if abs($0.estimatedWatts - $1.estimatedWatts) > 0.05 {
                    return $0.estimatedWatts > $1.estimatedWatts
                }
                return $0.cpuPercent > $1.cpuPercent
            }
            .prefix(limit)
        )
    }

    private static func findMatchedKeyword(in haystack: [String], keywords: [String]) -> String? {
        for kw in keywords {
            if let hit = haystack.first(where: { $0.contains(kw) }) {
                return hit.capitalized
            }
        }
        return nil
    }
}
