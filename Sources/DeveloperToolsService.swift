import Foundation

struct DeveloperToolsService {
    static func fetchListeningPorts() -> [ListeningPortItem] {
        fetchListeningPortsWithResult().ports
    }

    static func fetchListeningPortsWithResult() -> (ports: [ListeningPortItem], errorMessage: String?) {
        let lsofPath = "/usr/sbin/lsof"
        guard FileManager.default.isExecutableFile(atPath: lsofPath) else {
            return ([], "Perintah lsof tidak tersedia di /usr/sbin/lsof.")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: lsofPath)
        process.arguments = ["-iTCP", "-sTCP:LISTEN", "-n", "-P"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        let semaphore = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in semaphore.signal() }

        do {
            try process.run()
        } catch {
            return ([], "Gagal menjalankan pemindaian port: \(error.localizedDescription)")
        }

        if semaphore.wait(timeout: .now() + 3.0) == .timedOut {
            process.terminate()
            return ([], "Pemindaian port melebihi batas waktu (timeout).")
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: data, encoding: .utf8) else {
            return ([], "Gagal membaca output pemindaian port.")
        }

        let devPorts: Set<Int> = [3000, 3001, 3002, 4000, 4200, 4321, 5000, 5173, 5174, 5432, 6379, 8000, 8080, 8081, 8888, 9000, 9090, 27017]
        let devProcHints = ["node", "python", "ruby", "go", "java", "vite", "next", "docker", "postgres", "redis", "uvicorn", "bun", "deno", "php", "cargo"]

        var seen = Set<String>()
        var items: [ListeningPortItem] = []

        for line in output.components(separatedBy: .newlines).dropFirst() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }

            let parts = trimmed.split(whereSeparator: { $0.isWhitespace })
            guard parts.count >= 9 else { continue }

            let rawCmd = String(parts[0]).replacingOccurrences(of: "\\x20", with: " ")
            guard let pid = Int32(parts[1]) else { continue }

            // NAME column is usually second to last ("*:3000") followed by "(LISTEN)"
            let nameField = String(parts[parts.count - 2])
            guard let colonIdx = nameField.lastIndex(of: ":") else { continue }
            let portStr = String(nameField[nameField.index(after: colonIdx)...])
            guard let port = Int(portStr) else { continue }
            let address = String(nameField[..<colonIdx])

            let key = "\(pid)-\(port)"
            if seen.contains(key) { continue }
            seen.insert(key)

            let lowerCmd = rawCmd.lowercased()
            let isDev = devPorts.contains(port) || devProcHints.contains { lowerCmd.contains($0) }

