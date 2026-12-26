import Foundation
import SwiftUI

// MARK: - Navigation & Health

enum HealthLevel: String, Codable {
    case healthy
    case warning
    case critical

    var label: String {
        switch self {
        case .healthy: return "Aman"
        case .warning: return "Waspada"
        case .critical: return "Kritis"
        }
    }

    var color: Color {
        switch self {
        case .healthy: return MacPulseTheme.healthy
        case .warning: return MacPulseTheme.warning
        case .critical: return MacPulseTheme.critical
        }
    }

    var strokeColor: Color {
        switch self {
        case .healthy: return MacPulseTheme.healthyStroke
        case .warning: return MacPulseTheme.warningStroke
        case .critical: return MacPulseTheme.criticalStroke
        }
    }

    var onSoftColor: Color {
        switch self {
        case .healthy: return MacPulseTheme.healthy
        case .warning: return MacPulseTheme.warningOnSoft
        case .critical: return MacPulseTheme.critical
        }
    }

    var softFill: Color {
        switch self {
        case .healthy: return MacPulseTheme.healthySoftFill
        case .warning: return MacPulseTheme.warningSoftFill
        case .critical: return MacPulseTheme.criticalSoftFill
        }
    }

    var systemImage: String {
        switch self {
        case .healthy: return "internaldrive"
        case .warning: return "internaldrive.fill"
        case .critical: return "exclamationmark.triangle.fill"
        }
    }
}

enum MainTab: String, CaseIterable, Identifiable {
    case overview = "Ringkasan"
    case storage = "Storage"
    case memory = "RAM"
    case battery = "Baterai"
    case awake = "Awake"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .overview: return "square.grid.2x2.fill"
        case .storage: return "internaldrive.fill"
        case .memory: return "memorychip.fill"
        case .battery: return "battery.75percent"
        case .awake: return "cup.and.saucer.fill"
        }
    }
}

enum StorageSubTab: String, CaseIterable, Identifiable {
    case culprits = "Penyebab"
    case history = "Riwayat"
    case actions = "Aksi"

    var id: String { rawValue }
}

enum FolderSortMode: String, CaseIterable, Identifiable {
    case largest = "Terbesar"
    case growing = "Membesar"

    var id: String { rawValue }
}

enum HistoryWindow: Double, CaseIterable, Identifiable {
    case sixHours = 6
    case oneDay = 24
    case sevenDays = 168

    var id: Double { rawValue }

    var label: String {
        switch self {
        case .sixHours: return "6 Jam"
        case .oneDay: return "24 Jam"
        case .sevenDays: return "7 Hari"
        }
    }
}

// MARK: - Storage Models

struct DiskSnapshot: Codable, Equatable {
    let timestamp: Date
    let totalBytes: Int64
    let rawFreeBytes: Int64
    let importantAvailableBytes: Int64
    let usedBytes: Int64
    let purgeableBytes: Int64
    let usedPercent: Double
    let apfsSnapshotCount: Int
    let apfsSnapshots: [String]

    func healthLevel(settings: MacPulseSettings) -> HealthLevel {
        let criticalThreshold = max(settings.storageCriticalPercent, settings.storageWarningPercent + 10.0)
        let tenGB: Int64 = 10_000_000_000
        if usedPercent >= criticalThreshold || rawFreeBytes < tenGB {
            return .critical
        } else if usedPercent >= settings.storageWarningPercent {
            return .warning
        } else {
            return .healthy
        }
    }
}

enum FolderCategory: String, Codable, CaseIterable, Identifiable {
    case cache
    case developer
    case appData
    case userFiles
    case system

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cache: return "Cache"
        case .developer: return "Dev"
        case .appData: return "Data"
        case .userFiles: return "File"
        case .system: return "Sistem"
        }
    }

    var systemImage: String {
        switch self {
        case .cache: return "archivebox"
        case .developer: return "hammer"
        case .appData: return "app.badge"
        case .userFiles: return "folder"
        case .system: return "gearshape.2"
        }
    }

    var tintColor: Color {
        switch self {
        case .cache: return MacPulseTheme.warningStroke
        case .developer: return MacPulseTheme.accentStroke
        case .appData: return MacPulseTheme.secondarySeries
        case .userFiles: return MacPulseTheme.healthyStroke
        case .system: return MacPulseTheme.neutralSlate
        }
    }
}

struct SubfolderItem: Identifiable, Codable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let sizeBytes: Int64
}

struct FolderItem: Identifiable, Codable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let category: FolderCategory
    let sizeBytes: Int64
    let deltaBytes: Int64
    let safetyNote: String
    let isPartialScan: Bool
    let subfolders: [SubfolderItem]
}

struct HistoryEntry: Codable, Identifiable, Equatable {
    var id: TimeInterval { timestamp.timeIntervalSince1970 }
    let timestamp: Date
    let totalBytes: Int64
    let usedBytes: Int64
    let freeBytes: Int64
    let purgeableBytes: Int64
    let usedPercent: Double
    let deltaUsedBytes: Int64
    let largestFolderName: String
    let largestFolderBytes: Int64
    let fastestGrowingName: String
    let fastestGrowingDeltaBytes: Int64
}

struct SafeCommand: Identifiable, Equatable {
    let id: String
    let title: String
    let description: String
    let command: String
    let onlyIfPathExists: String?
}

// MARK: - Memory & Thermal Models

enum MemoryPressureLevel: Int, Codable, Equatable {
    case normal = 1
    case warning = 2
    case critical = 4

    var label: String {
        switch self {
        case .normal: return "Normal"
        case .warning: return "Tinggi"
        case .critical: return "Kritis"
        }
    }

    var healthLevel: HealthLevel {
        switch self {
        case .normal: return .healthy
        case .warning: return .warning
        case .critical: return .critical
        }
    }

    var color: Color { healthLevel.color }
}

enum ThermalLevel: String, Codable, Equatable {
    case nominal
    case fair
    case serious
    case critical

