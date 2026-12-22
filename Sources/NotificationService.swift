import Foundation
import UserNotifications

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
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

    func configure() {
        guard hasBundleIdentifier else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    // MARK: - Storage Alerts

    func evaluateStorage(
        snapshot: DiskSnapshot,
        folders: [FolderItem],
        settings: MacPulseSettings
    ) {
        let spikeBytes: Int64 = previousDiskUsedBytes != nil
            ? (snapshot.usedBytes - previousDiskUsedBytes!)
            : 0
        previousDiskUsedBytes = snapshot.usedBytes

        guard settings.notificationsEnabled else { return }

        let level = snapshot.healthLevel(settings: settings)
        let isSpike = spikeBytes >= 1_000_000_000
        let exceedsThreshold = snapshot.usedPercent >= settings.storageWarningPercent

        guard exceedsThreshold || isSpike else {
            if level == .healthy { lastStorageLevel = nil }
            return
        }

        let cooldown: TimeInterval = 30 * 60
        var shouldNotify = false
        if let lastTime = lastStorageNotifiedAt {
            let elapsed = Date().timeIntervalSince(lastTime)
            let escalated = (lastStorageLevel == .warning && level == .critical)
            let jumpedTwoPercent = (snapshot.usedPercent - (lastStoragePercent ?? snapshot.usedPercent)) >= 2.0
            if elapsed >= cooldown || escalated || jumpedTwoPercent || isSpike {
                shouldNotify = true
            }
        } else {
            shouldNotify = true
        }

        guard shouldNotify else { return }

        lastStorageNotifiedAt = Date()
        lastStorageLevel = level
        lastStoragePercent = snapshot.usedPercent

        let pct = String(format: "%.0f%%", snapshot.usedPercent)
        let freeText = ByteFormatting.format(snapshot.rawFreeBytes)

        let title: String
        if isSpike && !exceedsThreshold {
            title = "Lonjakan SSD (+\(ByteFormatting.format(spikeBytes)))"
        } else if level == .critical {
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

        sendNotification(title: title, body: body)
    }

    // MARK: - Memory & Swap Alerts

    func evaluateMemory(
        snapshot: MemorySnapshot,
        topProcesses: [ProcessMemoryItem],
        settings: MacPulseSettings
    ) {
        guard settings.notificationsEnabled else { return }

        let swapWarningBytes = Int64(settings.swapWarningGB * 1_000_000_000.0)
        let isSwapHigh = snapshot.swapUsedBytes >= swapWarningBytes
        let isPressureElevated = (snapshot.pressure != .normal)

        guard isSwapHigh || isPressureElevated else {
            lastMemoryLevel = nil
            return
        }

        let level = snapshot.healthLevel(settings: settings)
        let cooldown: TimeInterval = 20 * 60
        var shouldNotify = false

        if let lastTime = lastMemoryNotifiedAt {
            let elapsed = Date().timeIntervalSince(lastTime)
            let escalated = (lastMemoryLevel == .warning && level == .critical)
            if elapsed >= cooldown || escalated {
                shouldNotify = true
            }
        } else {
            shouldNotify = true
        }

        guard shouldNotify else { return }

        lastMemoryNotifiedAt = Date()
        lastMemoryLevel = level

        let title = level == .critical
            ? "Memori & Swap Kritis (\(snapshot.pressure.label))"
            : "Penggunaan RAM / Swap Tinggi"

        var body = "RAM terpakai \(String(format: "%.0f%%", snapshot.usedPercent)), Swap SSD \(ByteFormatting.format(snapshot.swapUsedBytes))."
        if let top = topProcesses.first {
            body += " Terbesar: \(top.name) (\(ByteFormatting.format(top.memoryBytes)))."
        }
        sendNotification(title: title, body: body)
    }

    // MARK: - Battery Alerts

    func evaluateBattery(snapshot: BatterySnapshot, settings: MacPulseSettings) {
        guard settings.notificationsEnabled, snapshot.isAvailable else { return }

        if settings.batteryHighAlertEnabled && snapshot.isPluggedIn && snapshot.chargePercent >= settings.batteryHighThreshold {
            if !hasSentHighBatteryAlert {
                hasSentHighBatteryAlert = true
                sendNotification(
                    title: "Baterai Mencapai \(snapshot.chargePercent)%",
                    body: "Anda bisa mencabut charger sekarang untuk menjaga kesehatan baterai MacBook."
                )
            }
        } else if !snapshot.isPluggedIn || snapshot.chargePercent <= (settings.batteryHighThreshold - 5) {
            hasSentHighBatteryAlert = false
        }

        if settings.batteryLowAlertEnabled && !snapshot.isPluggedIn && snapshot.chargePercent <= settings.batteryLowThreshold {
            if !hasSentLowBatteryAlert {
                hasSentLowBatteryAlert = true
                sendNotification(
                    title: "Baterai Rendah (\(snapshot.chargePercent)%)",
                    body: "Segera hubungkan charger agar pekerjaan Anda tidak terganggu."
                )
            }
        } else if snapshot.isPluggedIn || snapshot.chargePercent >= (settings.batteryLowThreshold + 5) {
            hasSentLowBatteryAlert = false
        }
    }

    func notifyFocusCompleted(label: String) {
        sendNotification(
            title: "Timer Fokus Selesai: \(label)",
            body: "Sesi selesai. Ambil jeda sejenak atau mulai sesi berikutnya."
        )
    }

    func notifyAwakeAutoStopped(batteryPercent: Int) {
        sendNotification(
            title: "Keep-Awake Dihentikan Otomatis",
            body: "Baterai MacBook mencapai \(batteryPercent)% (tidak dicas), sehingga mode tetap nyala dimatikan demi menghemat daya."
        )
    }

    func sendTestNotification() {
        sendNotification(
            title: "Tes Notifikasi MacPulse",
            body: "Notifikasi SSD, RAM, Baterai, dan Fokus aktif dan berfungsi normal."
        )
    }

    func notifyAnomaly(title: String, body: String) {
        sendNotification(title: title, body: body)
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

    func sendNotification(title: String, body: String) {
        if hasBundleIdentifier {
            let center = UNUserNotificationCenter.current()
            center.getNotificationSettings { [weak self] notifSettings in
                switch notifSettings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    let content = UNMutableNotificationContent()
                    content.title = title
                    content.body = body
                    content.sound = .default

                    let request = UNNotificationRequest(
                        identifier: "macpulse-\(UUID().uuidString)",
                        content: content,
                        trigger: nil
                    )
                    center.add(request) { error in
                        if error != nil {
                            self?.sendAppleScriptFallback(title: title, body: body)
                        }
                    }
                default:
                    self?.sendAppleScriptFallback(title: title, body: body)
                }
            }
        } else {
            sendAppleScriptFallback(title: title, body: body)
        }
    }

    private func sendAppleScriptFallback(title: String, body: String) {
        let escapedTitle = title
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let escapedBody = body
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let script = "display notification \"\(escapedBody)\" with title \"\(escapedTitle)\""
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }
}
