import Foundation
import CoreWLAN

struct NetworkInspectorService {
    private static let rateLock = NSLock()
    private static var lastSamples: [String: (inBytes: Int64, outBytes: Int64, time: Date)] = [:]

    static func fetchWiFiHealth(includePing: Bool = true) -> WiFiHealthSnapshot {
        let pingTarget = "1.1.1.1"
        let pingMs = includePing ? measurePingMs(host: pingTarget) : nil

        guard let iface = CWWiFiClient.shared().interface() else {
            return WiFiHealthSnapshot(
                isConnected: false,
                interfaceName: "en0",
                ssidDisplay: "Wi-Fi Tidak Tersedia",
                rssiDbm: 0,
                noiseDbm: 0,
                snrDb: 0,
                transmitRateMbps: 0,
                channelNumber: 0,
                bandLabel: "-",
                qualityLabel: "Offline",
                pingLatencyMs: pingMs,
                pingTarget: pingTarget,
                message: "Antarmuka Wi-Fi tidak terdeteksi atau sedang nonaktif."
            )
        }

        let ifaceName = iface.interfaceName ?? "en0"
        let rssi = iface.rssiValue()
        let noise = iface.noiseMeasurement()
        let txRate = iface.transmitRate()
        let channelObj = iface.wlanChannel()
        let channelNum = channelObj?.channelNumber ?? 0
        let bandLabel: String
        switch channelObj?.channelBand {
        case .band2GHz: bandLabel = "2.4 GHz"
        case .band5GHz: bandLabel = "5 GHz"
        case .band6GHz: bandLabel = "6 GHz"
        default: bandLabel = channelNum > 14 ? "5 GHz" : (channelNum > 0 ? "2.4 GHz" : "-")
        }

        let isConnected = (rssi < 0 && txRate > 0) || iface.ssid() != nil
        let ssidDisplay: String
        if let rawSSID = iface.ssid(), !rawSSID.isEmpty {
            ssidDisplay = rawSSID
        } else if isConnected {
            ssidDisplay = "Terhubung (SSID tersembunyi)"
        } else {
            ssidDisplay = "Tidak Terhubung"
        }

        let snr = isConnected ? (rssi - noise) : 0
        let qualityLabel: String
        if !isConnected {
            qualityLabel = "Terputus"
        } else if rssi >= -55 {
            qualityLabel = "Sangat Baik"
        } else if rssi >= -67 {
            qualityLabel = "Baik"
        } else if rssi >= -75 {
            qualityLabel = "Cukup"
        } else {
            qualityLabel = "Lemah"
        }

        return WiFiHealthSnapshot(
            isConnected: isConnected,
            interfaceName: ifaceName,
            ssidDisplay: ssidDisplay,
            rssiDbm: rssi,
            noiseDbm: noise,
            snrDb: snr,
            transmitRateMbps: txRate,
            channelNumber: channelNum,
            bandLabel: bandLabel,
            qualityLabel: qualityLabel,
            pingLatencyMs: pingMs,
            pingTarget: pingTarget,
            message: nil
        )
    }