    init(state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .nominal
        }
    }

    var label: String {
        switch self {
        case .nominal: return "Normal"
        case .fair: return "Hangat"
        case .serious: return "Panas"
        case .critical: return "Kritis"
        }
    }

    var color: Color {
        switch self {
        case .nominal: return MacPulseTheme.healthy
        case .fair: return MacPulseTheme.warning
        case .serious: return MacPulseTheme.warning
        case .critical: return MacPulseTheme.critical
        }
    }

    var systemImage: String {
        switch self {
        case .nominal: return "thermometer.low"
        case .fair: return "thermometer.medium"
        case .serious: return "thermometer.high"
        case .critical: return "flame.fill"
        }
    }
}

struct ProcessMemoryItem: Identifiable, Equatable {
    var id: Int32 { pid }
    let pid: Int32
    let name: String
    let bundleIdentifier: String?
    let memoryBytes: Int64
    let isUserApp: Bool
    let cpuPercent: Double

    init(
        pid: Int32,
        name: String,
        bundleIdentifier: String?,
        memoryBytes: Int64,
        isUserApp: Bool,
        cpuPercent: Double = 0.0
    ) {
        self.pid = pid
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.memoryBytes = memoryBytes
        self.isUserApp = isUserApp
        self.cpuPercent = cpuPercent
    }
}

struct MemorySnapshot: Codable, Equatable {
    let timestamp: Date
    let totalBytes: Int64
    let usedBytes: Int64
    let activeBytes: Int64
    let wiredBytes: Int64
    let compressedBytes: Int64
    let cachedFilesBytes: Int64
    let freeBytes: Int64
    let usedPercent: Double
    let swapTotalBytes: Int64
    let swapUsedBytes: Int64
    let pressure: MemoryPressureLevel
    let thermal: ThermalLevel

    func healthLevel(settings: MacPulseSettings) -> HealthLevel {
        let swapWarningBytes = Int64(settings.swapWarningGB * 1_000_000_000.0)
        if pressure == .critical || usedPercent >= 92.0 || swapUsedBytes >= max(swapWarningBytes * 2, 8_000_000_000) {
            return .critical
        } else if pressure == .warning || usedPercent >= 80.0 || swapUsedBytes >= swapWarningBytes {
            return .warning
        }
        return .healthy
    }
}

// MARK: - Battery Models

struct BatterySnapshot: Codable, Equatable {
    let timestamp: Date
    let isAvailable: Bool
    let chargePercent: Int
    let isCharging: Bool
    let isPluggedIn: Bool
    let isFullyCharged: Bool
    let watts: Double
    let voltageVolts: Double
    let amperageMA: Int
    let cycleCount: Int
    let healthPercent: Int
    let designCapacityMah: Int
    let maxCapacityMah: Int
    let currentCapacityMah: Int
    let temperatureCelsius: Double?
    let timeRemainingMinutes: Int?
    let adapterWatts: Int?
    let powerSourceName: String

    func healthLevel(settings: MacPulseSettings) -> HealthLevel {
        if !isAvailable { return .healthy }
        if !isPluggedIn && chargePercent <= settings.batteryLowThreshold {
            return .critical
        }
        if isPluggedIn && settings.batteryHighAlertEnabled && chargePercent >= settings.batteryHighThreshold && !isFullyCharged {
            return .warning
        }
        if !isPluggedIn && chargePercent <= max(30, settings.batteryLowThreshold + 10) {
            return .warning
        }
        return .healthy
    }

    var statusText: String {
        if !isAvailable { return "Tidak terdeteksi" }
        if isFullyCharged && isPluggedIn { return "Penuh · Terhubung Daya" }
        if isCharging { return "Mengisi Daya" }
        if isPluggedIn { return "Terhubung Daya (Tidak Mengisi)" }
        return "Menggunakan Baterai"
    }
}

// MARK: - Awake & Settings Models

enum AwakeMode: String, Codable, CaseIterable, Identifiable {
    case displayAndSystem
    case systemOnly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .displayAndSystem: return "Layar & Sistem"
        case .systemOnly: return "Sistem Saja"
        }
    }

    var description: String {
        switch self {
        case .displayAndSystem: return "Layar dan MacBook tetap menyala."
        case .systemOnly: return "Layar boleh redup, proses/build tetap jalan."
        }
    }
}

enum MenuBarSparklineSource: String, Codable, CaseIterable, Identifiable {
    case cpu = "CPU"
    case ram = "RAM"
    case network = "Jaringan"

    var id: String { rawValue }
}

enum MenuBarLayoutStyle: String, Codable, CaseIterable, Identifiable {
    case stacked = "Bertumpuk"
    case inline = "Sebaris"
    case iconOnly = "Ikon Saja"

    var id: String { rawValue }
}

struct MenuBarMetricItem: Equatable {
    let label: String
    let value: String
    let level: HealthLevel
    let isAccent: Bool
}

enum MenuBarDisplayStyle: String, Codable, CaseIterable, Identifiable {
    case smart
    case ssdAndRam
    case ssdAndBattery
    case allCompact
    case iconOnly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .smart: return "Cerdas (SSD + metrik aktif)"
        case .ssdAndRam: return "SSD + RAM"
        case .ssdAndBattery: return "SSD + Baterai"
        case .allCompact: return "Lengkap (SSD · RAM · Bat)"
        case .iconOnly: return "Ikon Saja"
        }
    }
}

enum NotificationDensityMode: String, Codable, CaseIterable, Identifiable {
    case criticalOnly = "Hanya Kritis"
    case balanced = "Seimbang"
    case detailed = "Detail"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .criticalOnly:
            return "Hanya darurat SSD, RAM, atau baterai kritis dengan suara aktif."
        case .balanced:
            return "Jeda pintar: maks 1 notif per 10 mnt, SSD 2 jam, RAM & anomali 1 jam."
        case .detailed:
            return "Semua peringatan aktif dengan jeda lebih singkat (SSD 30 mnt, RAM 20 mnt)."
        }
    }

    var globalMinGapSeconds: TimeInterval {
        switch self {
        case .criticalOnly: return 15 * 60
        case .balanced: return 10 * 60
        case .detailed: return 3 * 60
        }
    }

    var storageCooldownSeconds: TimeInterval {
        switch self {
        case .criticalOnly: return 4 * 3600
        case .balanced: return 2 * 3600
        case .detailed: return 30 * 60
        }
    }

    var memoryCooldownSeconds: TimeInterval {
        switch self {
        case .criticalOnly: return 2 * 3600
        case .balanced: return 60 * 60
        case .detailed: return 20 * 60
        }
    }

    var anomalyCooldownSeconds: TimeInterval {
        switch self {
        case .criticalOnly: return 2 * 3600
        case .balanced: return 60 * 60
        case .detailed: return 20 * 60
        }
    }
}