            items.append(
                ListeningPortItem(
                    pid: pid,
                    processName: rawCmd,
                    port: port,
                    address: address,
                    isCommonDevPort: isDev
                )
            )
        }

        return (items.sorted {
            if $0.isCommonDevPort != $1.isCommonDevPort {
                return $0.isCommonDevPort && !$1.isCommonDevPort
            }
            return $0.port < $1.port
        }, nil)
    }

    static func fetchDockerDiskUsage() -> DockerStatusSnapshot {
        let candidates = [
            "/usr/local/bin/docker",
            "/opt/homebrew/bin/docker",
            "/Applications/Docker.app/Contents/Resources/bin/docker"
        ]
        let fm = FileManager.default
        guard let dockerPath = candidates.first(where: { fm.isExecutableFile(atPath: $0) }) else {
            return DockerStatusSnapshot(
                isAvailable: false,
                isDaemonRunning: false,
                rows: [],
                message: "CLI Docker tidak ditemukan di sistem."
            )
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: dockerPath)
        process.arguments = ["system", "df", "--format", "{{json .}}"]

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        let semaphore = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in semaphore.signal() }

        do {
            try process.run()
        } catch {
            return DockerStatusSnapshot(
                isAvailable: true,
                isDaemonRunning: false,
                rows: [],
                message: "Gagal menjalankan Docker CLI: \(error.localizedDescription)"
            )
        }

        if semaphore.wait(timeout: .now() + 3.5) == .timedOut {
            process.terminate()
            return DockerStatusSnapshot(
                isAvailable: true,
                isDaemonRunning: false,
                rows: [],
                message: "Docker tidak merespons (timeout). Pastikan Docker Desktop aktif."
            )
        }

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()

        if process.terminationStatus != 0 {
            let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let msg = errText.isEmpty
                ? "Docker daemon sedang tidak aktif. Buka Docker Desktop untuk melihat detail."
                : "Docker daemon tidak aktif (\(errText.components(separatedBy: .newlines).first ?? ""))."
            return DockerStatusSnapshot(
                isAvailable: true,
                isDaemonRunning: false,
                rows: [],
                message: msg
            )
        }

        guard let output = String(data: outData, encoding: .utf8) else {
            return DockerStatusSnapshot(isAvailable: true, isDaemonRunning: true, rows: [], message: nil)
        }

        struct RawRow: Decodable {
            let typeName: String
            let TotalCount: String
            let Active: String
            let Size: String
            let Reclaimable: String

            enum CodingKeys: String, CodingKey {
                case typeName = "Type"
                case TotalCount
                case Active
                case Size
                case Reclaimable
            }
        }

        var rows: [DockerDiskRow] = []
        for line in output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let lineData = trimmed.data(using: .utf8) else { continue }
            if let decoded = try? JSONDecoder().decode(RawRow.self, from: lineData) {
                rows.append(
                    DockerDiskRow(
                        typeName: decoded.typeName,
                        totalCount: decoded.TotalCount,
                        activeCount: decoded.Active,
                        sizeText: decoded.Size,
                        reclaimableText: decoded.Reclaimable
                    )
                )
            }
        }

        return DockerStatusSnapshot(
            isAvailable: true,
            isDaemonRunning: true,
            rows: rows,
            message: nil
        )
    }

    static func isSafeToKillProcess(pid: Int32, processName: String) -> Bool {
        if pid <= 1 || pid == ProcessInfo.processInfo.processIdentifier {
            return false
        }
        let lower = processName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let protected: Set<String> = [
            "launchd", "windowserver", "controlcenter", "controlce",
            "loginwindow", "finder", "dock", "systemuiserver",
            "kernel_task", "macpulse", "coreaudiod", "bluetoothd"
        ]
        return !protected.contains(lower)
    }

    static func terminateProcessSafely(pid: Int32, processName: String) -> (success: Bool, message: String) {
        guard isSafeToKillProcess(pid: pid, processName: processName) else {
            return (false, "Proses sistem \(processName) dilindungi dan tidak dapat dihentikan.")
        }
        if Darwin.kill(pid, SIGTERM) == 0 {
            return (true, "Sinyal SIGTERM dikirim ke \(processName) (PID \(pid)).")
        }
        let errCode = errno
        return (false, "Gagal menghentikan \(processName) (kode error \(errCode)).")
    }

    static func fetchXcodeSimulators(timeBudget: TimeInterval = 4.0) -> XcodeSimulatorsSnapshot {
        let xcrunPath = "/usr/bin/xcrun"
        let fm = FileManager.default
        guard fm.isExecutableFile(atPath: xcrunPath) else {
            return XcodeSimulatorsSnapshot(
                isAvailable: false,
                simulators: [],
                totalBytes: 0,
                message: "Xcode / simctl tidak terpasang atau belum dikonfigurasi."
            )
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: xcrunPath)
        process.arguments = ["simctl", "list", "devices", "--json"]

        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = FileHandle.nullDevice

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
        } catch {
            return XcodeSimulatorsSnapshot(
                isAvailable: false,
                simulators: [],
                totalBytes: 0,
                message: "Xcode / simctl tidak terpasang atau belum dikonfigurasi."
            )
        }

        if sem.wait(timeout: .now() + min(3.0, timeBudget)) == .timedOut {
            process.terminate()
            return XcodeSimulatorsSnapshot(
                isAvailable: true,
                simulators: [],
                totalBytes: 0,
                message: "Pemeriksaan simulator melebihi batas waktu (timeout)."
            )
        }

        guard process.terminationStatus == 0 else {
            return XcodeSimulatorsSnapshot(
                isAvailable: false,
                simulators: [],
                totalBytes: 0,
                message: "Xcode / simctl tidak terpasang atau belum dikonfigurasi."
            )
        }

        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        struct SimctlOutput: Decodable {
            let devices: [String: [RawDevice]]
        }
        struct RawDevice: Decodable {
            let udid: String
            let name: String
            let state: String
            let isAvailable: Bool?
            let dataPath: String?
        }

        guard let parsed = try? JSONDecoder().decode(SimctlOutput.self, from: data) else {
            return XcodeSimulatorsSnapshot(
                isAvailable: true,
                simulators: [],
                totalBytes: 0,
                message: "Gagal membaca daftar simulator Xcode."
            )
        }

        let home = fm.homeDirectoryForCurrentUser.path
        let deadline = Date().addingTimeInterval(timeBudget)
        var list: [XcodeSimulatorItem] = []

        for (runtimeKey, devices) in parsed.devices {
            let runtimeLabel = runtimeKey
                .replacingOccurrences(of: "com.apple.CoreSimulator.SimRuntime.", with: "")
                .replacingOccurrences(of: "-", with: " ")

            for dev in devices {
                if Date() > deadline { break }
                let path = dev.dataPath ?? "\(home)/Library/Developer/CoreSimulator/Devices/\(dev.udid)/data"
                var sizeBytes: Int64 = 0
                if fm.fileExists(atPath: path) {
                    sizeBytes = DiskMonitorService.directoryAllocatedSize(
                        at: URL(fileURLWithPath: path, isDirectory: true),
                        timeBudget: 0.25
                    ).bytes
                }
                list.append(
                    XcodeSimulatorItem(
                        udid: dev.udid,
                        name: dev.name,
                        runtimeName: runtimeLabel,
                        state: dev.state,
                        isAvailable: dev.isAvailable ?? true,
                        dataPath: path,
                        sizeBytes: sizeBytes
                    )
                )
            }
        }

        let sorted = list.sorted { $0.sizeBytes > $1.sizeBytes }
        let total = sorted.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
        return XcodeSimulatorsSnapshot(
            isAvailable: true,
            simulators: sorted,
            totalBytes: total,
            message: nil
        )
    }

    static func deleteShutdownSimulator(udid: String) -> (success: Bool, message: String) {
        let xcrunPath = "/usr/bin/xcrun"
        guard FileManager.default.isExecutableFile(atPath: xcrunPath) else {
            return (false, "Perintah xcrun simctl tidak tersedia.")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: xcrunPath)
        process.arguments = ["simctl", "delete", udid]

        let errPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errPipe

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
        } catch {
            return (false, "Gagal menghapus simulator: \(error.localizedDescription)")
        }

        if sem.wait(timeout: .now() + 4.0) == .timedOut {
            process.terminate()
            return (false, "Penghapusan simulator melebihi batas waktu (timeout).")
        }

        if process.terminationStatus == 0 {
            return (true, "Simulator \(udid.prefix(8)) dihapus.")
        }
        let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (false, errText.isEmpty ? "Gagal menghapus simulator." : errText)
    }
}
