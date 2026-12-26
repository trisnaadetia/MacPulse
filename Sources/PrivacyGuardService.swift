import AppKit
import CoreAudio
import CoreMediaIO
import Foundation

struct PrivacyGuardService {
    private static let mediaAppKeywords: [String] = [
        "zoom", "facetime", "microsoft teams", "teams", "obs", "discord",
        "loom", "quicktime player", "photo booth", "webex", "google chrome",
        "safari", "arc", "brave browser"
    ]

    static func isAnyMicrophoneActive() -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            &dataSize
        ) == noErr, dataSize > 0 else {
            return false
        }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var devices = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            &dataSize,
            &devices
        ) == noErr else {
            return false
        }

        for deviceID in devices {
            // Confirm device has at least one input stream
            var streamAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreams,
                mScope: kAudioObjectPropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            var streamSize: UInt32 = 0
            let hasInput = AudioObjectGetPropertyDataSize(deviceID, &streamAddr, 0, nil, &streamSize) == noErr && streamSize > 0
            guard hasInput else { continue }

            var runAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                mScope: kAudioObjectPropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            var isRunning: UInt32 = 0
            var runSize = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(deviceID, &runAddr, 0, nil, &runSize, &isRunning) == noErr && isRunning != 0 {
                return true
            }
        }
        return false
    }

    static func isAnyCameraActive() -> Bool {
        var addr = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        var dataSize: UInt32 = 0
        var usedSize: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(
            CMIOObjectID(kCMIOObjectSystemObject),
            &addr,
            0,
            nil,
            &dataSize
        ) == kCMIOHardwareNoError, dataSize > 0 else {
            return false
        }

        let count = Int(dataSize) / MemoryLayout<CMIODeviceID>.size
        var devices = [CMIODeviceID](repeating: 0, count: count)
        guard CMIOObjectGetPropertyData(
            CMIOObjectID(kCMIOObjectSystemObject),
            &addr,
            0,
            nil,
            dataSize,
            &usedSize,
            &devices
        ) == kCMIOHardwareNoError else {
            return false
        }

        for deviceID in devices {
            var runAddr = CMIOObjectPropertyAddress(
                mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
                mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeWildcard),
                mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementWildcard)
            )
            var isRunning: UInt32 = 0
            var rUsed: UInt32 = 0
            if CMIOObjectGetPropertyData(
                deviceID,
                &runAddr,
                0,
                nil,
                UInt32(MemoryLayout<UInt32>.size),
                &rUsed,
                &isRunning
            ) == kCMIOHardwareNoError && isRunning != 0 {
                return true
            }
        }
        return false
    }

    static func detectCandidateMediaApps() -> [String] {
        var names: [String] = []
        for app in NSWorkspace.shared.runningApplications {
            guard let name = app.localizedName, !name.isEmpty else { continue }
            let lower = name.lowercased()
            if mediaAppKeywords.contains(where: { lower.contains($0) }) && !names.contains(name) {
                names.append(name)
            }
        }
        return Array(names.prefix(6))
    }

    static func fetchLiveMediaStatus(
        countdownSeconds: Int?,
        hasSensitivePattern: Bool,
        autoClearedCount: Int
    ) -> PrivacyLiveStatus {
        let mic = isAnyMicrophoneActive()
        let cam = isAnyCameraActive()
        let apps = (mic || cam) ? detectCandidateMediaApps() : []
        return PrivacyLiveStatus(
            timestamp: Date(),
            isMicrophoneActive: mic,
            isCameraActive: cam,
            activeMediaApps: apps,
            clipboardCountdownSeconds: countdownSeconds,
            clipboardHasSensitivePattern: hasSensitivePattern,
            clipboardAutoClearedCount: autoClearedCount
        )
    }

    /// Pure in-memory heuristic to detect passwords/API tokens. Never logs or persists input text.
    static func looksLikeSensitiveSecret(_ rawText: String) -> Bool {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 16 && text.count <= 4096 else { return false }

        let prefixes = ["sk-", "ghp_", "gho_", "github_pat_", "AKIA", "Bearer ", "-----BEGIN ", "xoxb-", "AIza"]
        for p in prefixes {
            if text.hasPrefix(p) || (p == "-----BEGIN " && text.contains("PRIVATE KEY-----")) {
                return true
            }
        }

        // JWT pattern (three dot-separated base64url segments starting with eyJ)
        if text.hasPrefix("eyJ") && !text.contains(" ") {
            let parts = text.split(separator: ".")
            if parts.count == 3 && parts.allSatisfy({ $0.count >= 10 }) {
                return true
            }
        }

        // Single high-entropy token (24..256 chars, no whitespace, not a normal URL)
        let lower = text.lowercased()
        if text.count >= 24 && text.count <= 256 &&
            !text.contains(where: { $0.isWhitespace }) &&
            !lower.hasPrefix("http://") && !lower.hasPrefix("https://") && !lower.hasPrefix("/") {
            var hasLetter = false
            var hasDigit = false
            var distinct = Set<Character>()
            for ch in text {
                if ch.isLetter { hasLetter = true }
                if ch.isNumber { hasDigit = true }
                distinct.insert(ch)
            }
            if hasLetter && hasDigit && distinct.count >= 10 {
                return true
            }
        }

        return false
    }
}