struct MacPulseSettings: Codable, Equatable {
    var storageWarningPercent: Double = 80.0
    var storageCriticalPercent: Double = 90.0
    var swapWarningGB: Double = 4.0
    var batteryHighAlertEnabled: Bool = true
    var batteryHighThreshold: Int = 80
    var batteryLowAlertEnabled: Bool = true
    var batteryLowThreshold: Int = 20
    var awakeAutoStopBatteryEnabled: Bool = true
    var awakeAutoStopBatteryPercent: Int = 20
    var notificationsEnabled: Bool = true
    var notificationDensity: NotificationDensityMode = .balanced
    var storageNotificationsEnabled: Bool = true
    var memoryNotificationsEnabled: Bool = true
    var notificationSoundCriticalOnly: Bool = true
    var folderScanIntervalMinutes: Int = 10
    var menuBarDisplayStyle: MenuBarDisplayStyle = .smart
    var menuBarLayoutStyle: MenuBarLayoutStyle = .stacked
    var smartAwakeTriggersEnabled: Bool = false
    var smartAwakeTriggerApps: [String] = ["Docker", "Xcode", "ffmpeg"]
    var largeFileMinMB: Int = 100
    var menuBarIconOnly: Bool = false
    var menuBarShowSSD: Bool = true
    var menuBarShowRAM: Bool = true
    var menuBarShowCPU: Bool = false
    var menuBarShowWatt: Bool = false
    var menuBarShowNetwork: Bool = false
    var menuBarShowTemp: Bool = false
    var menuBarShowSparkline: Bool = true
    var menuBarSparklineSource: MenuBarSparklineSource = .cpu
    var maintenanceDigestEnabled: Bool = true
    var maintenanceDigestThresholdGB: Double = 5.0
    var smartAnomalyAlertsEnabled: Bool = true
    var smartAnomalyNotificationsEnabled: Bool = true
    var hasCompletedOnboardingV22: Bool = false
    var memoryWatchdogEnabled: Bool = true
    var memoryLeakNotifyEnabled: Bool = true
    var hotspotQuotaModeEnabled: Bool = false
    var notchHUDEnabled: Bool = true
    var notchHUDAlwaysCompact: Bool = false
    var smartContextProfilesEnabled: Bool = true
    var manualContextProfileOverride: SmartContextProfileKind = .auto
    var peripheralBatteryAlertsEnabled: Bool = true
    var peripheralBatteryLowThreshold: Int = 15
    var autoClearClipboardEnabled: Bool = true
    var autoClearClipboardSecretsOnly: Bool = true
    var autoClearClipboardMinutes: Int = 3
    var thermalIncidentThresholdC: Double = 80.0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        storageWarningPercent = try c.decodeIfPresent(Double.self, forKey: .storageWarningPercent) ?? 80.0
        storageCriticalPercent = try c.decodeIfPresent(Double.self, forKey: .storageCriticalPercent) ?? 90.0
        swapWarningGB = try c.decodeIfPresent(Double.self, forKey: .swapWarningGB) ?? 4.0
        batteryHighAlertEnabled = try c.decodeIfPresent(Bool.self, forKey: .batteryHighAlertEnabled) ?? true
        batteryHighThreshold = try c.decodeIfPresent(Int.self, forKey: .batteryHighThreshold) ?? 80
        batteryLowAlertEnabled = try c.decodeIfPresent(Bool.self, forKey: .batteryLowAlertEnabled) ?? true
        batteryLowThreshold = try c.decodeIfPresent(Int.self, forKey: .batteryLowThreshold) ?? 20
        awakeAutoStopBatteryEnabled = try c.decodeIfPresent(Bool.self, forKey: .awakeAutoStopBatteryEnabled) ?? true
        awakeAutoStopBatteryPercent = try c.decodeIfPresent(Int.self, forKey: .awakeAutoStopBatteryPercent) ?? 20
        notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
        notificationDensity = try c.decodeIfPresent(NotificationDensityMode.self, forKey: .notificationDensity) ?? .balanced
        storageNotificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .storageNotificationsEnabled) ?? true
        memoryNotificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .memoryNotificationsEnabled) ?? true
        notificationSoundCriticalOnly = try c.decodeIfPresent(Bool.self, forKey: .notificationSoundCriticalOnly) ?? true
        folderScanIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .folderScanIntervalMinutes) ?? 10
        menuBarDisplayStyle = try c.decodeIfPresent(MenuBarDisplayStyle.self, forKey: .menuBarDisplayStyle) ?? .smart
        smartAwakeTriggersEnabled = try c.decodeIfPresent(Bool.self, forKey: .smartAwakeTriggersEnabled) ?? false
        smartAwakeTriggerApps = try c.decodeIfPresent([String].self, forKey: .smartAwakeTriggerApps) ?? ["Docker", "Xcode", "ffmpeg"]
        largeFileMinMB = try c.decodeIfPresent(Int.self, forKey: .largeFileMinMB) ?? 100
        menuBarIconOnly = try c.decodeIfPresent(Bool.self, forKey: .menuBarIconOnly) ?? false
        menuBarLayoutStyle = try c.decodeIfPresent(MenuBarLayoutStyle.self, forKey: .menuBarLayoutStyle) ?? (menuBarIconOnly ? .iconOnly : .stacked)
        menuBarShowSSD = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowSSD) ?? true
        menuBarShowRAM = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowRAM) ?? true
        menuBarShowCPU = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowCPU) ?? false
        menuBarShowWatt = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowWatt) ?? false
        menuBarShowNetwork = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowNetwork) ?? false
        menuBarShowTemp = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowTemp) ?? false
        menuBarShowSparkline = try c.decodeIfPresent(Bool.self, forKey: .menuBarShowSparkline) ?? true
        menuBarSparklineSource = try c.decodeIfPresent(MenuBarSparklineSource.self, forKey: .menuBarSparklineSource) ?? .cpu
        maintenanceDigestEnabled = try c.decodeIfPresent(Bool.self, forKey: .maintenanceDigestEnabled) ?? true
        maintenanceDigestThresholdGB = try c.decodeIfPresent(Double.self, forKey: .maintenanceDigestThresholdGB) ?? 5.0
        smartAnomalyAlertsEnabled = try c.decodeIfPresent(Bool.self, forKey: .smartAnomalyAlertsEnabled) ?? true
        smartAnomalyNotificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .smartAnomalyNotificationsEnabled) ?? true
        hasCompletedOnboardingV22 = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboardingV22) ?? false
        memoryWatchdogEnabled = try c.decodeIfPresent(Bool.self, forKey: .memoryWatchdogEnabled) ?? true
        memoryLeakNotifyEnabled = try c.decodeIfPresent(Bool.self, forKey: .memoryLeakNotifyEnabled) ?? true
        hotspotQuotaModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .hotspotQuotaModeEnabled) ?? false
        notchHUDEnabled = try c.decodeIfPresent(Bool.self, forKey: .notchHUDEnabled) ?? true
        notchHUDAlwaysCompact = try c.decodeIfPresent(Bool.self, forKey: .notchHUDAlwaysCompact) ?? false
        smartContextProfilesEnabled = try c.decodeIfPresent(Bool.self, forKey: .smartContextProfilesEnabled) ?? true
        manualContextProfileOverride = try c.decodeIfPresent(SmartContextProfileKind.self, forKey: .manualContextProfileOverride) ?? .auto
        peripheralBatteryAlertsEnabled = try c.decodeIfPresent(Bool.self, forKey: .peripheralBatteryAlertsEnabled) ?? true
        peripheralBatteryLowThreshold = try c.decodeIfPresent(Int.self, forKey: .peripheralBatteryLowThreshold) ?? 15
        autoClearClipboardEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoClearClipboardEnabled) ?? true
        autoClearClipboardSecretsOnly = try c.decodeIfPresent(Bool.self, forKey: .autoClearClipboardSecretsOnly) ?? true
        autoClearClipboardMinutes = try c.decodeIfPresent(Int.self, forKey: .autoClearClipboardMinutes) ?? 3
        thermalIncidentThresholdC = try c.decodeIfPresent(Double.self, forKey: .thermalIncidentThresholdC) ?? 80.0
    }

    static let userDefaultsKey = "com.bitcorp.MacPulse.settings"

    static func load() -> MacPulseSettings {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey),
              let decoded = try? JSONDecoder().decode(MacPulseSettings.self, from: data) else {
            return MacPulseSettings()
        }
        return decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.userDefaultsKey)
        }
    }
}

