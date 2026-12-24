import Foundation
import Darwin

struct HardwareSensorsService {
    private typealias IOHIDEventSystemClientRef = OpaquePointer
    private typealias IOHIDServiceClientRef = OpaquePointer
    private typealias IOHIDEventRef = OpaquePointer

    private typealias CreateClientFn = @convention(c) (CFAllocator?) -> IOHIDEventSystemClientRef?
    private typealias SetMatchingFn = @convention(c) (IOHIDEventSystemClientRef, CFDictionary) -> Void
    private typealias CopyServicesFn = @convention(c) (IOHIDEventSystemClientRef) -> CFArray?
    private typealias CopyPropertyFn = @convention(c) (IOHIDServiceClientRef, CFString) -> CFTypeRef?
    private typealias CopyEventFn = @convention(c) (IOHIDServiceClientRef, Int64, Int32, Int64) -> IOHIDEventRef?
    private typealias GetFloatValueFn = @convention(c) (IOHIDEventRef, Int32) -> Double

    private static let kIOHIDEventTypeTemperature: Int64 = 15
    private static let kIOHIDEventFieldTemperatureLevel: Int32 = 15 << 16

    static func readHIDTemperatureSensors() -> [(name: String, celsius: Double)] {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else {
            return []
        }
        defer { dlclose(handle) }

        guard let sCreate = dlsym(handle, "IOHIDEventSystemClientCreate"),
              let sSetMatch = dlsym(handle, "IOHIDEventSystemClientSetMatching"),
              let sCopyServices = dlsym(handle, "IOHIDEventSystemClientCopyServices"),
              let sCopyProperty = dlsym(handle, "IOHIDServiceClientCopyProperty"),
              let sCopyEvent = dlsym(handle, "IOHIDServiceClientCopyEvent"),
              let sGetFloat = dlsym(handle, "IOHIDEventGetFloatValue") else {
            return []
        }

        let createClient = unsafeBitCast(sCreate, to: CreateClientFn.self)
        let setMatching = unsafeBitCast(sSetMatch, to: SetMatchingFn.self)
        let copyServices = unsafeBitCast(sCopyServices, to: CopyServicesFn.self)
        let copyProperty = unsafeBitCast(sCopyProperty, to: CopyPropertyFn.self)
        let copyEvent = unsafeBitCast(sCopyEvent, to: CopyEventFn.self)
        let getFloat = unsafeBitCast(sGetFloat, to: GetFloatValueFn.self)

        guard let client = createClient(kCFAllocatorDefault) else {
            return []
        }
        defer {
            let unmanaged = Unmanaged<AnyObject>.fromOpaque(UnsafeRawPointer(client))
            unmanaged.release()
        }

        let matching: [String: Any] = [
            "PrimaryUsagePage": 0xFF00,
            "PrimaryUsage": 0x0005
        ]
        setMatching(client, matching as CFDictionary)

        guard let cfServices = copyServices(client) else {
            return []
        }
        let serviceCount = CFArrayGetCount(cfServices)
        var results: [(name: String, celsius: Double)] = []
        results.reserveCapacity(serviceCount)

        for idx in 0..<serviceCount {
            guard let rawService = CFArrayGetValueAtIndex(cfServices, idx) else { continue }
            let service = OpaquePointer(rawService)

            guard let event = copyEvent(service, kIOHIDEventTypeTemperature, 0, 0) else { continue }
            let celsius = getFloat(event, kIOHIDEventFieldTemperatureLevel)
            Unmanaged<AnyObject>.fromOpaque(UnsafeRawPointer(event)).release()

            guard celsius.isFinite, celsius >= 10.0, celsius <= 115.0 else { continue }

            var name = "Sensor \(idx + 1)"
            if let prop = copyProperty(service, "Product" as CFString) {
                if let str = prop as? String, !str.isEmpty {
                    name = str
                }
            }
            results.append((name: name, celsius: celsius))
        }

        return results
    }

