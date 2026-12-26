import Foundation
import UserNotifications

enum NotificationCategory: String {
    case storage = "macpulse-storage"
    case memory = "macpulse-memory"
    case batteryHigh = "macpulse-battery-high"
    case batteryLow = "macpulse-battery-low"
    case anomalyCPU = "macpulse-anomaly-cpu"
    case anomalySwap = "macpulse-anomaly-swap"
    case anomalyRAM = "macpulse-anomaly-ram"
    case memoryLeak = "macpulse-memory-leak"
    case focus = "macpulse-focus"
    case awakeSafety = "macpulse-awake-safety"
    case maintenance = "macpulse-maintenance"
    case peripheralBattery = "macpulse-peripheral-battery"
    case test = "macpulse-test"
}

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let maintenanceCategoryID = "MACPULSE_MAINTENANCE"
    static let actionOpenSmartClean = "OPEN_SMART_CLEAN"
    static let actionOpenStorage = "OPEN_STORAGE"

    private static let cooldownDefaultsKey = "com.bitcorp.MacPulse.notifCooldowns"
    private static let globalKey = "__global__"
    private static let storageKey = "storage"
    private static let memoryKey = "memory"

    var onNotificationAction: ((String) -> Void)?

    private let persistCooldowns: Bool
    private let deliveryHandler: ((NotificationCategory, String, String, Bool) -> Void)?

    private var lastGlobalNotifiedAt: Date?
    private var lastKeyNotifiedAt: [String: Date] = [:]
    private var elevatedMemorySince: Date?

    private var lastStorageNotifiedAt: Date?
    private var lastStorageLevel: HealthLevel?
    private var lastStoragePercent: Double?
    private var previousDiskUsedBytes: Int64?

    private var lastMemoryNotifiedAt: Date?
    private var lastMemoryLevel: HealthLevel?

    private var hasSentHighBatteryAlert: Bool = false
    private var hasSentLowBatteryAlert: Bool = false

    private var hasBundleIdentifier: Bool {
        Bundle.main.bundleIdentifier != nil
    }

    init(
        persistCooldowns: Bool = true,
        deliveryHandler: ((NotificationCategory, String, String, Bool) -> Void)? = nil
    ) {
        self.persistCooldowns = persistCooldowns
        self.deliveryHandler = deliveryHandler
        super.init()
        if persistCooldowns {
            loadCooldowns()
        }
    }

    static func normalizeProcessKey(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return "unknown" }
        if let parenRange = trimmed.range(of: " (") {
            let prefix = String(trimmed[..<parenRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefix.isEmpty {
                return prefix
            }
        }
        return trimmed
    }

    func configure() {
        guard hasBundleIdentifier else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let openClean = UNNotificationAction(
            identifier: Self.actionOpenSmartClean,
            title: "Buka Smart Clean",
            options: [.foreground]
        )
        let openStorage = UNNotificationAction(
            identifier: Self.actionOpenStorage,
            title: "Cek Storage",
            options: [.foreground]
        )
        let maintenanceCat = UNNotificationCategory(
            identifier: Self.maintenanceCategoryID,
            actions: [openClean, openStorage],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([maintenanceCat])
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let catID = response.notification.request.content.categoryIdentifier
        let actID = response.actionIdentifier
        let resolved: String?
        if actID == Self.actionOpenSmartClean || actID == Self.actionOpenStorage {
            resolved = actID
        } else if actID == UNNotificationDefaultActionIdentifier && catID == Self.maintenanceCategoryID {
            resolved = Self.actionOpenSmartClean
        } else {
            resolved = nil
        }

        if let resolved {
            DispatchQueue.main.async { [weak self] in
                self?.onNotificationAction?(resolved)
            }
        }
        completionHandler()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let opts: UNNotificationPresentationOptions = notification.request.content.sound != nil
            ? [.banner, .sound]
            : [.banner]
        completionHandler(opts)
    }

    // MARK: - Central Cooldown & Sound Policies

    private func canSendSystemAlert(
        key: String,
        cooldown: TimeInterval,
        isCritical: Bool,
        suppressNonCritical: Bool,
        settings: MacPulseSettings,
        now: Date
    ) -> Bool {
        guard settings.notificationsEnabled else { return false }
        if suppressNonCritical && !isCritical { return false }
        if settings.notificationDensity == .criticalOnly && !isCritical { return false }

        if let lastKey = lastKeyNotifiedAt[key], now.timeIntervalSince(lastKey) < cooldown {
            return false
        }

        if let lastGlobal = lastGlobalNotifiedAt {
            let requiredGlobalGap = isCritical
                ? min(180.0, settings.notificationDensity.globalMinGapSeconds)
                : settings.notificationDensity.globalMinGapSeconds
            if now.timeIntervalSince(lastGlobal) < requiredGlobalGap {
                return false
            }
        }

        return true
    }

    private func shouldPlaySound(isCritical: Bool, settings: MacPulseSettings) -> Bool {
        isCritical || !settings.notificationSoundCriticalOnly
    }

    private func recordSent(key: String, now: Date) {
        lastKeyNotifiedAt[key] = now
        lastGlobalNotifiedAt = now
        if persistCooldowns {
            saveCooldowns(now: now)
        }
    }

    private func loadCooldowns() {
        guard let data = UserDefaults.standard.data(forKey: Self.cooldownDefaultsKey),
              let raw = try? JSONDecoder().decode([String: TimeInterval].self, from: data) else {
            return
        }
        let cutoff = Date().addingTimeInterval(-24 * 3600)
        for (key, epoch) in raw {
            let date = Date(timeIntervalSince1970: epoch)
            guard date >= cutoff else { continue }
            if key == Self.globalKey {
                lastGlobalNotifiedAt = date
            } else {
                lastKeyNotifiedAt[key] = date
                if key == Self.storageKey {
                    lastStorageNotifiedAt = date
                } else if key == Self.memoryKey {
                    lastMemoryNotifiedAt = date
                }
            }
        }
    }

    private func saveCooldowns(now: Date) {
        let cutoff = now.addingTimeInterval(-24 * 3600)
        var payload: [String: TimeInterval] = [:]
        if let global = lastGlobalNotifiedAt, global >= cutoff {
            payload[Self.globalKey] = global.timeIntervalSince1970
        }
        if let storage = lastStorageNotifiedAt, storage >= cutoff {
            payload[Self.storageKey] = storage.timeIntervalSince1970
        }
        if let memory = lastMemoryNotifiedAt, memory >= cutoff {
            payload[Self.memoryKey] = memory.timeIntervalSince1970
        }
        for (key, date) in lastKeyNotifiedAt where date >= cutoff {
            payload[key] = date.timeIntervalSince1970
        }
        if let data = try? JSONEncoder().encode(payload) {
            UserDefaults.standard.set(data, forKey: Self.cooldownDefaultsKey)
        }
    }

    // MARK: - Storage Alerts

    func evaluateStorage(
        snapshot: DiskSnapshot,
        folders: [FolderItem],
        settings: MacPulseSettings,
        suppressNonCritical: Bool = false,
        now: Date = Date()
    ) {
        let spikeBytes: Int64 = previousDiskUsedBytes != nil
            ? (snapshot.usedBytes - previousDiskUsedBytes!)
            : 0
        previousDiskUsedBytes = snapshot.usedBytes

        guard settings.notificationsEnabled && settings.storageNotificationsEnabled else { return }

        let level = snapshot.healthLevel(settings: settings)
        let isSpike = spikeBytes >= 2_500_000_000
        let exceedsThreshold = snapshot.usedPercent >= settings.storageWarningPercent

        guard exceedsThreshold || isSpike else {
            if level == .healthy { lastStorageLevel = nil }
            return
        }

        let isCritical = (level == .critical)
        let escalated = (lastStorageLevel == .warning && level == .critical)
        let jumpedFourPercent = (snapshot.usedPercent - (lastStoragePercent ?? snapshot.usedPercent)) >= 4.0

        var effectiveCooldown = settings.notificationDensity.storageCooldownSeconds
        if escalated || isSpike {
            effectiveCooldown = min(effectiveCooldown, 15 * 60)
        } else if jumpedFourPercent {
            effectiveCooldown = min(effectiveCooldown, 30 * 60)
        }

        guard canSendSystemAlert(
            key: Self.storageKey,
            cooldown: effectiveCooldown,
            isCritical: isCritical,
            suppressNonCritical: suppressNonCritical,
            settings: settings,
            now: now
        ) else {
            return
        }

        lastStorageNotifiedAt = now
        lastStorageLevel = level
        lastStoragePercent = snapshot.usedPercent
        recordSent(key: Self.storageKey, now: now)

        let pct = String(format: "%.0f%%", snapshot.usedPercent)
        let freeText = ByteFormatting.format(snapshot.rawFreeBytes)

        let title: String
        if isSpike && !exceedsThreshold {
            title = "Lonjakan SSD (+\(ByteFormatting.format(spikeBytes)))"
        } else if isCritical {
            title = "SSD MacBook Hampir Penuh (\(pct))"
        } else {
            title = "Penyimpanan SSD Tinggi (\(pct))"
        }

        let culprit = folders
            .filter { $0.deltaBytes > 50_000_000 }
            .max(by: { $0.deltaBytes < $1.deltaBytes })
            ?? folders.first

        var body = "Sisa ruang nyata tinggal \(freeText)."
        if let culprit {
            if culprit.deltaBytes > 50_000_000 {
                body += " Membesar: \(culprit.name) (\(ByteFormatting.formatSignedDelta(culprit.deltaBytes)))."
            } else {
                body += " Terbesar: \(culprit.name) (\(ByteFormatting.format(culprit.sizeBytes)))."
            }
        }

        sendNotification(
            title: title,
            body: body,
            category: .storage,
            playSound: shouldPlaySound(isCritical: isCritical, settings: settings)
        )
    }

    // MARK: - Memory & Swap Alerts

    func evaluateMemory(
        snapshot: MemorySnapshot,
        topProcesses: [ProcessMemoryItem],
        settings: MacPulseSettings,
        suppressNonCritical: Bool = false,
        now: Date = Date()
    ) {
        guard settings.notificationsEnabled && settings.memoryNotificationsEnabled else { return }

        let swapWarningBytes = Int64(settings.swapWarningGB * 1_000_000_000.0)
        let isSwapHigh = snapshot.swapUsedBytes >= swapWarningBytes
        let isPressureElevated = (snapshot.pressure != .normal)

        guard isSwapHigh || isPressureElevated else {
            elevatedMemorySince = nil
            lastMemoryLevel = nil
            return
        }

        let level = snapshot.healthLevel(settings: settings)
        let isCritical = (level == .critical)
        let since = elevatedMemorySince ?? now
        elevatedMemorySince = since
        if !isCritical && now.timeIntervalSince(since) < 45.0 {
            return
        }

        let escalated = (lastMemoryLevel == .warning && level == .critical)
        var effectiveCooldown = settings.notificationDensity.memoryCooldownSeconds
        if escalated {
            effectiveCooldown = min(effectiveCooldown, 15 * 60)
        }

        guard canSendSystemAlert(
            key: Self.memoryKey,
            cooldown: effectiveCooldown,
            isCritical: isCritical,
            suppressNonCritical: suppressNonCritical,
            settings: settings,
            now: now
        ) else {
            return
        }

        lastMemoryNotifiedAt = now
        lastMemoryLevel = level
        recordSent(key: Self.memoryKey, now: now)

        let title = isCritical
            ? "Memori & Swap Kritis (\(snapshot.pressure.label))"
            : "Penggunaan RAM / Swap Tinggi"

        var body = "RAM terpakai \(String(format: "%.0f%%", snapshot.usedPercent)), Swap SSD \(ByteFormatting.format(snapshot.swapUsedBytes))."
        if let top = topProcesses.first {
            body += " Terbesar: \(top.name) (\(ByteFormatting.format(top.memoryBytes)))."
        }
        sendNotification(
            title: title,
            body: body,
            category: .memory,
            playSound: shouldPlaySound(isCritical: isCritical, settings: settings)
        )
    }

    // MARK: - Battery Alerts

    func evaluateBattery(
        snapshot: BatterySnapshot,
        settings: MacPulseSettings,
        suppressNonCritical: Bool = false,
        now: Date = Date()
    ) {
        guard settings.notificationsEnabled, snapshot.isAvailable else { return }

        if settings.batteryHighAlertEnabled && snapshot.isPluggedIn && snapshot.chargePercent >= settings.batteryHighThreshold {
            if !hasSentHighBatteryAlert && !suppressNonCritical && settings.notificationDensity != .criticalOnly {
                hasSentHighBatteryAlert = true
                recordSent(key: NotificationCategory.batteryHigh.rawValue, now: now)
                sendNotification(
                    title: "Baterai Mencapai \(snapshot.chargePercent)%",
                    body: "Anda bisa mencabut charger sekarang untuk menjaga kesehatan baterai MacBook.",
                    category: .batteryHigh,
                    playSound: shouldPlaySound(isCritical: false, settings: settings)
                )
            }
        } else if !snapshot.isPluggedIn || snapshot.chargePercent <= (settings.batteryHighThreshold - 5) {
            hasSentHighBatteryAlert = false
        }

        if settings.batteryLowAlertEnabled && !snapshot.isPluggedIn && snapshot.chargePercent <= settings.batteryLowThreshold {
            if !hasSentLowBatteryAlert {
                hasSentLowBatteryAlert = true
                recordSent(key: NotificationCategory.batteryLow.rawValue, now: now)
                sendNotification(
                    title: "Baterai Rendah (\(snapshot.chargePercent)%)",
                    body: "Segera hubungkan charger agar pekerjaan Anda tidak terganggu.",
                    category: .batteryLow,
                    playSound: true
                )
            }
        } else if snapshot.isPluggedIn || snapshot.chargePercent >= (settings.batteryLowThreshold + 5) {
            hasSentLowBatteryAlert = false
        }
    }

    @discardableResult
    func notifyAnomalyIfAllowed(
        dedupeKey: String,
        category: NotificationCategory,
        title: String,
        body: String,
        isCritical: Bool,
        suppressNonCritical: Bool,
        settings: MacPulseSettings,
        now: Date = Date()
    ) -> Bool {
        guard canSendSystemAlert(
            key: dedupeKey,
            cooldown: settings.notificationDensity.anomalyCooldownSeconds,
            isCritical: isCritical,
            suppressNonCritical: suppressNonCritical,
            settings: settings,
            now: now
        ) else {
            return false
        }

        recordSent(key: dedupeKey, now: now)
        sendNotification(
            title: title,
            body: body,
            category: category,
            playSound: shouldPlaySound(isCritical: isCritical, settings: settings)
        )
        return true
    }

    @discardableResult
    func evaluatePeripheralBatteries(
        devices: [BluetoothPeripheralBattery],
        settings: MacPulseSettings,
        suppressNonCritical: Bool = false,
        now: Date = Date()
    ) -> Bool {
        guard settings.notificationsEnabled && settings.peripheralBatteryAlertsEnabled else { return false }
        guard let lowDevice = devices.first(where: { $0.isLow(threshold: settings.peripheralBatteryLowThreshold) }),
              let pct = lowDevice.lowestPercent else {
            return false
        }

        let key = "peripheral-\(Self.normalizeProcessKey(lowDevice.name))"
        let cooldown: TimeInterval = 4 * 3600
        guard canSendSystemAlert(
            key: key,
            cooldown: cooldown,
            isCritical: false,
            suppressNonCritical: suppressNonCritical,
            settings: settings,
            now: now
        ) else {
            return false
        }

        recordSent(key: key, now: now)
        sendNotification(
            title: "Baterai Periferal Rendah: \(lowDevice.name)",
            body: "Sisa baterai tinggal \(pct)%. Segera isi daya agar koneksi tidak terputus.",
            category: .peripheralBattery,
            playSound: shouldPlaySound(isCritical: false, settings: settings)
        )
        return true
    }

    @discardableResult
    func evaluateMaintenanceDigest(
        reclaimableBytes: Int64,
        trashBytes: Int64,
        settings: MacPulseSettings,
        suppressNonCritical: Bool = false,
        now: Date = Date()
    ) -> Bool {
        guard settings.notificationsEnabled && settings.maintenanceDigestEnabled else { return false }
        let total = max(0, reclaimableBytes) + max(0, trashBytes)
        let threshold = Int64(max(1.0, settings.maintenanceDigestThresholdGB) * 1_000_000_000.0)
        guard total >= threshold else { return false }

        let weeklyCooldown: TimeInterval = 7 * 24 * 3600
        guard canSendSystemAlert(
            key: NotificationCategory.maintenance.rawValue,
            cooldown: weeklyCooldown,
            isCritical: false,
            suppressNonCritical: suppressNonCritical,
            settings: settings,
            now: now
        ) else {
            return false
        }

        recordSent(key: NotificationCategory.maintenance.rawValue, now: now)
        let detail = trashBytes > 250_000_000
            ? "\(ByteFormatting.format(reclaimableBytes)) sampah aman + \(ByteFormatting.format(trashBytes)) di Trash siap dirapikan."
            : "Sekitar \(ByteFormatting.format(reclaimableBytes)) ruang aman siap dibersihkan di Smart Clean."
        sendNotification(
            title: "Ringkasan Pemeliharaan MacPulse",
            body: detail,
            category: .maintenance,
            playSound: false,
            categoryIdentifier: Self.maintenanceCategoryID
        )
        return true
    }

    func notifyFocusCompleted(label: String) {
        sendNotification(
            title: "Timer Fokus Selesai: \(label)",
            body: "Sesi selesai. Ambil jeda sejenak atau mulai sesi berikutnya.",
            category: .focus,
            playSound: true
        )
    }

    func notifyAwakeAutoStopped(batteryPercent: Int) {
        sendNotification(
            title: "Keep-Awake Dihentikan Otomatis",
            body: "Baterai MacBook mencapai \(batteryPercent)% (tidak dicas), sehingga mode tetap nyala dimatikan demi menghemat daya.",
            category: .awakeSafety,
            playSound: true
        )
    }

    func sendTestNotification() {
        sendNotification(
            title: "Tes Notifikasi MacPulse",
            body: "Notifikasi SSD, RAM, Baterai, dan Fokus aktif dan berfungsi normal.",
            category: .test,
            playSound: true
        )
    }

    func notifyAnomaly(title: String, body: String, category: NotificationCategory = .anomalyRAM, playSound: Bool = false) {
        sendNotification(title: title, body: body, category: category, playSound: playSound)
    }

    func checkNotificationAuthorizationStatus(completion: @escaping (String) -> Void) {
        guard hasBundleIdentifier else {
            DispatchQueue.main.async {
                completion("Mode CLI / Preview")
            }
            return
        }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let label: String
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                label = "Diizinkan"
            case .denied:
                label = "Ditolak"
            case .notDetermined:
                label = "Belum Diminta"
            @unknown default:
                label = "Tidak Diketahui"
            }
            DispatchQueue.main.async {
                completion(label)
            }
        }
    }

    func sendNotification(
        title: String,
        body: String,
        category: NotificationCategory = .test,
        playSound: Bool = true,
        categoryIdentifier: String? = nil
    ) {
        if let deliveryHandler {
            deliveryHandler(category, title, body, playSound)
            return
        }

        if hasBundleIdentifier {
            let center = UNUserNotificationCenter.current()
            center.getNotificationSettings { [weak self] notifSettings in
                switch notifSettings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    let content = UNMutableNotificationContent()
                    content.title = title
                    content.body = body
                    content.sound = playSound ? .default : nil
                    if let categoryIdentifier {
                        content.categoryIdentifier = categoryIdentifier
                    }

                    let request = UNNotificationRequest(
                        identifier: category.rawValue,
                        content: content,
                        trigger: nil
                    )
                    center.add(request) { error in
                        if error != nil {
                            self?.sendAppleScriptFallback(title: title, body: body, playSound: playSound)
                        }
                    }
                default:
                    self?.sendAppleScriptFallback(title: title, body: body, playSound: playSound)
                }
            }
        } else {
            sendAppleScriptFallback(title: title, body: body, playSound: playSound)
        }
    }

    private func sendAppleScriptFallback(title: String, body: String, playSound: Bool) {
        let escapedTitle = title
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let escapedBody = body
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let soundClause = playSound ? " sound name \"default\"" : ""
        let script = "display notification \"\(escapedBody)\" with title \"\(escapedTitle)\"\(soundClause)"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }
}
