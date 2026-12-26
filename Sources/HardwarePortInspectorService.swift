import Foundation

struct HardwarePortInspectorService {
    private static func formatSpeed(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "Standar" }
        let lower = raw.lowercased()
        if lower.contains("40") && lower.contains("gb") { return "40 Gbps" }
        if lower.contains("80") && lower.contains("gb") { return "80 Gbps" }
        if lower.contains("20") && lower.contains("gb") { return "20 Gbps" }
        if lower.contains("10") && lower.contains("gb") { return "10 Gbps" }
        if lower.contains("5") && lower.contains("gb") { return "5 Gbps" }
        if lower.contains("480") { return "480 Mbps" }
        if lower.contains("12") && lower.contains("mb") { return "12 Mbps" }
        if lower.contains("1.5") { return "1.5 Mbps" }
        return raw.replacingOccurrences(of: "up_to_", with: "hingga ")
    }

    private static func isRootControllerName(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.hasPrefix("usb ") && lower.contains("bus")
            || lower.contains("thunderbolt/usb4 bus")
            || lower.contains("host controller")
            || lower == "usb_xhci"
    }

    static func parseUSBAndThunderboltJSON(usbData: Data?, thunderboltData: Data?) -> HardwarePortsSnapshot {
        var devices: [ConnectedPortDevice] = []
        var seen = Set<String>()

        func walkUSB(_ items: [[String: Any]]) {
            for item in items {
                let rawName = (item["_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if let children = item["_items"] as? [[String: Any]] {
                    walkUSB(children)
                }
                guard !rawName.isEmpty, !isRootControllerName(rawName) else { continue }
                let vendor = (item["manufacturer"] as? String) ?? ""
                let speed = formatSpeed(item["device_speed"] as? String)
                let power = (item["bus_power_used"] as? String).map { "\($0) mA" }
                let key = "usb-\(rawName.lowercased())-\(speed)"
                if !seen.contains(key) {
                    seen.insert(key)
                    devices.append(
                        ConnectedPortDevice(
                            id: key,
                            name: rawName,
                            busType: "USB",
                            speedLabel: speed,
                            vendorName: vendor,
                            currentLabel: power
                        )
                    )
                }
            }
        }

        func walkThunderbolt(_ items: [[String: Any]]) {
            for item in items {
                let rawName = (item["device_name_key"] as? String)
                    ?? (item["_name"] as? String)
                    ?? ""
                let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
                if let children = item["_items"] as? [[String: Any]] {
                    walkThunderbolt(children)
                }
                let lower = name.lowercased()
                guard !name.isEmpty,
                      !lower.contains("thunderbolt bus"),
                      !lower.contains("no device connected"),
                      !isRootControllerName(name) else {
                    continue
                }
                let vendor = (item["vendor_name_key"] as? String) ?? ""
                let speedRaw = (item["receptacle_1_tag"] as? [String: Any])?["current_speed_key"] as? String
                    ?? (item["current_speed_key"] as? String)
                let speed = formatSpeed(speedRaw ?? "40 Gbps")
                let key = "tb-\(name.lowercased())-\(speed)"
                if !seen.contains(key) {
                    seen.insert(key)
                    devices.append(
                        ConnectedPortDevice(
                            id: key,
                            name: name,
                            busType: "Thunderbolt / USB4",
                            speedLabel: speed,
                            vendorName: vendor,
                            currentLabel: nil
                        )
                    )
                }
            }
        }

        if let usbData,
           let obj = try? JSONSerialization.jsonObject(with: usbData) as? [String: Any],
           let arr = obj["SPUSBDataType"] as? [[String: Any]] {
            walkUSB(arr)
        }

        if let thunderboltData,
           let obj = try? JSONSerialization.jsonObject(with: thunderboltData) as? [String: Any],
           let arr = obj["SPThunderboltDataType"] as? [[String: Any]] {
            walkThunderbolt(arr)
        }

        let note = devices.isEmpty
            ? "Tidak ada perangkat USB/Thunderbolt eksternal yang terdeteksi saat ini."
            : "Terdeteksi \(devices.count) perangkat pada bus USB / Thunderbolt."

        return HardwarePortsSnapshot(
            timestamp: Date(),
            devices: devices,
            sourceNote: note
        )
    }

    static func fetchConnectedPorts() -> HardwarePortsSnapshot {
        let path = "/usr/sbin/system_profiler"
        guard FileManager.default.isExecutableFile(atPath: path) else {
            return HardwarePortsSnapshot(
                timestamp: Date(),
                devices: [],
                sourceNote: "Utilitas system_profiler tidak tersedia."
            )
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = ["SPUSBDataType", "SPThunderboltDataType", "-json"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice

        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }
        do {
            try proc.run()
        } catch {
            return HardwarePortsSnapshot(
                timestamp: Date(),
                devices: [],
                sourceNote: "Gagal memindai port USB / Thunderbolt."
            )
        }

        if sem.wait(timeout: .now() + 4.0) == .timedOut {
            proc.terminate()
            return HardwarePortsSnapshot(
                timestamp: Date(),
                devices: [],
                sourceNote: "Pemindaian port melebihi batas waktu."
            )
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return parseUSBAndThunderboltJSON(usbData: data, thunderboltData: data)
    }
}