    static func readSMCFans() -> (fans: [FanReadingItem], isFanless: Bool) {
        var res = MPSMCFanResult()
        let ok = mp_read_smc_fans(&res)
        guard ok == 1 && res.ok == 1 else {
            return ([], false)
        }
        let count = Int(max(0, min(4, res.fan_count)))
        if count == 0 {
            return ([], true)
        }

        var items: [FanReadingItem] = []
        withUnsafeBytes(of: res.fans) { rawBuf in
            let ptr = rawBuf.bindMemory(to: MPSMCFanReading.self)
            for i in 0..<count {
                let f = ptr[i]
                items.append(
                    FanReadingItem(
                        id: "fan-\(i)",
                        index: i,
                        currentRPM: max(0, f.current_rpm),
                        minRPM: max(0, f.min_rpm),
                        maxRPM: max(0, f.max_rpm)
                    )
                )
            }
        }
        return (items, false)
    }

    static func categorizeSensors(
        _ raw: [(name: String, celsius: Double)],
        fans: [FanReadingItem],
        isFanless: Bool,
        batteryFallbackCelsius: Double?,
        ssdFallbackCelsius: Double?,
        sourceNote: String
    ) -> HardwareSensorsSnapshot {
        var cpuVals: [Double] = []
        var gpuVals: [Double] = []
        var ssdVals: [Double] = []
        var battVals: [Double] = []
        var items: [SensorReadingItem] = []

        for (idx, entry) in raw.enumerated() {
            let lower = entry.name.lowercased()
            let category: String
            if lower.contains("nand") || lower.contains("nvme") || lower.contains("ssd") || lower.contains("th0") {
                category = "SSD"
                ssdVals.append(entry.celsius)
            } else if lower.contains("battery") || lower.contains("gas gauge") || lower.contains("tb0") {
                category = "Baterai"
                battVals.append(entry.celsius)
            } else if lower.contains("gpu") || lower.contains("tg") {
                category = "GPU"
                gpuVals.append(entry.celsius)
            } else if lower.contains("tdie") || lower.contains("soc") || lower.contains("eacc") || lower.contains("pacc") || lower.contains("cpu") || lower.contains("tp") || lower.contains("mtr") {
                category = "CPU / SoC"
                cpuVals.append(entry.celsius)
            } else {
                category = "Sistem"
            }

            items.append(
                SensorReadingItem(
                    id: "sensor-\(idx)-\(entry.name)",
                    name: entry.name,
                    categoryLabel: category,
                    celsius: entry.celsius
                )
            )
        }

        let avg: ([Double]) -> Double? = { arr in
            guard !arr.isEmpty else { return nil }
            return arr.reduce(0, +) / Double(arr.count)
        }

        let cpuC = avg(cpuVals)
        let gpuC = avg(gpuVals)
        let ssdC = avg(ssdVals) ?? ssdFallbackCelsius
        let battC = avg(battVals) ?? batteryFallbackCelsius

        let allCandidates = [cpuC, gpuC, ssdC, battC].compactMap { $0 } + raw.map(\.celsius)
        let peakC = allCandidates.max()
        let available = !items.isEmpty || ssdC != nil || battC != nil || !fans.isEmpty || isFanless

        return HardwareSensorsSnapshot(
            timestamp: Date(),
            isAvailable: available,
            cpuCelsius: cpuC,
            gpuCelsius: gpuC,
            ssdCelsius: ssdC,
            batteryCelsius: battC,
            peakCelsius: peakC,
            fans: fans,
            isFanless: isFanless,
            allReadings: items.sorted { $0.celsius > $1.celsius },
            sourceNote: sourceNote
        )
    }

    static func fetchSnapshot(
        batteryFallbackCelsius: Double? = nil,
        ssdFallbackCelsius: Double? = nil
    ) -> HardwareSensorsSnapshot {
        let raw = readHIDTemperatureSensors()
        let fanInfo = readSMCFans()
        let note: String
        if !raw.isEmpty {
            note = "Dibaca real-time dari sensor HID Apple Silicon (\(raw.count) titik suhu)."
        } else if batteryFallbackCelsius != nil || ssdFallbackCelsius != nil {
            note = "Sensor HID terbatas di sandbox; menampilkan suhu baterai/SSD yang tersedia."
        } else {
            note = "Sensor suhu langsung tidak tersedia di sandbox saat ini."
        }
        return categorizeSensors(
            raw,
            fans: fanInfo.fans,
            isFanless: fanInfo.isFanless,
            batteryFallbackCelsius: batteryFallbackCelsius,
            ssdFallbackCelsius: ssdFallbackCelsius,
            sourceNote: note
        )
    }
}
