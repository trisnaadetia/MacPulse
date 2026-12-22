import Foundation
import IOKit
import IOKit.ps

struct BatteryMonitorService {
    static func fetchBatterySnapshot() -> BatterySnapshot {
        let props = readAppleSmartBatteryProperties()
        let iops = readIOPSPowerSourceInfo()

        if props.isEmpty && iops == nil {
            return BatterySnapshot(
                timestamp: Date(),
                isAvailable: false,
                chargePercent: 0,
                isCharging: false,
                isPluggedIn: false,
                isFullyCharged: false,
                watts: 0,
                voltageVolts: 0,
                amperageMA: 0,
                cycleCount: 0,
                healthPercent: 100,
                designCapacityMah: 0,
                maxCapacityMah: 0,
                currentCapacityMah: 0,
                temperatureCelsius: nil,
                timeRemainingMinutes: nil,
                adapterWatts: nil,
                powerSourceName: "Tidak terdeteksi"
            )
        }

        let currentPct = (props["CurrentCapacity"] as? Int)
            ?? (iops?[kIOPSCurrentCapacityKey] as? Int)
            ?? 0

        let maxPctCap = (props["MaxCapacity"] as? Int)
            ?? (iops?[kIOPSMaxCapacityKey] as? Int)
            ?? 100

        let normalizedPercent: Int
        if maxPctCap > 0 && maxPctCap <= 100 {
            normalizedPercent = min(100, max(0, Int(round(Double(currentPct) / Double(maxPctCap) * 100.0))))
        } else {
            normalizedPercent = min(100, max(0, currentPct))
        }

        let isCharging = (props["IsCharging"] as? Bool)
            ?? (iops?[kIOPSIsChargingKey] as? Bool)
            ?? false

        let powerStateStr = iops?[kIOPSPowerSourceStateKey] as? String
        let isPluggedIn = (props["ExternalConnected"] as? Bool)
            ?? (powerStateStr == kIOPSACPowerValue)

        let isFullyCharged = (props["FullyCharged"] as? Bool)
            ?? (normalizedPercent >= 100 && isPluggedIn && !isCharging)

        let cycleCount = (props["CycleCount"] as? Int) ?? 0
        let designMah = (props["DesignCapacity"] as? Int) ?? 0
        let rawMaxMah = (props["AppleRawMaxCapacity"] as? Int)
            ?? ((maxPctCap > 200) ? maxPctCap : 0)
        let rawCurrentMah = (props["AppleRawCurrentCapacity"] as? Int) ?? 0

        let healthPercent: Int
        if designMah > 0 && rawMaxMah > 0 {
            healthPercent = min(100, max(1, Int(round(Double(rawMaxMah) / Double(designMah) * 100.0))))
        } else {
            healthPercent = 100
        }

        let voltageMV = (props["Voltage"] as? Int) ?? 0
        let voltageVolts = Double(voltageMV) / 1000.0

        var amperageMA = 0
        if let num = (props["InstantAmperage"] as? NSNumber) ?? (props["Amperage"] as? NSNumber) {
            let signed64 = Int64(bitPattern: num.uint64Value)
            amperageMA = Int(clamping: signed64)
        }

        let watts: Double
        if voltageMV > 0 && amperageMA != 0 {
            watts = (Double(voltageMV) * Double(amperageMA)) / 1_000_000.0
        } else {
            watts = 0.0
        }

        var tempC: Double? = nil
        if let rawTemp = props["Temperature"] as? Int {
            // AppleSmartBattery reports temperature in 0.01 °C (e.g., 3140 -> 31.4 °C) or deci-Kelvin on some models
            if rawTemp >= 1000 && rawTemp <= 8000 {
                tempC = Double(rawTemp) / 100.0
            } else if rawTemp >= 2500 && rawTemp <= 3600 {
                tempC = (Double(rawTemp) / 10.0) - 273.15
            }
        }

        var timeRemaining: Int? = nil
        if isCharging {
            if let ttf = (props["AvgTimeToFull"] as? Int) ?? (iops?[kIOPSTimeToFullChargeKey] as? Int),
               ttf > 0 && ttf < 6000 {
                timeRemaining = ttf
            }
        } else if !isPluggedIn {
            if let tte = (props["AvgTimeToEmpty"] as? Int) ?? (props["TimeRemaining"] as? Int) ?? (iops?[kIOPSTimeToEmptyKey] as? Int),
               tte > 0 && tte < 6000 {
                timeRemaining = tte
            }
        }

        var adapterWatts: Int? = nil
        if let adapter = props["AdapterDetails"] as? [String: Any],
           let w = adapter["Watts"] as? Int, w > 0 {
            adapterWatts = w
        }

        let sourceName = (iops?[kIOPSNameKey] as? String)
            ?? (isPluggedIn ? "Power Adapter" : "InternalBattery")

        return BatterySnapshot(
            timestamp: Date(),
            isAvailable: true,
            chargePercent: normalizedPercent,
            isCharging: isCharging,
            isPluggedIn: isPluggedIn,
            isFullyCharged: isFullyCharged,
            watts: watts,
            voltageVolts: voltageVolts,
            amperageMA: amperageMA,
            cycleCount: cycleCount,
            healthPercent: healthPercent,
            designCapacityMah: designMah,
            maxCapacityMah: rawMaxMah,
            currentCapacityMah: rawCurrentMah,
            temperatureCelsius: tempC,
            timeRemainingMinutes: timeRemaining,
            adapterWatts: adapterWatts,
            powerSourceName: sourceName
        )
    }

    private static func readAppleSmartBatteryProperties() -> [String: Any] {
        guard let matching = IOServiceMatching("AppleSmartBattery") else {
            return [:]
        }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else {
            return [:]
        }
        defer { IOObjectRelease(service) }

        var cfProps: Unmanaged<CFMutableDictionary>?
        let kr = IORegistryEntryCreateCFProperties(service, &cfProps, kCFAllocatorDefault, 0)
        guard kr == KERN_SUCCESS, let dict = cfProps?.takeRetainedValue() as? [String: Any] else {
            return [:]
        }
        return dict
    }

    private static func readIOPSPowerSourceInfo() -> [String: Any]? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
              !list.isEmpty else {
            return nil
        }
        for ps in list {
            if let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any] {
                return desc
            }
        }
        return nil
    }
}
