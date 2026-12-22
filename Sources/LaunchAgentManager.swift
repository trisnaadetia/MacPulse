import Foundation

final class LaunchAgentManager {
    private let label = "com.bitcorp.MacPulse"

    private var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist")
    }

    func isEnabled() -> Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    func setEnabled(_ enabled: Bool) throws {
        let fm = FileManager.default
        if enabled {
            let agentsDir = plistURL.deletingLastPathComponent()
            try fm.createDirectory(at: agentsDir, withIntermediateDirectories: true)

            let preferredAppExec = "/Applications/MacPulse.app/Contents/MacOS/MacPulse"
            let programArgs: [String]
            if fm.isExecutableFile(atPath: preferredAppExec) {
                programArgs = [preferredAppExec]
            } else if let execPath = Bundle.main.executablePath, fm.isExecutableFile(atPath: execPath) {
                programArgs = [execPath]
            } else {
                programArgs = ["/usr/bin/open", "-a", "MacPulse"]
            }

            let plist: [String: Any] = [
                "Label": label,
                "ProgramArguments": programArgs,
                "RunAtLoad": true,
                "KeepAlive": false,
                "LimitLoadToSessionType": "Aqua",
                "ProcessType": "Interactive"
            ]

            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            runLaunchctl(arguments: ["bootout", "gui/\(getuid())/\(label)"])
            try data.write(to: plistURL, options: .atomic)
            runLaunchctl(arguments: ["bootstrap", "gui/\(getuid())", plistURL.path])
        } else {
            runLaunchctl(arguments: ["bootout", "gui/\(getuid())/\(label)"])
            if fm.fileExists(atPath: plistURL.path) {
                try fm.removeItem(at: plistURL)
            }
        }
    }

    private func runLaunchctl(arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
        process.waitUntilExit()
    }
}
