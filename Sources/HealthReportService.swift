import AppKit
import Foundation

struct HealthReportService {
    static func generateMarkdownReport(
        appVersion: String,
        healthScore: Int,
        overallHealth: HealthLevel,
        disk: DiskSnapshot?,
        ssdHealth: SSDHealthSnapshot?,
        memory: MemorySnapshot?,
        cpu: CPUSnapshot?,
        sensors: HardwareSensorsSnapshot?,
        battery: BatterySnapshot?,
        folders: [FolderItem],
        topProcesses: [ProcessMemoryItem],
        speedTest: SpeedTestResult?,
        networkDoctor: NetworkDoctorReport?,
        anomalies: [SystemAnomaly],
        leaks: [MemoryLeakSuspect],
        generatedAt: Date = Date()
    ) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let timestampText = df.string(from: generatedAt)

        var lines: [String] = []
        lines.append("# Laporan Kesehatan MacBook (MacPulse v\(appVersion))")
        lines.append("")
        lines.append("- **Waktu Snapshot**: \(timestampText)")
        lines.append("- **Skor Kesehatan**: \(healthScore)/100 (\(overallHealth.label))")
        lines.append("")

        lines.append("## 1. Penyimpanan SSD & S.M.A.R.T.")
        if let disk {
            lines.append("- **Kapasitas**: \(ByteFormatting.format(disk.usedBytes)) / \(ByteFormatting.format(disk.totalBytes)) (\(String(format: "%.1f%%", disk.usedPercent)))")
            lines.append("- **Sisa Ruang Nyata**: \(ByteFormatting.format(disk.rawFreeBytes))")
            lines.append("- **APFS Snapshots**: \(disk.apfsSnapshotCount)")
        } else {
            lines.append("- Data kapasitas SSD belum tersedia.")
        }
        if let ssd = ssdHealth, ssd.isAvailable {
            lines.append("- **Model SSD**: \(ssd.modelName)")
            lines.append("- **Status S.M.A.R.T.**: \(ssd.smartStatusLabel)")
            if ssd.isDetailedNVMe {
                lines.append("- **Sisa Umur SSD**: \(ssd.healthRemainingPercent)% (Terpakai \(ssd.percentageUsed)%)")
                lines.append("- **Total Tertulis (TBW)**: \(String(format: "%.2f TB", ssd.tbwTerabytes))")
                lines.append("- **Jam Aktif / Unsafe Shutdown**: \(ssd.powerOnHours) jam / \(ssd.unsafeShutdowns) kali")
            }
        }
        lines.append("")

        lines.append("## 2. Memori RAM, Swap & CPU")
        if let memory {
            lines.append("- **RAM Terpakai**: \(ByteFormatting.format(memory.usedBytes)) / \(ByteFormatting.format(memory.totalBytes)) (\(String(format: "%.0f%%", memory.usedPercent)))")
            lines.append("- **Swap SSD**: \(ByteFormatting.format(memory.swapUsedBytes))")
            lines.append("- **Tekanan Memori**: \(memory.pressure.label)")
            lines.append("- **Level Thermal**: \(memory.thermal.label)")
        }
        if let cpu {
            lines.append("- **Beban CPU**: \(String(format: "%.1f%%", cpu.totalPercent)) (\(cpu.coreCount) core, load \(String(format: "%.2f", cpu.loadAverage1m)))")
        }
        lines.append("")

        lines.append("## 3. Sensor Suhu & Kipas")
        if let sensors, sensors.isAvailable {
            if let c = sensors.cpuCelsius { lines.append("- **CPU / SoC**: \(String(format: "%.1f °C", c))") }
            if let g = sensors.gpuCelsius { lines.append("- **GPU**: \(String(format: "%.1f °C", g))") }
            if let s = sensors.ssdCelsius { lines.append("- **SSD NAND**: \(String(format: "%.1f °C", s))") }
            if let b = sensors.batteryCelsius { lines.append("- **Baterai**: \(String(format: "%.1f °C", b))") }
            if sensors.isFanless {
                lines.append("- **Kipas**: Desain Tanpa Kipas (Fanless)")
            } else if !sensors.fans.isEmpty {
                for fan in sensors.fans {
                    lines.append("- **Kipas \(fan.index + 1)**: \(String(format: "%.0f RPM", fan.currentRPM)) (rentang \(String(format: "%.0f", fan.minRPM)) sampai \(String(format: "%.0f", fan.maxRPM)) RPM)")
                }
            }
        } else {
            lines.append("- Data sensor suhu detail belum tersedia.")
        }
        lines.append("")

