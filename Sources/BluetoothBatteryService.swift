import Foundation

struct BluetoothPeripheralBattery: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let kindLabel: String
    let symbolName: String
    let mainPercent: Int?
    let leftPercent: Int?
    let rightPercent: Int?
    let casePercent: Int?
    let transportLabel: String

    var lowestPercent: Int? {
        let vals = [mainPercent, leftPercent, rightPercent, casePercent].compactMap { $0 }
        return vals.min()
    }

    func isLow(threshold: Int) -> Bool {
        guard let low = lowestPercent else { return false }
        return low <= threshold
    }
}

struct BluetoothBatteryService {
    static func classifySymbol(name: String, minorType: String) -> (kindLabel: String, symbolName: String) {
        let combined = "\(name) \(minorType)".lowercased()
        if combined.contains("airpods") {
            return ("AirPods", "airpodspro")
        }
        if combined.contains("headphone") || combined.contains("headset") || combined.contains("beats") || combined.contains("sony wh") || combined.contains("earbud") {
            return ("Audio", "headphones")
        }
        if combined.contains("trackpad") {
            return ("Trackpad", "trackpad")
        }
        if combined.contains("mouse") {
            return ("Mouse", "magicmouse.fill")
        }
        if combined.contains("keyboard") {
            return ("Keyboard", "keyboard.fill")
        }
        if combined.contains("gamepad") || combined.contains("controller") || combined.contains("dualshock") || combined.contains("dualsense") || combined.contains("xbox") {
            return ("Controller", "gamecontroller.fill")
        }
        return ("Periferal", "dot.radiowaves.left.and.right")
    }

    private static func parsePercent(_ raw: Any?) -> Int? {
        if let num = raw as? Int {
            return (0...100).contains(num) ? num : nil
        }
        if let dbl = raw as? Double {
            let v = Int(dbl.rounded())
            return (0...100).contains(v) ? v : nil
        }
        if let str = raw as? String {
            let digits = str.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "%", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if let v = Int(digits), (0...100).contains(v) {
                return v
            }
        }
        return nil
    }

    static func parseIORegistryHIDPlist(_ data: Data) -> [BluetoothPeripheralBattery] {
        guard let root = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) else {
            return []
        }

        var results: [BluetoothPeripheralBattery] = []
        var seen = Set<String>()

        func walk(_ node: Any) {
            if let dict = node as? [String: Any] {
                if let product = dict["Product"] as? String,
                   !product.isEmpty,
                   let pct = parsePercent(dict["BatteryPercent"]) {
                    let transport = (dict["Transport"] as? String) ?? "Bluetooth"
                    let lowerName = product.lowercased()
                    if !seen.contains(lowerName) && !lowerName.contains("apple internal") {
                        seen.insert(lowerName)
                        let addr = (dict["DeviceAddress"] as? String) ?? lowerName
                        let cls = classifySymbol(name: product, minorType: transport)
                        results.append(
                            BluetoothPeripheralBattery(
                                id: "hid-\(addr)",
                                name: product,
                                kindLabel: cls.kindLabel,
                                symbolName: cls.symbolName,
                                mainPercent: pct,
                                leftPercent: nil,
                                rightPercent: nil,
                                casePercent: nil,
                                transportLabel: transport
                            )
                        )
                    }
                }
                for val in dict.values {
                    walk(val)
                }
            } else if let arr = node as? [Any] {
                for item in arr {
                    walk(item)
                }
            }
        }

        walk(root)
        return results
    }

    static func parseBluetoothProfilerJSON(_ data: Data) -> [BluetoothPeripheralBattery] {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let btArr = obj["SPBluetoothDataType"] as? [[String: Any]] else {
            return []
        }

        var results: [BluetoothPeripheralBattery] = []
        var seen = Set<String>()

        for section in btArr {
            guard let connectedArr = section["device_connected"] as? [[String: Any]] else { continue }
            for entry in connectedArr {
                for (devName, rawProps) in entry {
                    guard let props = rawProps as? [String: Any] else { continue }
                    let mainPct = parsePercent(props["device_batteryLevelMain"])
                    let leftPct = parsePercent(props["device_batteryLevelLeft"])
                    let rightPct = parsePercent(props["device_batteryLevelRight"])
                    let casePct = parsePercent(props["device_batteryLevelCase"])

                    guard mainPct != nil || leftPct != nil || rightPct != nil || casePct != nil else {
                        continue
                    }

                    let key = devName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    guard !key.isEmpty && !seen.contains(key) else { continue }
                    seen.insert(key)

                    let minorType = (props["device_minorType"] as? String) ?? ""
                    let address = (props["device_address"] as? String) ?? key
                    let cls = classifySymbol(name: devName, minorType: minorType)

                    results.append(
                        BluetoothPeripheralBattery(
                            id: "bt-\(address)",
                            name: devName,
                            kindLabel: cls.kindLabel,
                            symbolName: cls.symbolName,
                            mainPercent: mainPct,
                            leftPercent: leftPct,
                            rightPercent: rightPct,
                            casePercent: casePct,
                            transportLabel: "Bluetooth"
                        )
                    )
                }
            }
        }

        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func runCommand(path: String, args: [String], timeout: TimeInterval = 2.5) -> Data? {
        guard FileManager.default.isExecutableFile(atPath: path) else { return nil }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }
        do {
            try proc.run()
        } catch {
            return nil
        }
        if sem.wait(timeout: .now() + timeout) == .timedOut {
            proc.terminate()
            return nil
        }
        guard proc.terminationStatus == 0 else { return nil }
        return pipe.fileHandleForReading.readDataToEndOfFile()
    }

    static func fetchConnectedPeripherals() -> [BluetoothPeripheralBattery] {
        var merged: [BluetoothPeripheralBattery] = []
        var seen = Set<String>()

        if let btJSON = runCommand(path: "/usr/sbin/system_profiler", args: ["SPBluetoothDataType", "-json"], timeout: 3.0) {
            for item in parseBluetoothProfilerJSON(btJSON) {
                let key = item.name.lowercased()
                if !seen.contains(key) {
                    seen.insert(key)
                    merged.append(item)
                }
            }
        }

        if let hidPlist = runCommand(path: "/usr/sbin/ioreg", args: ["-r", "-c", "AppleDeviceManagementHIDEventService", "-a"], timeout: 2.0) {
            for item in parseIORegistryHIDPlist(hidPlist) {
                let key = item.name.lowercased()
                if !seen.contains(key) {
                    seen.insert(key)
                    merged.append(item)
                }
            }
        }

        if let drvPlist = runCommand(path: "/usr/sbin/ioreg", args: ["-r", "-c", "IOBluetoothHIDDriver", "-a"], timeout: 2.0) {
            for item in parseIORegistryHIDPlist(drvPlist) {
                let key = item.name.lowercased()
                if !seen.contains(key) {
                    seen.insert(key)
                    merged.append(item)
                }
            }
        }

        return merged.sorted {
            ($0.lowestPercent ?? 101) < ($1.lowestPercent ?? 101)
        }
    }
}
