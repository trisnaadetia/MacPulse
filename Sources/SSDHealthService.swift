import Foundation

struct SSDHealthService {
    private static func readUInt16LE(_ data: Data, offset: Int) -> UInt16 {
        guard offset + 2 <= data.count else { return 0 }
        let b0 = UInt16(data[data.startIndex + offset])
        let b1 = UInt16(data[data.startIndex + offset + 1])
        return b0 | (b1 << 8)
    }

    private static func readUInt64LE(_ data: Data, offset: Int) -> UInt64 {
        guard offset + 8 <= data.count else { return 0 }
        var val: UInt64 = 0
        for i in 0..<8 {
            val |= UInt64(data[data.startIndex + offset + i]) << UInt64(i * 8)
        }
        return val
    }

    static func parseNVMeSMARTBuffer(_ data: Data, modelName: String) -> SSDHealthSnapshot {
        guard data.count >= 168 else {
            return SSDHealthSnapshot(
                isAvailable: false,
                isDetailedNVMe: false,
                modelName: modelName.isEmpty ? "SSD Internal" : modelName,
                smartStatusLabel: "Tidak Tersedia",
                percentageUsed: 0,
                healthRemainingPercent: 100,
                availableSparePercent: 100,
                temperatureCelsius: nil,
                dataUnitsReadBytes: 0,
                dataUnitsWrittenBytes: 0,
                powerOnHours: 0,
                powerCycles: 0,
                unsafeShutdowns: 0,
                mediaErrors: 0,
                criticalWarning: 0,
                sourceNote: "Buffer SMART NVMe tidak lengkap."
            )
        }

        let criticalWarning = data[data.startIndex]
        let tempKelvin = readUInt16LE(data, offset: 1)
        let tempC: Double? = (tempKelvin > 100 && tempKelvin < 450) ? (Double(tempKelvin) - 273.15) : nil
        let availableSpare = Int(min(100, data[data.startIndex + 3]))
        let percentageUsed = Int(min(100, data[data.startIndex + 5]))
        let remaining = max(0, 100 - percentageUsed)

        // NVMe 1.0c: Data Units are reported in thousands of 512-byte sectors (512,000 bytes per unit)
        let rawUnitsRead = readUInt64LE(data, offset: 32)
        let rawUnitsWritten = readUInt64LE(data, offset: 48)
        let bytesPerUnit: UInt64 = 512_000
        let readBytes = Int64(min(rawUnitsRead.multipliedReportingOverflow(by: bytesPerUnit).overflow ? UInt64(Int64.max) : rawUnitsRead * bytesPerUnit, UInt64(Int64.max)))
        let writtenBytes = Int64(min(rawUnitsWritten.multipliedReportingOverflow(by: bytesPerUnit).overflow ? UInt64(Int64.max) : rawUnitsWritten * bytesPerUnit, UInt64(Int64.max)))

        let powerCycles = Int64(min(readUInt64LE(data, offset: 112), UInt64(Int64.max)))
        let powerOnHours = Int64(min(readUInt64LE(data, offset: 128), UInt64(Int64.max)))
        let unsafeShutdowns = Int64(min(readUInt64LE(data, offset: 144), UInt64(Int64.max)))
        let mediaErrors = Int64(min(readUInt64LE(data, offset: 160), UInt64(Int64.max)))

        let smartLabel: String
        if criticalWarning != 0 || mediaErrors > 0 || remaining < 15 {
            smartLabel = "Perlu Diperiksa"
        } else {
            smartLabel = "Terverifikasi"
        }

        return SSDHealthSnapshot(
            isAvailable: true,
            isDetailedNVMe: true,
            modelName: modelName.isEmpty ? "Apple NVMe SSD" : modelName,
            smartStatusLabel: smartLabel,
            percentageUsed: percentageUsed,
            healthRemainingPercent: remaining,
            availableSparePercent: availableSpare,
            temperatureCelsius: tempC,
            dataUnitsReadBytes: readBytes,
            dataUnitsWrittenBytes: writtenBytes,
            powerOnHours: powerOnHours,
            powerCycles: powerCycles,
            unsafeShutdowns: unsafeShutdowns,
            mediaErrors: mediaErrors,
            criticalWarning: criticalWarning,
            sourceNote: "Dibaca langsung dari IOKit NVMe S.M.A.R.T. UserClient."
        )
    }