// MARK: - Formatting Helpers

enum ByteFormatting {
    private static let fileFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useGB, .useMB, .useTB]
        f.includesUnit = true
        f.isAdaptive = true
        return f
    }()

    static func format(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 MB" }
        return fileFormatter.string(fromByteCount: bytes)
    }

    static func formatSignedDelta(_ bytes: Int64) -> String {
        if bytes == 0 { return "0 MB" }
        let sign = bytes > 0 ? "+" : "-"
        return "\(sign)\(format(abs(bytes)))"
    }

    static func formatGBCompact(_ bytes: Int64) -> String {
        let gb = Double(max(0, bytes)) / 1_000_000_000.0
        if gb >= 100 {
            return String(format: "%.0f GB", gb)
        }
        return String(format: "%.1f GB", gb)
    }

    static func formatDuration(seconds: Int) -> String {
        let s = max(0, seconds)
        let hrs = s / 3600
        let mins = (s % 3600) / 60
        let secs = s % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }

    static func formatMinutes(_ minutes: Int?) -> String {
        guard let mins = minutes, mins > 0, mins < 6000 else {
            return "Menghitung..."
        }
        let h = mins / 60
        let m = mins % 60
        if h > 0 {
            return "\(h)j \(m)m"
        }
        return "\(m) mnt"
    }

    static func formatWatts(_ watts: Double) -> String {
        if abs(watts) < 0.05 { return "0,0 W" }
        let sign = watts > 0 ? "+" : "-"
        return String(format: "%@%.1f W", sign, abs(watts))
    }

    static func toGB(_ bytes: Int64) -> Double {
        Double(bytes) / 1_000_000_000.0
    }

    static func toMB(_ bytes: Int64) -> Double {
        Double(bytes) / 1_000_000.0
    }

    static func formatBytesPerSec(_ bps: Double) -> String {
        let val = max(0.0, bps)
        if val < 1024.0 {
            return String(format: "%.0f B/s", val)
        } else if val < 1_000_000.0 {
            return String(format: "%.0f KB/s", val / 1000.0)
        } else if val < 1_000_000_000.0 {
            return String(format: "%.1f MB/s", val / 1_000_000.0)
        } else {
            return String(format: "%.2f GB/s", val / 1_000_000_000.0)
        }
    }

    static func formatRelativeAge(_ date: Date?) -> String {
        guard let date else { return "-" }
        let seconds = max(0, Date().timeIntervalSince(date))
        let days = Int(seconds / 86400.0)
        if days == 0 { return "Hari ini" }
        if days == 1 { return "Kemarin" }
        if days < 30 { return "\(days) hari lalu" }
        let months = days / 30
        if months < 12 { return "\(months) bln lalu" }
        return "\(months / 12) thn lalu"
    }
}

// MARK: - Desktop v2.0 Models

enum DesktopNavGroup: String, CaseIterable, Identifiable {
    case monitoring = "Pemantauan"
    case tools = "Alat"
    case system = "Sistem"

    var id: String { rawValue }
}

