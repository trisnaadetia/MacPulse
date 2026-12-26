import Foundation

enum DeepLinkAction: Equatable {
    case openOverview
    case openSmartClean
    case openStorage
    case openSSDHealth
    case openTelemetry
    case openBattery
    case startAwake(minutes: Int?)
    case stopAwake
    case startFocus(minutes: Int, label: String)
    case stopFocus
    case freezeIdle
    case runSpeedTest
    case runNetworkDoctor
    case exportReport
    case checkUpdates
    case openPrivacy
    case runDiskBenchmark
    case clearClipboard
}

enum DeepLinkRouter {
    static let scheme = "macpulse"

    static let sampleLinks: [(title: String, subtitle: String, url: String)] = [
        ("Keep-Awake 1 Jam", "Aktifkan mode tetap nyala selama 60 menit", "macpulse://awake?minutes=60"),
        ("Mulai Timer Fokus", "Sesi fokus 25 menit + Keep-Awake", "macpulse://focus?minutes=25&label=Kerja"),
        ("Buka Smart Clean", "Pindai sampah aman & log sistem", "macpulse://smart-clean"),
        ("Bekukan App Idle", "Hentikan sementara proses latar berat", "macpulse://freeze-idle"),
        ("Network Doctor", "Diagnosis Wi-Fi, Gateway & benchmark DNS", "macpulse://network-doctor"),
        ("Ekspor Laporan Mac", "Simpan snapshot kesehatan ke Markdown", "macpulse://export-report"),
        ("Privasi & Insiden", "Cek kamera, mikrofon & riwayat insiden", "macpulse://privacy"),
        ("Benchmark SSD", "Ukur kecepatan baca/tulis NVMe", "macpulse://disk-benchmark"),
        ("Kosongkan Clipboard", "Hapus isi clipboard sensitif seketika", "macpulse://clear-clipboard")
    ]

    static func parse(_ url: URL) -> DeepLinkAction? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }

        let host = (comps.host ?? "").lowercased()
        let pathPart = comps.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let route = host.isEmpty ? pathPart : host

        let queryValue: (String) -> String? = { name in
            comps.queryItems?.first(where: { $0.name.lowercased() == name.lowercased() })?.value
        }

        switch route {
        case "overview", "ringkasan", "dashboard", "":
            return .openOverview
        case "smart-clean", "smartclean", "clean":
            return .openSmartClean
        case "storage":
            return .openStorage
        case "ssd-health", "ssd", "smart":
            return .openSSDHealth
        case "telemetry", "ram", "cpu":
            return .openTelemetry
        case "battery", "baterai":
            return .openBattery
        case "awake":
            if queryValue("action")?.lowercased() == "stop" {
                return .stopAwake
            }
            if let minStr = queryValue("minutes"), let mins = Int(minStr) {
                return .startAwake(minutes: mins > 0 ? min(mins, 1440) : nil)
            }
            return .startAwake(minutes: 60)
        case "stop-awake":
            return .stopAwake
        case "focus", "fokus":
            if queryValue("action")?.lowercased() == "stop" {
                return .stopFocus
            }
            let mins = max(1, min(180, Int(queryValue("minutes") ?? "25") ?? 25))
            let rawLabel = queryValue("label")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let label = rawLabel.isEmpty ? "Fokus Cepat" : rawLabel
            return .startFocus(minutes: mins, label: label)
        case "stop-focus":
            return .stopFocus
        case "freeze-idle", "freeze":
            return .freezeIdle
        case "speed-test", "speedtest":
            return .runSpeedTest
        case "network-doctor", "network":
            return .runNetworkDoctor
        case "export-report", "report":
            return .exportReport
        case "check-updates", "updates":
            return .checkUpdates
        case "privacy", "privasi", "incidents":
            return .openPrivacy
        case "disk-benchmark", "benchmark":
            return .runDiskBenchmark
        case "clear-clipboard", "clearclipboard":
            return .clearClipboard
        default:
            return nil
        }
    }
}