    static func parseDiskutilInfoOutput(_ output: String) -> (modelName: String, smartStatusLabel: String, isAvailable: Bool) {
        var model = ""
        var smart = ""
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("Device / Media Name:") {
                model = line.replacingOccurrences(of: "Device / Media Name:", with: "").trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("SMART Status:") {
                smart = line.replacingOccurrences(of: "SMART Status:", with: "").trimmingCharacters(in: .whitespaces)
            }
        }
        let lower = smart.lowercased()
        let mapped: String
        if lower.contains("verified") {
            mapped = "Terverifikasi"
        } else if lower.contains("failing") {
            mapped = "Bermasalah"
        } else if smart.isEmpty {
            mapped = "Tidak Tersedia"
        } else {
            mapped = smart
        }
        return (model.isEmpty ? "SSD Internal" : model, mapped, !smart.isEmpty || !model.isEmpty)
    }

    static func fetchSSDHealth() -> SSDHealthSnapshot {
        var res = MPNVMeSMARTResult()
        let ok = mp_read_nvme_smart(&res)
        if ok == 1 && res.ok == 1 {
            let data = withUnsafeBytes(of: res.raw_bytes) { Data($0) }
            let modelStr = withUnsafePointer(to: res.model_name) { ptr in
                ptr.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: res.model_name)) {
                    String(cString: $0)
                }
            }
            return parseNVMeSMARTBuffer(data, modelName: modelStr)
        }

        // Fallback via /usr/sbin/diskutil info disk0
        let diskutilPath = "/usr/sbin/diskutil"
        guard FileManager.default.isExecutableFile(atPath: diskutilPath) else {
            return unavailableSnapshot(note: "Data S.M.A.R.T. tidak tersedia di lingkungan sandbox ini.")
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: diskutilPath)
        proc.arguments = ["info", "disk0"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice

        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }
        do {
            try proc.run()
        } catch {
            return unavailableSnapshot(note: "Gagal menjalankan diskutil info disk0.")
        }

        if sem.wait(timeout: .now() + 3.0) == .timedOut {
            proc.terminate()
            return unavailableSnapshot(note: "Pembacaan status SSD melebihi batas waktu.")
        }

        let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let parsed = parseDiskutilInfoOutput(text)
        guard parsed.isAvailable else {
            return unavailableSnapshot(note: "Metrik TBW NVMe memerlukan akses IOKit NVMe di luar sandbox.")
        }

        return SSDHealthSnapshot(
            isAvailable: true,
            isDetailedNVMe: false,
            modelName: parsed.modelName,
            smartStatusLabel: parsed.smartStatusLabel,
            percentageUsed: 0,
            healthRemainingPercent: 100,
            availableSparePercent: 100,
            temperatureCelsius: nil,
            dataUnitsReadBytes: 0,
            dataUnitsWrittenBytes: 0,
            powerOnHours: 0,
            powerCycles: 0,
            unsafeShutdowns: 0,
            mediaErrors: 0,
            criticalWarning: 0,
            sourceNote: "Status dasar dari diskutil. Detail keausan TBW hanya muncul jika Apple NVMe SMART UserClient tersedia."
        )
    }

    private static func unavailableSnapshot(note: String) -> SSDHealthSnapshot {
        SSDHealthSnapshot(
            isAvailable: false,
            isDetailedNVMe: false,
            modelName: "SSD Internal",
            smartStatusLabel: "Tidak Tersedia",
            percentageUsed: 0,
            healthRemainingPercent: 100,
            availableSparePercent: 100,
            temperatureCelsius: nil,
            dataUnitsReadBytes: 0,
            dataUnitsWrittenBytes: 0,
            powerOnHours: 0,
            powerCycles: 0,
            unsafeShutdowns: 0,
            mediaErrors: 0,
            criticalWarning: 0,
            sourceNote: note
        )
    }
}