enum DesktopTab: String, CaseIterable, Identifiable {
    case overview = "Ringkasan"
    case storage = "Storage Explorer"
    case telemetry = "Telemetry & Proses"
    case battery = "Baterai & Daya"
    case cleaner = "Pembersih"
    case developer = "Developer"
    case focus = "Fokus & Awake"
    case startupAgents = "Startup Agents"
    case privacy = "Privasi & Insiden"
    case settings = "Pengaturan"

    var id: String { rawValue }

    var group: DesktopNavGroup {
        switch self {
        case .overview, .storage, .telemetry, .battery:
            return .monitoring
        case .cleaner, .developer, .focus:
            return .tools
        case .startupAgents, .privacy, .settings:
            return .system
        }
    }

    var shortcutDigit: KeyEquivalent {
        switch self {
        case .overview: return "1"
        case .storage: return "2"
        case .telemetry: return "3"
        case .battery: return "4"
        case .cleaner: return "5"
        case .developer: return "6"
        case .focus: return "7"
        case .startupAgents: return "8"
        case .privacy: return "0"
        case .settings: return "9"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "square.grid.2x2.fill"
        case .storage: return "externaldrive.fill.badge.checkmark"
        case .telemetry: return "waveform.path.ecg"
        case .battery: return "battery.75percent"
        case .cleaner: return "archivebox.fill"
        case .developer: return "terminal.fill"
        case .focus: return "cup.and.saucer.fill"
        case .startupAgents: return "gearshape.2.fill"
        case .privacy: return "lock.shield.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

enum ExplorerViewMode: String, CaseIterable, Identifiable {
    case list = "Daftar"
    case treemap = "Treemap"

    var id: String { rawValue }
}

enum CleanerSubTab: String, CaseIterable, Identifiable {
    case smartClean = "Smart Clean"
    case browser = "Browser"
    case photos = "Foto"
    case devCleanup = "Dev Cleanup"
    case uninstaller = "Uninstaller"
    case orphans = "Sisa App"
    case duplicates = "Duplikat"

    var id: String { rawValue }
}

enum DesktopStorageSubTab: String, CaseIterable, Identifiable {
    case explorer = "Peta Folder"
    case largeFiles = "File Besar"
    case devArtifacts = "Radar Proyek"
    case history = "Riwayat"
    case smartHealth = "Kesehatan SSD"

    var id: String { rawValue }
}

enum ProcessSortField: String, CaseIterable, Identifiable {
    case memory = "RAM"
    case cpu = "CPU %"
    case name = "Nama"
    case pid = "PID"

    var id: String { rawValue }
}

enum ProcessFilterScope: String, CaseIterable, Identifiable {
    case all = "Semua"
    case userApps = "Aplikasi"
    case system = "Sistem"

    var id: String { rawValue }
}

struct CPUSnapshot: Codable, Equatable {
    let timestamp: Date
    let totalPercent: Double
    let userPercent: Double
    let systemPercent: Double
    let idlePercent: Double
    let coreCount: Int
    let loadAverage1m: Double
    let loadAverage5m: Double
    let loadAverage15m: Double
}

struct NetworkSnapshot: Codable, Equatable {
    let timestamp: Date
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double
    let totalReceivedBytes: UInt64
    let totalSentBytes: UInt64
}

struct DiskIOSnapshot: Codable, Equatable {
    let timestamp: Date
    let readBytesPerSec: Double
    let writeBytesPerSec: Double
    let totalReadBytes: Int64
    let totalWriteBytes: Int64
}

struct TelemetryPoint: Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let value: Double
    let secondaryValue: Double?

    init(id: UUID = UUID(), timestamp: Date, value: Double, secondaryValue: Double? = nil) {
        self.id = id
        self.timestamp = timestamp
        self.value = value
        self.secondaryValue = secondaryValue
    }
}

struct ExplorerEntry: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let isDirectory: Bool
    let sizeBytes: Int64
    let modifiedAt: Date?
    let isPartialScan: Bool
    let canMoveToTrash: Bool
}

struct LargeFileItem: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let sizeBytes: Int64
    let fileExtension: String
    let modifiedAt: Date?
    let canMoveToTrash: Bool
}

struct DevArtifactItem: Identifiable, Equatable {
    var id: String { path }
    let projectName: String
    let artifactKind: String
    let path: String
    let sizeBytes: Int64
    let modifiedAt: Date?
    let canMoveToTrash: Bool
}

struct ListeningPortItem: Identifiable, Equatable {
    var id: String { "\(pid)-\(port)-\(address)" }
    let pid: Int32
    let processName: String
    let port: Int
    let address: String
    let isCommonDevPort: Bool
}

struct DockerDiskRow: Identifiable, Equatable {
    var id: String { typeName }
    let typeName: String
    let totalCount: String
    let activeCount: String
    let sizeText: String
    let reclaimableText: String
}

struct DockerStatusSnapshot: Equatable {
    let isAvailable: Bool
    let isDaemonRunning: Bool
    let rows: [DockerDiskRow]
    let message: String?
}

struct FocusSessionRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let completedAt: Date
    let label: String
    let durationMinutes: Int
}

struct TrashCandidate: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let sizeBytes: Int64
    let kindLabel: String
}

struct CleanupItem: Identifiable, Equatable {
    var id: String { path }
    let title: String
    let subtitle: String
    let categoryLabel: String
    let path: String
    let sizeBytes: Int64
    let modifiedAt: Date?
    let isStale30Days: Bool
    let isAppBundle: Bool
    let canMoveToTrash: Bool
}

struct InstalledAppInfo: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let bundleIdentifier: String?
    let version: String
    let path: String
    let sizeBytes: Int64
    let relatedItems: [CleanupItem]
}

struct BatchTrashCandidate: Equatable {
    let items: [CleanupItem]

    var totalBytes: Int64 {
        items.reduce(0) { $0 + max(0, $1.sizeBytes) }
    }
}

enum AnomalyKind: String, Equatable {
    case sustainedHighCPU
    case swapSpike
    case heavyMemoryProcess
}

struct SystemAnomaly: Identifiable, Equatable {
    let id: String
    let kind: AnomalyKind
    let title: String
    let detail: String
    let severity: HealthLevel
    let targetTab: DesktopTab
    let actionLabel: String
    let targetPID: Int32?
    let targetProcessName: String?
    let detectedAt: Date
}