    static func measurePingMs(host: String = "1.1.1.1") -> Double? {
        let pingPath = "/sbin/ping"
        guard FileManager.default.isExecutableFile(atPath: pingPath) else { return nil }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: pingPath)
        process.arguments = ["-c", "1", "-t", "2", host]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
        } catch {
            return nil
        }

        if sem.wait(timeout: .now() + 2.5) == .timedOut {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }

        let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        if let range = text.range(of: "time=") {
            let tail = text[range.upperBound...]
            let numPart = tail.prefix { $0.isNumber || $0 == "." }
            return Double(numPart)
        }
        return nil
    }

    static func fetchProcessNetworkUsage(limit: Int = 10) -> [ProcessNetworkUsageItem] {
        let nettopPath = "/usr/bin/nettop"
        guard FileManager.default.isExecutableFile(atPath: nettopPath) else { return [] }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: nettopPath)
        process.arguments = ["-P", "-L", "1", "-J", "bytes_in,bytes_out", "-x"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
        } catch {
            return []
        }

        if sem.wait(timeout: .now() + 3.0) == .timedOut {
            process.terminate()
            return []
        }

        let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        var items: [ProcessNetworkUsageItem] = []

        for line in text.components(separatedBy: .newlines).dropFirst() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            let cols = trimmed.split(separator: ",", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces) }
            guard cols.count >= 3 else { continue }

            let procToken = cols[0]
            let bytesIn = Int64(cols[1]) ?? 0
            let bytesOut = Int64(cols[2]) ?? 0
            guard (bytesIn + bytesOut) > 0 else { continue }

            var procName = procToken
            var pid: Int32 = 0
            if let dotIdx = procToken.lastIndex(of: "."), let parsedPID = Int32(procToken[procToken.index(after: dotIdx)...]) {
                pid = parsedPID
                procName = String(procToken[..<dotIdx])
            }
            if procName.isEmpty { continue }

            items.append(
                ProcessNetworkUsageItem(
                    pid: pid,
                    processName: procName,
                    bytesIn: bytesIn,
                    bytesOut: bytesOut
                )
            )
        }

        return Array(items.sorted { $0.totalBytes > $1.totalBytes }.prefix(limit))
    }

    static func computeProcessRates(
        previous: [String: (inBytes: Int64, outBytes: Int64)],
        current: [ProcessNetworkUsageItem],
        elapsedSeconds: Double,
        frontmostPID: Int32? = nil,
        hotspotMode: Bool = false
    ) -> [ProcessNetworkUsageItem] {
        let elapsed = max(0.5, elapsedSeconds)
        let upThreshold: Double = hotspotMode ? 250_000.0 : 1_000_000.0
        let downThreshold: Double = hotspotMode ? 1_000_000.0 : 5_000_000.0

        return current.map { item in
            let prev = previous[item.id]
            let downBps: Double
            let upBps: Double
            if let prev {
                let dIn = max(0, item.bytesIn - prev.inBytes)
                let dOut = max(0, item.bytesOut - prev.outBytes)
                downBps = Double(dIn) / elapsed
                upBps = Double(dOut) / elapsed
            } else {
                downBps = 0
                upBps = 0
            }

            let isBackground = (frontmostPID == nil) || (item.pid != frontmostPID)
            let suspicious = isBackground && (upBps >= upThreshold || downBps >= downThreshold)

            return ProcessNetworkUsageItem(
                pid: item.pid,
                processName: item.processName,
                bytesIn: item.bytesIn,
                bytesOut: item.bytesOut,
                downloadBytesPerSec: downBps,
                uploadBytesPerSec: upBps,
                isSuspiciousBackground: suspicious
            )
        }
    }

    static func sampleLiveProcessNetwork(
        limit: Int = 12,
        frontmostPID: Int32? = nil,
        hotspotMode: Bool = false
    ) -> [ProcessNetworkUsageItem] {
        let raw = fetchProcessNetworkUsage(limit: max(limit * 2, 24))
        let now = Date()

        rateLock.lock()
        let prevSnapshot = lastSamples
        var prevFlat: [String: (inBytes: Int64, outBytes: Int64)] = [:]
        var sampleTime: Date?
        for (k, v) in prevSnapshot {
            prevFlat[k] = (v.inBytes, v.outBytes)
            if sampleTime == nil || v.time > sampleTime! {
                sampleTime = v.time
            }
        }
        let elapsed = sampleTime.map { now.timeIntervalSince($0) } ?? 2.0
        let computed = computeProcessRates(
            previous: prevFlat,
            current: raw,
            elapsedSeconds: elapsed,
            frontmostPID: frontmostPID,
            hotspotMode: hotspotMode
        )

        var updated: [String: (inBytes: Int64, outBytes: Int64, time: Date)] = [:]
        for item in raw {
            updated[item.id] = (item.bytesIn, item.bytesOut, now)
        }
        lastSamples = updated
        rateLock.unlock()

        let sorted = computed.sorted { a, b in
            if a.isSuspiciousBackground != b.isSuspiciousBackground {
                return a.isSuspiciousBackground
            }
            if (a.totalBytesPerSec > 0) != (b.totalBytesPerSec > 0) {
                return a.totalBytesPerSec > 0
            }
            if abs(a.totalBytesPerSec - b.totalBytesPerSec) > 100.0 {
                return a.totalBytesPerSec > b.totalBytesPerSec
            }
            return a.totalBytes > b.totalBytes
        }

        return Array(sorted.prefix(limit))
    }

    // MARK: - Apple networkQuality Native Speed Test

    static func parseNetworkQualityJSON(_ data: Data, modeLabel: String) -> SpeedTestResult? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        func doubleValue(_ key: String) -> Double? {
            if let num = obj[key] as? NSNumber {
                return num.doubleValue
            }
            if let str = obj[key] as? String, let parsed = Double(str) {
                return parsed
            }
            return nil
        }

        func intValue(_ key: String) -> Int? {
            if let num = obj[key] as? NSNumber {
                return num.intValue
            }
            if let str = obj[key] as? String, let parsed = Int(str) {
                return parsed
            }
            return nil
        }

        let rawDL = doubleValue("dl_throughput")
        let rawUL = doubleValue("ul_throughput")
        guard rawDL != nil || rawUL != nil else { return nil }
        if (rawDL ?? 0) < 0 || (rawUL ?? 0) < 0 { return nil }

        let dlBits = max(0.0, rawDL ?? 0.0)
        let ulBits = max(0.0, rawUL ?? 0.0)

        let dlMbps = dlBits / 1_000_000.0
        let ulMbps = ulBits / 1_000_000.0

        let dlRPM = intValue("dl_responsiveness") ?? intValue("downlink_responsiveness_rpm")
        let ulRPM = intValue("ul_responsiveness") ?? intValue("uplink_responsiveness_rpm")
        let topRPM = intValue("responsiveness")

        let effectiveRPM: Int
        if let topRPM, topRPM > 0 {
            effectiveRPM = topRPM
        } else if let dlRPM, let ulRPM, (dlRPM > 0 || ulRPM > 0) {
            let validCount = (dlRPM > 0 ? 1 : 0) + (ulRPM > 0 ? 1 : 0)
            effectiveRPM = (max(0, dlRPM) + max(0, ulRPM)) / max(1, validCount)
        } else if let dlRPM, dlRPM > 0 {
            effectiveRPM = dlRPM
        } else if let ulRPM, ulRPM > 0 {
            effectiveRPM = ulRPM
        } else {
            effectiveRPM = 0
        }

        let baseRTT = doubleValue("base_rtt")
        let iface = (obj["interface_name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "en0"
        let dlFlows = max(0, intValue("dl_flows") ?? 0)
        let ulFlows = max(0, intValue("ul_flows") ?? 0)

        return SpeedTestResult(
            id: UUID(),
            timestamp: Date(),
            mode: modeLabel,
            downloadMbps: dlMbps,
            uploadMbps: ulMbps,
            responsivenessRPM: effectiveRPM,
            downlinkRPM: dlRPM,
            uplinkRPM: ulRPM,
            idleLatencyMs: baseRTT,
            interfaceName: iface,
            dlFlows: dlFlows,
            ulFlows: ulFlows
        )
    }

    static func runNetworkQualityTest(
        sequential: Bool,
        onProcessStarted: ((Process) -> Void)? = nil
    ) -> (result: SpeedTestResult?, errorMessage: String?) {
        let toolPath = "/usr/bin/networkQuality"
        guard FileManager.default.isExecutableFile(atPath: toolPath) else {
            return (nil, "Utilitas bawaan /usr/bin/networkQuality tidak ditemukan di macOS ini.")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: toolPath)
        process.arguments = sequential ? ["-c", "-s", "-M", "25"] : ["-c", "-M", "20"]

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
            onProcessStarted?(process)
        } catch {
            return (nil, "Gagal memulai uji kecepatan: \(error.localizedDescription)")
        }

        if sem.wait(timeout: .now() + 35.0) == .timedOut {
            process.terminate()
            return (nil, "Uji kecepatan melebihi batas waktu 35 detik. Coba lagi saat koneksi lebih stabil.")
        }

        if process.terminationReason == .uncaughtSignal {
            return (nil, "Uji kecepatan dibatalkan.")
        }

        let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        if let parsed = parseNetworkQualityJSON(outData, modeLabel: sequential ? "Berurutan" : "Paralel") {
            return (parsed, nil)
        }

        let errText = String(data: stderrPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !errText.isEmpty {
            return (nil, "Uji jaringan gagal: \(errText)")
        }
        return (nil, "Tidak dapat membaca hasil uji jaringan. Pastikan MacBook terhubung ke internet.")
    }

    // MARK: - v5.0 Network Doctor, DNS Benchmark & Flush DNS

    static func parseGatewayFromRouteOutput(_ output: String) -> String? {
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("gateway:") {
                let value = line.replacingOccurrences(of: "gateway:", with: "").trimmingCharacters(in: .whitespaces)
                if !value.isEmpty { return value }
            }
        }
        return nil
    }

    static func parseDNSServersFromScutil(_ output: String) -> [String] {
        var servers: [String] = []
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("nameserver["), let colon = line.range(of: ":") {
                let ip = line[colon.upperBound...].trimmingCharacters(in: .whitespaces)
                if !ip.isEmpty && !servers.contains(ip) {
                    servers.append(ip)
                }
            }
        }
        return servers
    }

    static func parseDigQueryTimeMs(_ output: String) -> Double? {
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.contains("Query time:") {
                let after = line.components(separatedBy: "Query time:").last ?? ""
                let num = after.trimmingCharacters(in: .whitespaces).prefix { $0.isNumber || $0 == "." }
                if let val = Double(num) {
                    return val
                }
            }
        }
        return nil
    }

    private static func runQuickCommand(path: String, args: [String], timeout: TimeInterval = 3.0) -> (status: Int32, output: String) {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            return (-1, "")
        }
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
            return (-1, "")
        }
        if sem.wait(timeout: .now() + timeout) == .timedOut {
            proc.terminate()
            return (-2, "")
        }
        let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return (proc.terminationStatus, text)
    }

    static func detectDefaultGateway() -> String? {
        let res = runQuickCommand(path: "/sbin/route", args: ["-n", "get", "default"], timeout: 2.0)
        guard res.status == 0 else { return nil }
        return parseGatewayFromRouteOutput(res.output)
    }

    static func detectCurrentDNSServers() -> [String] {
        let res = runQuickCommand(path: "/usr/sbin/scutil", args: ["--dns"], timeout: 2.0)
        guard res.status == 0 else { return [] }
        return Array(parseDNSServersFromScutil(res.output).prefix(4))
    }

    static func measureDNSLookupMs(domain: String = "apple.com", server: String?) -> Double? {
        var args = ["+tries=1", "+time=2", "+stats"]
        if let server, !server.isEmpty {
            args.append("@\(server)")
        }
        args.append(domain)
        let res = runQuickCommand(path: "/usr/bin/dig", args: args, timeout: 3.0)
        guard res.status == 0 else { return nil }
        return parseDigQueryTimeMs(res.output)
    }

    static func runNetworkDoctor() -> NetworkDoctorReport {
        let gatewayIP = detectDefaultGateway()
        let gatewayPing = gatewayIP.flatMap { measurePingMs(host: $0) }
        let internetPing = measurePingMs(host: "1.1.1.1")
        let currentDNS = detectCurrentDNSServers()

        let systemDNSLabel = currentDNS.first.map { "DNS Sistem (\($0))" } ?? "DNS Sistem (ISP)"
        let targets: [(id: String, name: String, server: String?, isSystem: Bool)] = [
            ("sys", systemDNSLabel, nil, true),
            ("cf", "Cloudflare (1.1.1.1)", "1.1.1.1", false),
            ("gg", "Google (8.8.8.8)", "8.8.8.8", false),
            ("q9", "Quad9 (9.9.9.9)", "9.9.9.9", false)
        ]

        var rawItems: [(id: String, name: String, server: String?, isSystem: Bool, latency: Double?)] = []
        for t in targets {
            let ms = measureDNSLookupMs(domain: "apple.com", server: t.server)
            rawItems.append((t.id, t.name, t.server, t.isSystem, ms))
        }

        let fastestLatency = rawItems.compactMap(\.latency).min()
        let benchmarks: [DNSBenchmarkItem] = rawItems.map { item in
            let isFastest = (item.latency != nil && fastestLatency != nil && abs(item.latency! - fastestLatency!) < 0.01)
            return DNSBenchmarkItem(
                id: item.id,
                name: item.name,
                serverIP: item.server,
                latencyMs: item.latency,
                isCurrentSystem: item.isSystem,
                isFastest: isFastest
            )
        }

        let sysDNS = benchmarks.first(where: { $0.isCurrentSystem })?.latencyMs
        let bestAlt = benchmarks.filter { !$0.isCurrentSystem && $0.latencyMs != nil }.min(by: { ($0.latencyMs ?? 9999) < ($1.latencyMs ?? 9999) })

        let title: String
        let detail: String
        let level: HealthLevel

        if internetPing == nil && fastestLatency == nil {
            title = "Koneksi Internet Tidak Terjangkau"
            detail = "Ping ke 1.1.1.1 dan DNS lookup gagal. Periksa koneksi Wi-Fi, hotspot, atau kabel jaringan."
            level = .critical
        } else if let gw = gatewayPing, gw >= 25.0 {
            title = "Hambatan di Wi-Fi / Router Lokal"
            detail = String(format: "Latensi ke router lokal tinggi (%.1f ms). Coba pindah ke jaringan 5 GHz atau dekati router.", gw)
            level = .warning
        } else if let sysMs = sysDNS, let alt = bestAlt, let altMs = alt.latencyMs, (sysMs - altMs) >= 25.0 {
            title = "DNS Sistem Lebih Lambat dari Alternatif"
            detail = String(format: "DNS saat ini %.0f ms vs %@ %.0f ms. Ganti DNS ke opsi tercepat atau flush cache.", sysMs, alt.name, altMs)
            level = .warning
        } else {
            title = "Jalur Jaringan & DNS Sehat"
            detail = "Latensi router lokal, internet, dan resolusi DNS berada di rentang responsif."
            level = .healthy
        }

        return NetworkDoctorReport(
            timestamp: Date(),
            gatewayIP: gatewayIP,
            gatewayPingMs: gatewayPing,
            internetPingMs: internetPing,
            currentDNSServers: currentDNS,
            dnsBenchmarks: benchmarks,
            diagnosisTitle: title,
            diagnosisDetail: detail,
            diagnosisLevel: level
        )
    }

    static func flushDNSCache() -> (success: Bool, message: String) {
        let flushRes = runQuickCommand(path: "/usr/bin/dscacheutil", args: ["-flushcache"], timeout: 3.0)
        _ = runQuickCommand(path: "/usr/bin/killall", args: ["-HUP", "mDNSResponder"], timeout: 2.0)
        if flushRes.status == 0 {
            return (true, "Cache DNS pengguna berhasil dibersihkan. Koneksi baru akan mengambil rute DNS segar.")
        }
        return (false, "Sebagian reset DNS membutuhkan izin administrator (dscacheutil keluar dengan status \(flushRes.status)).")
    }
}

final class SpeedTestHistoryStore {
    let baseDirectory: URL
    let jsonURL: URL
    private let maxEntries = 12

    init(baseDirectory: URL? = nil) {
        if let customDir = baseDirectory {
            self.baseDirectory = customDir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        self.jsonURL = self.baseDirectory.appendingPathComponent("speedtest_history.json")
        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
    }

    func loadHistory() -> [SpeedTestResult] {
        guard let data = try? Data(contentsOf: jsonURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([SpeedTestResult].self, from: data)) ?? []
    }

    @discardableResult
    func recordResult(_ result: SpeedTestResult) -> [SpeedTestResult] {
        var list = loadHistory()
        list.insert(result, at: 0)
        if list.count > maxEntries {
            list = Array(list.prefix(maxEntries))
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(list) {
            try? data.write(to: jsonURL, options: .atomic)
        }
        return list
    }
}