        lines.append("## 4. Baterai")
        if let battery, battery.isAvailable {
            lines.append("- **Kapasitas**: \(battery.chargePercent)% (\(battery.statusText))")
            lines.append("- **Kesehatan / Siklus**: \(battery.healthPercent)% / \(battery.cycleCount) siklus")
            lines.append("- **Daya**: \(ByteFormatting.formatWatts(battery.watts))")
        } else {
            lines.append("- Mac menggunakan adaptor daya atau telemetri baterai tidak tersedia.")
        }
        lines.append("")

        lines.append("## 5. Jaringan & Speed Test")
        if let speedTest {
            lines.append("- **Speed Test Terakhir (\(speedTest.mode))**: Unduh \(String(format: "%.1f Mbps", speedTest.downloadMbps)), Unggah \(String(format: "%.1f Mbps", speedTest.uploadMbps)), Responsiveness \(speedTest.responsivenessRPM) RPM")
        } else {
            lines.append("- Belum ada riwayat Speed Test.")
        }
        if let doc = networkDoctor {
            lines.append("- **Diagnosis Network Doctor**: \(doc.diagnosisTitle) - \(doc.diagnosisDetail)")
            if let gw = doc.gatewayPingMs { lines.append("- **Ping Gateway**: \(String(format: "%.1f ms", gw))") }
            if let inet = doc.internetPingMs { lines.append("- **Ping Internet (1.1.1.1)**: \(String(format: "%.1f ms", inet))") }
        }
        lines.append("")

        lines.append("## 6. 5 Folder Terbesar")
        if folders.isEmpty {
            lines.append("- Belum ada hasil pemindaian folder.")
        } else {
            for f in folders.prefix(5) {
                lines.append("- **\(f.name)**: \(ByteFormatting.format(f.sizeBytes)) (`\(f.path)`)")
            }
        }
        lines.append("")

        lines.append("## 7. 5 Proses RAM Terberat")
        if topProcesses.isEmpty {
            lines.append("- Belum ada data proses.")
        } else {
            for p in topProcesses.prefix(5) {
                lines.append("- **\(p.name)** (PID \(p.pid)): \(ByteFormatting.format(p.memoryBytes)), CPU \(String(format: "%.1f%%", p.cpuPercent))")
            }
        }
        lines.append("")

        lines.append("## 8. Anomali & Memory Leak Aktif")
        if anomalies.isEmpty && leaks.isEmpty {
            lines.append("- Tidak ada anomali maupun indikasi kebocoran RAM aktif.")
        } else {
            for a in anomalies {
                lines.append("- [Anomali] **\(a.title)**: \(a.detail)")
            }
            for l in leaks {
                lines.append("- [Leak] **\(l.name)** (PID \(l.pid)): naik \(ByteFormatting.format(l.growthBytes)) (+\(String(format: "%.0f", l.rateMBPerMinute)) MB/menit)")
            }
        }
        lines.append("")
        lines.append("_Laporan dihasilkan lokal oleh MacPulse v\(appVersion) tanpa mengirim data ke server eksternal._")

        return lines.joined(separator: "\n")
    }

    static func copyToClipboard(_ markdown: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(markdown, forType: .string)
    }

    @MainActor
    static func saveReportInteractive(markdown: String) -> URL? {
        let panel = NSSavePanel()
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "MacPulse-Report-\(df.string(from: Date())).md"
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        panel.title = "Ekspor Laporan Kesehatan MacPulse"
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        do {
            try markdown.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