struct QuickHealthAuditReport: Equatable {
    let score: Int
    let gradeLabel: String
    let diskScore: Int
    let ramScore: Int
    let batteryScore: Int
    let reclaimableBytes: Int64
    let staleCount: Int
    let orphanCount: Int
    let recommendations: [String]
    let generatedAt: Date
}

enum LaunchAgentScope: String, Equatable {
    case user = "Pengguna"
    case global = "Global"
}

struct LaunchAgentItem: Identifiable, Equatable {
    var id: String { plistPath }
    let label: String
    let programSummary: String
    let plistPath: String
    let scope: LaunchAgentScope
    let isLoaded: Bool
    let isDisabled: Bool
    let runAtLoad: Bool
    let canToggle: Bool
    let isProtected: Bool
}

struct DuplicateFileEntry: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let sizeBytes: Int64
    let modifiedAt: Date?
    let canMoveToTrash: Bool
}

struct DuplicateGroup: Identifiable, Equatable {
    var id: String { sha256 }
    let sha256: String
    let fileSizeBytes: Int64
    let files: [DuplicateFileEntry]

    var reclaimableBytes: Int64 {
        fileSizeBytes * Int64(max(0, files.count - 1))
    }
}

struct FolderSizeRecord: Codable, Equatable {
    let name: String
    let path: String
    let sizeBytes: Int64
}

struct FolderTreeSnapshot: Codable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let totalUsedBytes: Int64
    let freeBytes: Int64
    let folders: [FolderSizeRecord]
}

struct FolderDiffItem: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let beforeBytes: Int64
    let afterBytes: Int64
    let deltaBytes: Int64
}

struct KillPortCandidate: Equatable {
    let pid: Int32
    let processName: String
    let port: Int
    let address: String
}

struct XcodeSimulatorItem: Identifiable, Equatable {
    var id: String { udid }
    let udid: String
    let name: String
    let runtimeName: String
    let state: String
    let isAvailable: Bool
    let dataPath: String
    let sizeBytes: Int64
}

struct XcodeSimulatorsSnapshot: Equatable {
    let isAvailable: Bool
    let simulators: [XcodeSimulatorItem]
    let totalBytes: Int64
    let message: String?
}

struct WiFiHealthSnapshot: Equatable {
    let isConnected: Bool
    let interfaceName: String
    let ssidDisplay: String
    let rssiDbm: Int
    let noiseDbm: Int
    let snrDb: Int
    let transmitRateMbps: Double
    let channelNumber: Int
    let bandLabel: String
    let qualityLabel: String
    let pingLatencyMs: Double?
    let pingTarget: String
    let message: String?
}

struct ProcessNetworkUsageItem: Identifiable, Equatable {
    var id: String { "\(pid)-\(processName)" }
    let pid: Int32
    let processName: String
    let bytesIn: Int64
    let bytesOut: Int64
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double
    let isSuspiciousBackground: Bool

    init(
        pid: Int32,
        processName: String,
        bytesIn: Int64,
        bytesOut: Int64,
        downloadBytesPerSec: Double = 0,
        uploadBytesPerSec: Double = 0,
        isSuspiciousBackground: Bool = false
    ) {
        self.pid = pid
        self.processName = processName
        self.bytesIn = bytesIn
        self.bytesOut = bytesOut
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
        self.isSuspiciousBackground = isSuspiciousBackground
    }

    var totalBytes: Int64 {
        bytesIn + bytesOut
    }

    var totalBytesPerSec: Double {
        downloadBytesPerSec + uploadBytesPerSec
    }
}

enum BrowserKind: String, CaseIterable, Identifiable {
    case safari
    case chrome
    case arc
    case brave
    case firefox
    case edge

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .safari: return "Safari"
        case .chrome: return "Google Chrome"
        case .arc: return "Arc"
        case .brave: return "Brave Browser"
        case .firefox: return "Firefox"
        case .edge: return "Microsoft Edge"
        }
    }

    var bundleIdentifier: String {
        switch self {
        case .safari: return "com.apple.Safari"
        case .chrome: return "com.google.Chrome"
        case .arc: return "company.thebrowser.Browser"
        case .brave: return "com.brave.Browser"
        case .firefox: return "org.mozilla.firefox"
        case .edge: return "com.microsoft.edgemac"
        }
    }

    var systemImage: String {
        switch self {
        case .safari: return "safari.fill"
        default: return "globe"
        }
    }
}

enum BrowserDataCategory: String, CaseIterable, Identifiable {
    case cache = "Cache"
    case cookies = "Cookies"
    case history = "Riwayat"

    var id: String { rawValue }
}

struct BrowserCategoryEntry: Identifiable, Equatable {
    var id: String { "\(browser.rawValue)-\(category.rawValue)" }
    let browser: BrowserKind
    let category: BrowserDataCategory
    let paths: [String]
    let sizeBytes: Int64
    let itemCount: Int
    let requiresFullDiskAccess: Bool
}

struct BrowserCleanProfile: Identifiable, Equatable {
    var id: String { browser.rawValue }
    let browser: BrowserKind
    let isInstalled: Bool
    let isRunning: Bool
    let categories: [BrowserCategoryEntry]

    var totalBytes: Int64 {
        categories.reduce(0) { $0 + max(0, $1.sizeBytes) }
    }
}

enum PhotoIssueKind: String, Equatable {
    case blurry = "Buram"
    case tooDark = "Terlalu Gelap"
    case overexposed = "Terlalu Terang"
}

struct AnalyzedPhotoItem: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let sizeBytes: Int64
    let pixelWidth: Int
    let pixelHeight: Int
    let modifiedAt: Date?
    let dHash: UInt64
    let sharpnessScore: Double
    let meanLuminance: Double
    let issueKind: PhotoIssueKind?
    let canMoveToTrash: Bool
}

struct SimilarPhotoGroup: Identifiable, Equatable {
    let id: String
    let photos: [AnalyzedPhotoItem]

    var reclaimableBytes: Int64 {
        guard photos.count >= 2 else { return 0 }
        return photos.dropFirst().reduce(0) { $0 + max(0, $1.sizeBytes) }
    }
}