final class ClipboardAutoClearMonitor {
    private var lastChangeCount: Int
    private var expiresAt: Date? = nil
    private(set) var hasSensitivePattern: Bool = false
    private(set) var autoClearedCount: Int = 0

    init(initialChangeCount: Int = NSPasteboard.general.changeCount) {
        self.lastChangeCount = initialChangeCount
    }

    var remainingSeconds: Int? {
        guard let exp = expiresAt else { return nil }
        return max(0, Int(ceil(exp.timeIntervalSinceNow)))
    }

    func remainingSeconds(at now: Date) -> Int? {
        guard let exp = expiresAt else { return nil }
        return max(0, Int(ceil(exp.timeIntervalSince(now))))
    }

    /// Evaluates simulated text directly (used by self-tests without touching system pasteboard).
    func evaluateSimulatedText(_ text: String, now: Date, settings: MacPulseSettings) -> Bool {
        guard settings.autoClearClipboardEnabled, !text.isEmpty else {
            expiresAt = nil
            hasSensitivePattern = false
            return false
        }
        let sensitive = PrivacyGuardService.looksLikeSensitiveSecret(text)
        hasSensitivePattern = sensitive
        if !settings.autoClearClipboardSecretsOnly || sensitive {
            expiresAt = now.addingTimeInterval(TimeInterval(max(1, settings.autoClearClipboardMinutes) * 60))
            return true
        } else {
            expiresAt = nil
            return false
        }
    }

    func tick(now: Date = Date(), settings: MacPulseSettings) -> (didAutoClear: Bool, countdown: Int?, isSensitive: Bool) {
        guard settings.autoClearClipboardEnabled else {
            expiresAt = nil
            hasSensitivePattern = false
            return (false, nil, false)
        }

        let pb = NSPasteboard.general
        if pb.changeCount != lastChangeCount {
            lastChangeCount = pb.changeCount
            if let text = pb.string(forType: .string), !text.isEmpty {
                let sensitive = PrivacyGuardService.looksLikeSensitiveSecret(text)
                hasSensitivePattern = sensitive
                if !settings.autoClearClipboardSecretsOnly || sensitive {
                    expiresAt = now.addingTimeInterval(TimeInterval(max(1, settings.autoClearClipboardMinutes) * 60))
                } else {
                    expiresAt = nil
                }
            } else {
                hasSensitivePattern = false
                expiresAt = nil
            }
        }

        if let exp = expiresAt, now >= exp {
            pb.clearContents()
            lastChangeCount = pb.changeCount
            expiresAt = nil
            hasSensitivePattern = false
            autoClearedCount += 1
            return (true, nil, false)
        }

        return (false, remainingSeconds(at: now), hasSensitivePattern)
    }

    func clearNow() {
        let pb = NSPasteboard.general
        pb.clearContents()
        lastChangeCount = pb.changeCount
        expiresAt = nil
        hasSensitivePattern = false
        autoClearedCount += 1
    }
}
