import Foundation
import Darwin

struct StartupAgentService {
    static func isProtectedAgent(label: String, plistPath: String) -> Bool {
        let lowerLabel = label.lowercased()
        let canonical = URL(fileURLWithPath: plistPath).resolvingSymlinksInPath().standardizedFileURL.path
        if canonical.hasPrefix("/System") {
            return true
        }
        if lowerLabel.hasPrefix("com.apple.") || lowerLabel == "com.bitcorp.macpulse" {
            return true
        }
        return false
    }

    static func scanLaunchAgents() -> [LaunchAgentItem] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let uid = getuid()

        let loadedLabels = fetchLoadedLabels()
        let disabledLabels = fetchDisabledLabels(uid: uid)

        let directories: [(scope: LaunchAgentScope, path: String)] = [
            (.user, "\(home)/Library/LaunchAgents"),
            (.global, "/Library/LaunchAgents")
        ]

        var items: [LaunchAgentItem] = []

        for entry in directories {
            guard let files = try? fm.contentsOfDirectory(
                at: URL(fileURLWithPath: entry.path, isDirectory: true),
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for fileURL in files where fileURL.pathExtension.lowercased() == "plist" {
                guard let dict = NSDictionary(contentsOf: fileURL) else { continue }
                let label = (dict["Label"] as? String) ?? fileURL.deletingPathExtension().lastPathComponent
                let program = (dict["Program"] as? String)
                    ?? (dict["ProgramArguments"] as? [String])?.first
                    ?? "-"
                let runAtLoad = (dict["RunAtLoad"] as? Bool) ?? false
                let plistDisabled = (dict["Disabled"] as? Bool) ?? false

                let isLoaded = loadedLabels.contains(label)
                let isDisabled = disabledLabels.contains(label) || (plistDisabled && !isLoaded)
                let protected = isProtectedAgent(label: label, plistPath: fileURL.path)
                let canToggle = (entry.scope == .user) && !protected

                items.append(
                    LaunchAgentItem(
                        label: label,
                        programSummary: program,
                        plistPath: fileURL.path,
                        scope: entry.scope,
                        isLoaded: isLoaded,
                        isDisabled: isDisabled,
                        runAtLoad: runAtLoad,
                        canToggle: canToggle,
                        isProtected: protected
                    )
                )
            }
        }

        return items.sorted { a, b in
            if a.scope != b.scope {
                return a.scope == .user && b.scope == .global
            }
            if a.isLoaded != b.isLoaded {
                return a.isLoaded && !b.isLoaded
            }
            return a.label.localizedCaseInsensitiveCompare(b.label) == .orderedAscending
        }
    }

    static func setUserAgentEnabled(_ item: LaunchAgentItem, enabled: Bool) -> (success: Bool, message: String) {
        guard item.scope == .user, item.canToggle, !item.isProtected else {
            return (false, "Agen ini dilindungi sistem dan tidak dapat diubah dari MacPulse.")
        }

        let uid = getuid()
        let serviceTarget = "gui/\(uid)/\(item.label)"
        let domainTarget = "gui/\(uid)"

        if enabled {
            let r1 = runLaunchctl(["enable", serviceTarget])
            let r2 = runLaunchctl(["bootstrap", domainTarget, item.plistPath])
            if r1.status == 0 || r2.status == 0 {
                return (true, "Agen \(item.label) diaktifkan.")
            }
            let detail = r2.error.isEmpty ? r1.error : r2.error
            return (false, "Gagal mengaktifkan \(item.label): \(detail)")
        } else {
            let r1 = runLaunchctl(["bootout", domainTarget, item.plistPath])
            let r2 = runLaunchctl(["disable", serviceTarget])
            if r1.status == 0 || r2.status == 0 {
                return (true, "Agen \(item.label) dinonaktifkan.")
            }
            let detail = r2.error.isEmpty ? r1.error : r2.error
            return (false, "Gagal menonaktifkan \(item.label): \(detail)")
        }
    }

    private static func fetchLoadedLabels() -> Set<String> {
        let res = runLaunchctl(["list"])
        guard res.status == 0 else { return [] }
        var labels = Set<String>()
        for line in res.output.components(separatedBy: .newlines).dropFirst() {
            let parts = line.split(whereSeparator: { $0.isWhitespace })
            if parts.count >= 3 {
                labels.insert(String(parts[2]))
            }
        }
        return labels
    }

    private static func fetchDisabledLabels(uid: uid_t) -> Set<String> {
        let res = runLaunchctl(["print-disabled", "gui/\(uid)"])
        guard res.status == 0 else { return [] }
        var disabled = Set<String>()
        for line in res.output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("=> disabled") || trimmed.contains("=> true") {
                if let firstQuote = trimmed.firstIndex(of: "\"") {
                    let afterFirst = trimmed.index(after: firstQuote)
                    if let secondQuote = trimmed[afterFirst...].firstIndex(of: "\"") {
                        disabled.insert(String(trimmed[afterFirst..<secondQuote]))
                    }
                }
            }
        }
        return disabled
    }

    private static func runLaunchctl(_ arguments: [String]) -> (status: Int32, output: String, error: String) {
        let launchctlPath = "/bin/launchctl"
        guard FileManager.default.isExecutableFile(atPath: launchctlPath) else {
            return (1, "", "launchctl tidak tersedia.")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchctlPath)
        process.arguments = arguments

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }

        do {
            try process.run()
        } catch {
            return (1, "", error.localizedDescription)
        }

        if sem.wait(timeout: .now() + 2.5) == .timedOut {
            process.terminate()
            return (1, "", "Timeout menjalankan launchctl")
        }

        let outStr = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let errStr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (process.terminationStatus, outStr, errStr)
    }
}