enum SystemJunkCategoryKind: String, CaseIterable, Identifiable {
    case logs = "Log & Crash Reports"
    case mailDownloads = "Lampiran Mail"
    case iosBackups = "Backup iOS Lama"
    case brokenLoginItems = "Broken Login Items"
    case oldInstallers = "Installer Lama (>14 Hari)"
    case browserCaches = "Cache Browser"

    var id: String { rawValue }
}

struct SystemJunkGroup: Identifiable, Equatable {
    var id: String { kind.rawValue }
    let kind: SystemJunkCategoryKind
    let summary: String
    let icon: String
    let defaultSelected: Bool
    let items: [CleanupItem]

    var totalBytes: Int64 {
        items.reduce(0) { $0 + max(0, $1.sizeBytes) }
    }
}

// MARK: - v3.0 Models (Timeline, Watchdog, Live Network, Context & Battery Drain)

enum StorageTimelineWindow: Double, CaseIterable, Identifiable {
    case hours24 = 24
    case days3 = 72
    case days7 = 168

    var id: Double { rawValue }

    var label: String {
        switch self {
        case .hours24: return "24 Jam"
        case .days3: return "3 Hari"
        case .days7: return "7 Hari"
        }
    }
}

struct StorageDeltaCulprit: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let startBytes: Int64
    let endBytes: Int64
    let deltaBytes: Int64
    let contributionPercent: Double
    let canMoveToTrash: Bool
}

struct StorageTimelinePoint: Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let usedBytes: Int64
    let freeBytes: Int64
    let stepDeltaBytes: Int64
    let topMoverName: String?
    let topMoverDeltaBytes: Int64
}

struct StorageTimelineReport: Equatable {
    let windowHours: Double
    let netDiskDelta: Int64
    let points: [StorageTimelinePoint]
    let culprits: [StorageDeltaCulprit]
    let baselineTimestamp: Date?
    let latestTimestamp: Date?
}

struct MemoryLeakSuspect: Identifiable, Equatable {
    var id: Int32 { pid }
    let pid: Int32
    let name: String
    let isUserApp: Bool
    let currentBytes: Int64
    let growthBytes: Int64
    let rateMBPerMinute: Double
    let windowMinutes: Double
    let severity: HealthLevel
}

struct FrozenProcessRecord: Identifiable, Codable, Equatable {
    var id: Int32 { pid }
    let pid: Int32
    let name: String
    let memoryBytes: Int64
    let frozenAt: Date
}

enum NetworkRadarSortMode: String, CaseIterable, Identifiable {
    case liveSpeed = "Kecepatan"
    case sessionTotal = "Total Sesi"

    var id: String { rawValue }
}

enum SmartContextProfileKind: String, Codable, CaseIterable, Identifiable {
    case auto = "Otomatis"
    case meeting = "Meeting"
    case coding = "Coding"
    case batterySaver = "Hemat Daya"
    case normal = "Normal"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .auto: return "sparkles"
        case .meeting: return "video.fill"
        case .coding: return "hammer.fill"
        case .batterySaver: return "battery.25"
        case .normal: return "macbook"
        }
    }

    var shortDescription: String {
        switch self {
        case .auto: return "Deteksi profil otomatis berdasarkan aplikasi dan baterai."
        case .meeting: return "Layar tetap nyala & tunda notifikasi ringan selama panggilan."
        case .coding: return "Sistem tetap nyala saat build/container berjalan tanpa cegah layar redup."
        case .batterySaver: return "Keep-Awake dijeda demi hemat daya dan suhu terjaga."
        case .normal: return "Pemantauan standar tanpa pemicu profil khusus."
        }
    }
}

struct SmartContextState: Equatable {
    let activeProfile: SmartContextProfileKind
    let isManualOverride: Bool
    let triggerReason: String
    let recommendedAwakeMode: AwakeMode?
    let suppressNonCriticalAlerts: Bool
}

struct ProcessBatteryDrainItem: Identifiable, Equatable {
    var id: Int32 { pid }
    let pid: Int32
    let name: String
    let isUserApp: Bool
    let cpuPercent: Double
    let memoryBytes: Int64
    let estimatedWatts: Double
    let estimatedMinutesSaved: Int
    let isEstimateOnPluggedIn: Bool
}

// MARK: - v3.1 Live Speed Test Models (Apple networkQuality)

enum SpeedTestMode: String, CaseIterable, Identifiable {
    case parallel = "Paralel"
    case sequential = "Berurutan"

    var id: String { rawValue }
}

struct SpeedTestResult: Codable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let mode: String
    let downloadMbps: Double
    let uploadMbps: Double
    let responsivenessRPM: Int
    let downlinkRPM: Int?
    let uplinkRPM: Int?
    let idleLatencyMs: Double?
    let interfaceName: String
    let dlFlows: Int
    let ulFlows: Int

    var responsivenessHealth: HealthLevel {
        if responsivenessRPM >= 1000 { return .healthy }
        if responsivenessRPM >= 400 { return .warning }
        return .critical
    }

    var responsivenessLabel: String {
        if responsivenessRPM >= 1000 { return "Tinggi (Bebas Lag)" }
        if responsivenessRPM >= 400 { return "Sedang" }
        return "Rendah (Bufferbloat)"
    }

    var diagnosisSummary: String {
        if downloadMbps <= 0 && uploadMbps <= 0 {
            return "Tidak ada throughput terukur. Pastikan MacBook terhubung ke internet."
        }
        if responsivenessRPM >= 1000 {
            return String(format: "Koneksi sangat responsif (%d RPM). Unduh %.1f Mbps dan unggah %.1f Mbps siap untuk panggilan video dan transfer cepat.", responsivenessRPM, downloadMbps, uploadMbps)
        } else if responsivenessRPM >= 400 {
            return String(format: "Kecepatan cukup baik (%.1f/%.1f Mbps), namun responsivitas sedang (%d RPM) bisa sedikit terasa saat beban penuh.", downloadMbps, uploadMbps, responsivenessRPM)
        } else {
            return String(format: "Terdeteksi bufferbloat (%d RPM) saat koneksi penuh (%.1f/%.1f Mbps). Tutup/bekukan aplikasi pengunggah latar agar meeting tidak lag.", responsivenessRPM, downloadMbps, uploadMbps)
        }
    }
}

// MARK: - v5.0 SSD S.M.A.R.T., Hardware Sensors, Network Doctor & Update Models

struct SSDHealthSnapshot: Codable, Equatable {
    let isAvailable: Bool
    let isDetailedNVMe: Bool
    let modelName: String
    let smartStatusLabel: String
    let percentageUsed: Int
    let healthRemainingPercent: Int
    let availableSparePercent: Int
    let temperatureCelsius: Double?
    let dataUnitsReadBytes: Int64
    let dataUnitsWrittenBytes: Int64
    let powerOnHours: Int64
    let powerCycles: Int64
    let unsafeShutdowns: Int64
    let mediaErrors: Int64
    let criticalWarning: UInt8
    let sourceNote: String

    var tbwTerabytes: Double {
        Double(max(0, dataUnitsWrittenBytes)) / 1_000_000_000_000.0
    }

    var totalReadTerabytes: Double {
        Double(max(0, dataUnitsReadBytes)) / 1_000_000_000_000.0
    }

    var healthLevel: HealthLevel {
        if !isAvailable { return .healthy }
        if criticalWarning != 0 || mediaErrors > 0 || smartStatusLabel == "Bermasalah" || healthRemainingPercent < 30 {
            return .critical
        }
        if healthRemainingPercent < 70 || availableSparePercent < 30 || (temperatureCelsius ?? 0) >= 65.0 {
            return .warning
        }
        return .healthy
    }
}

struct SensorReadingItem: Identifiable, Equatable {
    let id: String
    let name: String
    let categoryLabel: String
    let celsius: Double
}

struct FanReadingItem: Identifiable, Equatable {
    let id: String
    let index: Int
    let currentRPM: Double
    let minRPM: Double
    let maxRPM: Double

    var speedPercent: Double {
        let span = max(1.0, maxRPM - minRPM)
        if currentRPM <= minRPM { return 0.0 }
        return min(100.0, max(0.0, ((currentRPM - minRPM) / span) * 100.0))
    }
}

struct HardwareSensorsSnapshot: Equatable {
    let timestamp: Date
    let isAvailable: Bool
    let cpuCelsius: Double?
    let gpuCelsius: Double?
    let ssdCelsius: Double?
    let batteryCelsius: Double?
    let peakCelsius: Double?
    let fans: [FanReadingItem]
    let isFanless: Bool
    let allReadings: [SensorReadingItem]
    let sourceNote: String
}

struct DNSBenchmarkItem: Identifiable, Equatable {
    let id: String
    let name: String
    let serverIP: String?
    let latencyMs: Double?
    let isCurrentSystem: Bool
    let isFastest: Bool
}

struct NetworkDoctorReport: Equatable {
    let timestamp: Date
    let gatewayIP: String?
    let gatewayPingMs: Double?
    let internetPingMs: Double?
    let currentDNSServers: [String]
    let dnsBenchmarks: [DNSBenchmarkItem]
    let diagnosisTitle: String
    let diagnosisDetail: String
    let diagnosisLevel: HealthLevel
}

struct UpdateCheckResult: Equatable {
    let checkedAt: Date
    let currentVersion: String
    let latestVersion: String?
    let hasUpdate: Bool
    let releaseURL: String?
    let releaseNotes: String?
    let statusMessage: String
}

// MARK: - v6.0 Peripheral, Snapshot, Benchmark, Port, Privacy, Incident & Widget Models

struct APFSLocalSnapshotItem: Identifiable, Equatable {
    let id: String
    let name: String
    let dateTag: String?
    let kindLabel: String
    let canDelete: Bool
}

struct StaleInstallerItem: Identifiable, Equatable {
    let id: String
    let name: String
    let path: String
    let fileExtension: String
    let sizeBytes: Int64
    let modifiedAt: Date
    let ageDays: Int
    let canMoveToTrash: Bool
}

struct DiskBenchmarkResult: Codable, Equatable {
    let timestamp: Date
    let sampleSizeMB: Int
    let writeMBps: Double
    let readMBps: Double
    let freeDiskPercentAtTest: Double
    let gradeLabel: String
    let advisoryNote: String
}

struct ConnectedPortDevice: Identifiable, Equatable {
    let id: String
    let name: String
    let busType: String
    let speedLabel: String
    let vendorName: String
    let currentLabel: String?
}

struct HardwarePortsSnapshot: Equatable {
    let timestamp: Date
    let devices: [ConnectedPortDevice]
    let sourceNote: String
}

struct PrivacyLiveStatus: Equatable {
    let timestamp: Date
    let isMicrophoneActive: Bool
    let isCameraActive: Bool
    let activeMediaApps: [String]
    let clipboardCountdownSeconds: Int?
    let clipboardHasSensitivePattern: Bool
    let clipboardAutoClearedCount: Int
}

enum SystemIncidentKind: String, Codable, CaseIterable, Identifiable {
    case thermal = "Panas"
    case swap = "Swap"
    case crash = "Crash"

    var id: String { rawValue }
}

enum IncidentFilterKind: String, CaseIterable, Identifiable {
    case all = "Semua"
    case thermal = "Panas"
    case swap = "Swap"
    case crash = "Crash"

    var id: String { rawValue }
}

struct SystemIncidentItem: Identifiable, Codable, Equatable {
    let id: String
    let timestamp: Date
    let kind: SystemIncidentKind
    let title: String
    let detail: String
    let metricLabel: String
    let culprits: [String]
    let logPath: String?
}

struct MacPulseWidgetPayload: Codable, Equatable {
    let updatedAt: Date
    let healthScore: Int
    let healthLabel: String
    let healthLevelRaw: String
    let ssdFreeText: String
    let ssdUsedPercent: Double
    let ramUsedPercent: Double
    let cpuPercent: Double
    let tempCelsius: Double?
    let batteryPercent: Int?
    let batteryCharging: Bool
    let isAwakeActive: Bool
}
