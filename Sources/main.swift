import Foundation
import AppKit
import SwiftUI

if CommandLine.arguments.contains("--self-test") {
    let start = Date()
    let disk = DiskMonitorService.fetchDiskSnapshot()
    let folders = DiskMonitorService.scanTrackedFolders(previousSizes: [:])
    let mem = MemoryMonitorService.fetchMemorySnapshot()
    let telemetry = SystemTelemetryService.shared
    _ = telemetry.sampleCPU()
    _ = telemetry.sampleNetwork()
    _ = telemetry.sampleDiskIO()
    usleep(120_000)
    let cpu = telemetry.sampleCPU()
    let net = telemetry.sampleNetwork()
    let diskIO = telemetry.sampleDiskIO()
    let procs = telemetry.fetchProcessesWithCPU(limit: 10)
    let batt = BatteryMonitorService.fetchBatterySnapshot()
    let ports = DeveloperToolsService.fetchListeningPorts()
    let explorerHome = StorageExplorerService.scanDirectoryChildren(
        at: FileManager.default.homeDirectoryForCurrentUser.path,
        totalBudget: 2.0
    )

    // Safety guard verification for Move-to-Trash
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let guardRoot = !StorageExplorerService.isSafeToTrash(path: "/")
    let guardSystem = !StorageExplorerService.isSafeToTrash(path: "/System")
    let guardHome = !StorageExplorerService.isSafeToTrash(path: home)
    let guardDesktop = !StorageExplorerService.isSafeToTrash(path: "\(home)/Desktop")
    let guardLibrary = !StorageExplorerService.isSafeToTrash(path: "\(home)/Library")
    let guardSafeFile = StorageExplorerService.isSafeToTrash(path: "\(home)/Downloads/sample-installer.dmg")
    let trashGuardsPassed = guardRoot && guardSystem && guardHome && guardDesktop && guardLibrary && guardSafeFile

    let guardSystemApp = !CleanerService.isSafeAppBundleToTrash(path: "/System/Applications/Safari.app")
    let guardSelfApp = !CleanerService.isSafeAppBundleToTrash(path: "/Applications/MacPulse.app")
    let guardUserApp = CleanerService.isSafeAppBundleToTrash(path: "/Applications/DemoUserApp.app")
    let protectedSystemTrashRejected = !CleanerService.moveCleanupItemToTrashWithFallback(
        CleanupItem(title: "Safari.app", subtitle: "System", categoryLabel: "Aplikasi", path: "/System/Applications/Safari.app", sizeBytes: 1, modifiedAt: nil, isStale30Days: false, isAppBundle: true, canMoveToTrash: false)
    ).success
    let _ = CleanerService.requiresAdminPrivilegeToTrash(path: "/Applications")
    let appBundleGuardsPassed = guardSystemApp && guardSelfApp && guardUserApp && protectedSystemTrashRejected

    let devCleanup = CleanerService.scanSmartDevCleanup(timeBudget: 2.0)
    let installedApps = CleanerService.scanInstalledApps(timeBudget: 2.0)
    let orphanData = CleanerService.scanOrphanedAppData(timeBudget: 2.0)
    let treemapTiles = StorageTreemapView.layoutTiles(entries: explorerHome, in: CGSize(width: 680, height: 340))
    let treemapValid = !treemapTiles.isEmpty && treemapTiles.allSatisfy {
        !$0.rect.width.isNaN && !$0.rect.height.isNaN && $0.rect.width > 0 && $0.rect.height > 0
    }
    let menuBarPreviewSample = MainActor.assumeIsolated {
        let previewVM = MacPulseViewModel.makePreviewInstance(
            diskSnapshot: disk,
            folders: folders,
            memorySnapshot: mem,
            topProcesses: [],
            batterySnapshot: batt,
            tab: .overview
        )
        return previewVM.formattedMenuBarTitle()
    }

    let awake = AwakeService()
    let awakeActivated = awake.activate(mode: .systemOnly, reason: "MacPulse Self-Test")
    let awakeWasActive = awake.isActive
    awake.deactivate()
    let awakeAfterStop = awake.isActive

    let tempDir = URL(fileURLWithPath: "/tmp/macpulse-selftest-\(UUID().uuidString)", isDirectory: true)
    let store = HistoryStore(baseDirectory: tempDir)
    let recorded = store.recordIfNeeded(snapshot: disk, folders: folders, force: true)
    let loaded = store.loadEntries()
    let csvExists = FileManager.default.fileExists(atPath: store.csvURL.path)

    let focusStore = FocusHistoryStore(baseDirectory: tempDir)
    let focusRecs = focusStore.recordSession(label: "Fokus Uji", durationMinutes: 25)
    let focusLoaded = focusStore.loadSessions()

    let startupAgentGuardPassed = StartupAgentService.isProtectedAgent(label: "com.apple.Finder", plistPath: "/System/Library/LaunchAgents/com.apple.Finder.plist")
        && StartupAgentService.isProtectedAgent(label: "com.bitcorp.MacPulse", plistPath: "\(home)/Library/LaunchAgents/com.bitcorp.MacPulse.plist")
        && !StartupAgentService.isProtectedAgent(label: "com.example.useragent", plistPath: "\(home)/Library/LaunchAgents/com.example.useragent.plist")

    let killPortGuardPassed = !DeveloperToolsService.isSafeToKillProcess(pid: 1, processName: "launchd")
        && !DeveloperToolsService.isSafeToKillProcess(pid: ProcessInfo.processInfo.processIdentifier, processName: "MacPulse")
        && !DeveloperToolsService.isSafeToKillProcess(pid: 763, processName: "ControlCenter")
        && DeveloperToolsService.isSafeToKillProcess(pid: 99999, processName: "node")

    let dupTestDir = tempDir.appendingPathComponent("duptest", isDirectory: true)
    try? FileManager.default.createDirectory(at: dupTestDir, withIntermediateDirectories: true)
    let dupBytesA = Data(repeating: 0xAB, count: 1_200_000)
    let dupBytesB = Data(repeating: 0xCD, count: 1_200_000)
    try? dupBytesA.write(to: dupTestDir.appendingPathComponent("fileA.bin"))
    try? dupBytesA.write(to: dupTestDir.appendingPathComponent("fileA_copy.bin"))
    try? dupBytesB.write(to: dupTestDir.appendingPathComponent("fileB.bin"))
    let dupGroupsTest = DuplicateFinderService.scanDuplicates(roots: [dupTestDir.path], minSizeBytes: 1_000_000, timeBudget: 3.0)
    let duplicateFinderTestPassed = (dupGroupsTest.count == 1 && dupGroupsTest[0].files.count == 2)

    let snapStore = FolderSnapshotStore(baseDirectory: tempDir)
    let baseDisk = DiskSnapshot(timestamp: Date().addingTimeInterval(-3600), totalBytes: 245_000_000_000, rawFreeBytes: 35_000_000_000, importantAvailableBytes: 35_000_000_000, usedBytes: 210_000_000_000, purgeableBytes: 0, usedPercent: 85.7, apfsSnapshotCount: 0, apfsSnapshots: [])
    let nextDisk = DiskSnapshot(timestamp: Date(), totalBytes: 245_000_000_000, rawFreeBytes: 34_800_000_000, importantAvailableBytes: 34_800_000_000, usedBytes: 210_200_000_000, purgeableBytes: 0, usedPercent: 85.8, apfsSnapshotCount: 0, apfsSnapshots: [])
    let testFolderA = FolderItem(name: "Cache Uji", path: "\(home)/Library/Caches/Test", category: .cache, sizeBytes: 1_000_000_000, deltaBytes: 0, safetyNote: "", isPartialScan: false, subfolders: [])
    let testFolderB = FolderItem(name: "Cache Uji", path: "\(home)/Library/Caches/Test", category: .cache, sizeBytes: 1_200_000_000, deltaBytes: 200_000_000, safetyNote: "", isPartialScan: false, subfolders: [])
    let snaps1 = snapStore.recordSnapshot(disk: baseDisk, folders: [testFolderA], force: true)
    let snaps2 = snapStore.recordSnapshot(disk: nextDisk, folders: [testFolderB], force: true)
    let snapDiff = (snaps1.count >= 1 && snaps2.count >= 2) ? FolderSnapshotStore.computeDiff(baseline: snaps2[0], current: snaps2[1]) : (netDiskDelta: 0, items: [])
    let snapshotDiffTestPassed = (snapDiff.netDiskDelta == 200_000_000 && snapDiff.items.first?.deltaBytes == 200_000_000)

    let wifiSelfTest = NetworkInspectorService.fetchWiFiHealth(includePing: false)
    let procNetSelfTest = NetworkInspectorService.fetchProcessNetworkUsage(limit: 5)
    let launchAgentsCount = StartupAgentService.scanLaunchAgents().count

    let browserProfiles = BrowserCleanerService.scanBrowsers(timeBudget: 2.0)
    let browserTestPassed = (browserProfiles.count == BrowserKind.allCases.count)

    let junkGroups = SystemJunkService.scanSystemJunk(timeBudget: 2.0)
    let systemJunkSafePassed = junkGroups.flatMap(\.items).allSatisfy { StorageExplorerService.isSafeToTrash(path: $0.path) }

    let photoTestDir = tempDir.appendingPathComponent("phototest", isDirectory: true)
    try? FileManager.default.createDirectory(at: photoTestDir, withIntermediateDirectories: true)
    func writeSyntheticPhoto(url: URL, darkFlat: Bool) {
        let w = 160, h = 160
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        if darkFlat {
            ctx.setFillColor(CGColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 1.0))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        } else {
            ctx.setFillColor(CGColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1.0))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.setFillColor(CGColor(red: 0.12, green: 0.25, blue: 0.65, alpha: 1.0))
            for y in stride(from: 0, to: h, by: 16) {
                for x in stride(from: 0, to: w, by: 16) {
                    if ((x / 16 + y / 16) % 2) == 0 {
                        ctx.fill(CGRect(x: x, y: y, width: 16, height: 16))
                    }
                }
            }
        }
        guard let img = ctx.makeImage() else { return }
        let rep = NSBitmapImageRep(cgImage: img)
        // Repeat metadata comment or large TIFF/PNG payload so file size exceeds 20KB threshold cleanly
        if var png = rep.representation(using: .png, properties: [:]) {
            if png.count < 24_000 {
                png.append(Data(repeating: 0, count: 24_000 - png.count))
            }
            try? png.write(to: url)
        }
    }
    writeSyntheticPhoto(url: photoTestDir.appendingPathComponent("crisp_1.png"), darkFlat: false)
    writeSyntheticPhoto(url: photoTestDir.appendingPathComponent("crisp_2.png"), darkFlat: false)
    writeSyntheticPhoto(url: photoTestDir.appendingPathComponent("dark_flat.png"), darkFlat: true)
    let photoScanRes = PhotoAnalyzerService.scanPhotos(roots: [photoTestDir.path], timeBudget: 3.0, maxPhotos: 20)
    let photoAnalyzerTestPassed = (photoScanRes.scannedCount == 3 && !photoScanRes.similarGroups.isEmpty && photoScanRes.qualityIssues.contains(where: { $0.name == "dark_flat.png" }))

    // v3.0 Tests
    let tBase = Date()
    let tSnap1 = FolderTreeSnapshot(
        id: UUID(),
        timestamp: tBase.addingTimeInterval(-7200),
        totalUsedBytes: 210_000_000_000,
        freeBytes: 35_000_000_000,
        folders: [FolderSizeRecord(name: "Cache Uji", path: "\(home)/Library/Caches/Test", sizeBytes: 1_000_000_000)]
    )
    let tSnap2 = FolderTreeSnapshot(
        id: UUID(),
        timestamp: tBase.addingTimeInterval(-3600),
        totalUsedBytes: 210_200_000_000,
        freeBytes: 34_800_000_000,
        folders: [FolderSizeRecord(name: "Cache Uji", path: "\(home)/Library/Caches/Test", sizeBytes: 1_200_000_000)]
    )
    let tSnap3 = FolderTreeSnapshot(
        id: UUID(),
        timestamp: tBase,
        totalUsedBytes: 210_500_000_000,
        freeBytes: 34_500_000_000,
        folders: [FolderSizeRecord(name: "Cache Uji", path: "\(home)/Library/Caches/Test", sizeBytes: 1_500_000_000)]
    )
    let timelineRes = FolderSnapshotStore.computeTimeline(snapshots: [tSnap1, tSnap2, tSnap3], windowHours: 24.0)
    let storageTimelineTestPassed = (timelineRes.netDiskDelta == 500_000_000 && timelineRes.points.count == 3 && timelineRes.culprits.first?.name == "Cache Uji")

    let leakSamples: [Int32: [MemoryWatchdogService.Sample]] = [
        88123: [
            MemoryWatchdogService.Sample(timestamp: tBase.addingTimeInterval(-240), memoryBytes: 300_000_000, name: "LeakyApp", isUserApp: true),
            MemoryWatchdogService.Sample(timestamp: tBase.addingTimeInterval(-180), memoryBytes: 360_000_000, name: "LeakyApp", isUserApp: true),
            MemoryWatchdogService.Sample(timestamp: tBase.addingTimeInterval(-120), memoryBytes: 425_000_000, name: "LeakyApp", isUserApp: true),
            MemoryWatchdogService.Sample(timestamp: tBase.addingTimeInterval(-60), memoryBytes: 490_000_000, name: "LeakyApp", isUserApp: true),
            MemoryWatchdogService.Sample(timestamp: tBase, memoryBytes: 560_000_000, name: "LeakyApp", isUserApp: true)
        ]
    ]
    let leakSuspects = MemoryWatchdogService.analyzeSamples(leakSamples)
    let freezeSafetyPassed = !MemoryWatchdogService.isSafeToFreeze(pid: 1, processName: "launchd", isUserApp: false)
        && !MemoryWatchdogService.isSafeToFreeze(pid: 101, processName: "Finder", isUserApp: true)
        && !MemoryWatchdogService.isSafeToFreeze(pid: ProcessInfo.processInfo.processIdentifier, processName: "MacPulse", isUserApp: true)
        && MemoryWatchdogService.isSafeToFreeze(pid: 99999, processName: "LeakyApp", isUserApp: true)
    let memoryWatchdogTestPassed = (leakSuspects.count == 1 && leakSuspects[0].name == "LeakyApp" && freezeSafetyPassed)

    let prevNet: [String: (inBytes: Int64, outBytes: Int64)] = [
        "777-cloudd": (inBytes: 1_000_000, outBytes: 1_000_000)
    ]
    let currNet = [
        ProcessNetworkUsageItem(pid: 777, processName: "cloudd", bytesIn: 1_200_000, bytesOut: 3_000_000)
    ]
    let computedNet = NetworkInspectorService.computeProcessRates(previous: prevNet, current: currNet, elapsedSeconds: 2.0, frontmostPID: 123, hotspotMode: true)
    let liveNetworkRadarTestPassed = (computedNet.count == 1 && computedNet[0].uploadBytesPerSec >= 999_000 && computedNet[0].isSuspiciousBackground)

    let notchHUDGeometryTestPassed = MainActor.assumeIsolated {
        let frameNoNotch = NotchHUDController.computePanelFrame(screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900), panelSize: CGSize(width: 504, height: 134), hasNotch: false)
        let frameWithNotch = NotchHUDController.computePanelFrame(screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), panelSize: CGSize(width: 504, height: 146), hasNotch: true)
        let leakLabel = NotchHUDView.formatLeakBadgeText(name: "Code Helper (Renderer)", rateMBPerMinute: 28.4)
        return abs(frameNoNotch.midX - 720) < 1.0 && frameWithNotch.maxY == 982.0 && leakLabel.contains("+28 MB/m")
    }

    let meetingSettings = MacPulseSettings()
    let ctxMeeting = SmartContextService.detectContextProfile(
        runningAppNames: ["zoom.us", "Safari"],
        processes: [],
        battery: nil,
        memory: nil,
        settings: meetingSettings
    )
    let ctxCoding = SmartContextService.detectContextProfile(
        runningAppNames: ["Xcode", "Terminal"],
        processes: [],
        battery: nil,
        memory: nil,
        settings: meetingSettings
    )
    let lowBatt = BatterySnapshot(
        timestamp: tBase, isAvailable: true, chargePercent: 18, isCharging: false, isPluggedIn: false, isFullyCharged: false,
        watts: -18.0, voltageVolts: 11.4, amperageMA: -1500, cycleCount: 120, healthPercent: 98,
        designCapacityMah: 5000, maxCapacityMah: 4900, currentCapacityMah: 900,
        temperatureCelsius: 33.0, timeRemainingMinutes: 45, adapterWatts: nil, powerSourceName: "Battery Power"
    )
    let ctxBattery = SmartContextService.detectContextProfile(runningAppNames: ["Xcode"], processes: [], battery: lowBatt, memory: nil, settings: meetingSettings)
    let drainProcs = [
        ProcessMemoryItem(pid: 3001, name: "Google Chrome", bundleIdentifier: "com.google.Chrome", memoryBytes: 1_200_000_000, isUserApp: true, cpuPercent: 55.0)
    ]
    let drainItems = SmartContextService.estimateProcessBatteryDrains(battery: lowBatt, processes: drainProcs, totalCPUPercent: 65.0)
    let smartContextBatteryTestPassed = (ctxMeeting.activeProfile == .meeting && ctxCoding.activeProfile == .coding && ctxBattery.activeProfile == .batterySaver && drainItems.first?.estimatedWatts ?? 0 > 1.0)
    let contextAwakeNoConflictPassed = MainActor.assumeIsolated {
        MacPulseViewModel.verifyNoContextAwakeConflict()
    }

    let parallelJSON = """
    {"dl_throughput":150000000,"ul_throughput":45000000,"responsiveness":1120,"base_rtt":11.4,"interface_name":"en0","dl_flows":12,"ul_flows":8}
    """.data(using: .utf8)!
    let seqJSON = """
    {"dl_throughput":120000000,"ul_throughput":36000000,"dl_responsiveness":600,"ul_responsiveness":400,"interface_name":"en0"}
    """.data(using: .utf8)!
    let parsedParallel = NetworkInspectorService.parseNetworkQualityJSON(parallelJSON, modeLabel: "Paralel")
    let parsedSeq = NetworkInspectorService.parseNetworkQualityJSON(seqJSON, modeLabel: "Berurutan")
    let speedStore = SpeedTestHistoryStore(baseDirectory: tempDir)
    if let p = parsedParallel { _ = speedStore.recordResult(p) }
    let speedReloaded = speedStore.loadHistory()
    let speedTestParserTestPassed = (parsedParallel?.downloadMbps == 150.0 && parsedParallel?.responsivenessRPM == 1120 && parsedSeq?.responsivenessRPM == 500 && speedReloaded.count == 1)

    // Notification Throttle Self-Test (Balanced Mode)
    var capturedNotifs: [(category: NotificationCategory, title: String, body: String, playSound: Bool)] = []
    let notifSettings = MacPulseSettings()
    let notifTester = NotificationService(persistCooldowns: false) { category, title, body, playSound in
        capturedNotifs.append((category, title, body, playSound))
    }
    let critDisk0 = DiskSnapshot(timestamp: tBase, totalBytes: 245_000_000_000, rawFreeBytes: 12_000_000_000, importantAvailableBytes: 12_000_000_000, usedBytes: 233_000_000_000, purgeableBytes: 0, usedPercent: 95.1, apfsSnapshotCount: 0, apfsSnapshots: [])
    let critDisk1 = DiskSnapshot(timestamp: tBase.addingTimeInterval(300), totalBytes: 245_000_000_000, rawFreeBytes: 10_800_000_000, importantAvailableBytes: 10_800_000_000, usedBytes: 234_200_000_000, purgeableBytes: 0, usedPercent: 95.6, apfsSnapshotCount: 0, apfsSnapshots: [])
    // 1. Critical storage at t0 -> delivered with sound
    notifTester.evaluateStorage(snapshot: critDisk0, folders: [testFolderA], settings: notifSettings, suppressNonCritical: false, now: tBase)
    let t1OK = (capturedNotifs.count == 1 && capturedNotifs[0].category == .storage && capturedNotifs[0].playSound)
    // 2. Another storage check at t0 + 300s (+1.2 GB) -> blocked
    notifTester.evaluateStorage(snapshot: critDisk1, folders: [testFolderA], settings: notifSettings, suppressNonCritical: false, now: tBase.addingTimeInterval(300))
    let t2OK = (capturedNotifs.count == 1)
    // 3. Non-critical anomaly at t0 + 120s -> blocked by 10-min global gap
    let t3Sent = notifTester.notifyAnomalyIfAllowed(dedupeKey: "anomaly-cpu-test", category: .anomalyCPU, title: "CPU Tinggi", body: "Detail", isCritical: false, suppressNonCritical: false, settings: notifSettings, now: tBase.addingTimeInterval(120))
    let t3OK = (!t3Sent && capturedNotifs.count == 1)
    // 4. Warning memory leak for "Code Helper (Renderer)" at t0 + 700s -> delivered silently
    let leakKeyA = "leak-\(NotificationService.normalizeProcessKey("Code Helper (Renderer)"))"
    let t4Sent = notifTester.notifyAnomalyIfAllowed(dedupeKey: leakKeyA, category: .memoryLeak, title: "Leak Renderer", body: "Detail", isCritical: false, suppressNonCritical: false, settings: notifSettings, now: tBase.addingTimeInterval(700))
    let t4OK = (t4Sent && capturedNotifs.count == 2 && capturedNotifs[1].category == .memoryLeak && !capturedNotifs[1].playSound)
    // 5. Same normalized app "Code Helper (GPU)" at t0 + 1500s -> blocked by 60-min per-app cooldown
    let leakKeyB = "leak-\(NotificationService.normalizeProcessKey("Code Helper (GPU)"))"
    let t5Sent = notifTester.notifyAnomalyIfAllowed(dedupeKey: leakKeyB, category: .memoryLeak, title: "Leak GPU", body: "Detail", isCritical: false, suppressNonCritical: false, settings: notifSettings, now: tBase.addingTimeInterval(1500))
    let t5OK = (!t5Sent && capturedNotifs.count == 2)
    // 6. Non-critical anomaly in Meeting mode (suppressNonCritical: true) at t0 + 4000s -> blocked
    let t6Sent = notifTester.notifyAnomalyIfAllowed(dedupeKey: "anomaly-ram-chrome", category: .anomalyRAM, title: "RAM Besar", body: "Detail", isCritical: false, suppressNonCritical: true, settings: notifSettings, now: tBase.addingTimeInterval(4000))
    let t6OK = (!t6Sent && capturedNotifs.count == 2)
    // 7. Warning anomaly in .criticalOnly mode at t0 + 5000s -> blocked
    var critOnlySettings = MacPulseSettings()
    critOnlySettings.notificationDensity = .criticalOnly
    let t7Sent = notifTester.notifyAnomalyIfAllowed(dedupeKey: "anomaly-ram-docker", category: .anomalyRAM, title: "RAM Besar", body: "Detail", isCritical: false, suppressNonCritical: false, settings: critOnlySettings, now: tBase.addingTimeInterval(5000))
    let t7OK = (!t7Sent && capturedNotifs.count == 2)
    let notificationThrottleTestPassed = (notifSettings.notificationDensity == .balanced && t1OK && t2OK && t3OK && t4OK && t5OK && t6OK && t7OK)

    let sampleMenuItems = [
        MenuBarMetricItem(label: "SSD", value: "28.5G", level: .warning, isAccent: false),
        MenuBarMetricItem(label: "RAM", value: "61%", level: .healthy, isAccent: false),
        MenuBarMetricItem(label: "CPU", value: "14%", level: .healthy, isAccent: false)
    ]
    let imgStacked = MenuBarStatusRenderer.makeStatusImage(items: sampleMenuItems, overallHealth: .warning, isAwakeActive: false, isFocusRunning: false, style: .stacked, forcedDarkAppearance: true)
    let imgInline = MenuBarStatusRenderer.makeStatusImage(items: sampleMenuItems, overallHealth: .warning, isAwakeActive: false, isFocusRunning: false, style: .inline, forcedDarkAppearance: true)
    let imgIconOnly = MenuBarStatusRenderer.makeStatusImage(items: [], overallHealth: .healthy, isAwakeActive: false, isFocusRunning: false, style: .iconOnly, forcedDarkAppearance: false)
    let menuBarRendererTestPassed = (imgStacked.size.height == 22.0 && imgStacked.size.width > 90 && imgInline.size.height == 22.0 && imgInline.size.width > 120 && imgIconOnly.size.height == 22.0 && imgIconOnly.size.width == 22.0)

    // v5.0 Self-Tests (Features #1 - #8)
    var smartBuf = Data(repeating: 0, count: 512)
    smartBuf[0] = 0 // critical warning
    smartBuf[1] = 0x39; smartBuf[2] = 0x01 // 313 K (~39.85 C)
    smartBuf[3] = 100 // available spare %
    smartBuf[5] = 7 // percentage used %
    let unitsWritten: UInt64 = 25_000_000 // 12.8 TB
    for i in 0..<8 { smartBuf[48 + i] = UInt8((unitsWritten >> (i * 8)) & 0xFF) }
    let poh: UInt64 = 1200
    for i in 0..<8 { smartBuf[128 + i] = UInt8((poh >> (i * 8)) & 0xFF) }
    let unsafeSD: UInt64 = 4
    for i in 0..<8 { smartBuf[144 + i] = UInt8((unsafeSD >> (i * 8)) & 0xFF) }
    let parsedSSD = SSDHealthService.parseNVMeSMARTBuffer(smartBuf, modelName: "APPLE SSD TEST")
    let ssdHealthParserTestPassed = (parsedSSD.isDetailedNVMe && parsedSSD.percentageUsed == 7 && parsedSSD.healthRemainingPercent == 93 && abs((parsedSSD.temperatureCelsius ?? 0) - 39.85) < 0.2 && parsedSSD.powerOnHours == 1200 && parsedSSD.unsafeShutdowns == 4 && parsedSSD.tbwTerabytes > 12.0)

    let sensorSample = HardwareSensorsService.categorizeSensors(
        [("eACC MTR Temp Sensor0", 52.0), ("pACC MTR Temp Sensor1", 58.0), ("GPU MTR Temp Sensor0", 49.0), ("NAND CH0 temp", 39.0), ("gas gauge battery", 33.0)],
        fans: [FanReadingItem(id: "f0", index: 0, currentRPM: 2400, minRPM: 1200, maxRPM: 6000)],
        isFanless: false,
        batteryFallbackCelsius: nil,
        ssdFallbackCelsius: nil,
        sourceNote: "self-test"
    )
    let hardwareSensorsTestPassed = (sensorSample.cpuCelsius == 55.0 && sensorSample.gpuCelsius == 49.0 && sensorSample.ssdCelsius == 39.0 && sensorSample.batteryCelsius == 33.0 && sensorSample.peakCelsius == 58.0 && abs((sensorSample.fans.first?.speedPercent ?? 0) - 25.0) < 0.1)

    let gwSample = NetworkInspectorService.parseGatewayFromRouteOutput("   gateway: 192.168.1.1\n   interface: en0")
    let dnsSample = NetworkInspectorService.parseDNSServersFromScutil("resolver #1\n  nameserver[0] : 1.1.1.1\n  nameserver[1] : 8.8.8.8")
    let digSample = NetworkInspectorService.parseDigQueryTimeMs(";; Query time: 18 msec\n;; SERVER: 1.1.1.1#53")
    let networkDoctorParserTestPassed = (gwSample == "192.168.1.1" && dnsSample == ["1.1.1.1", "8.8.8.8"] && digSample == 18.0)

    let imgSpark = MenuBarStatusRenderer.makeStatusImage(items: sampleMenuItems, overallHealth: .warning, isAwakeActive: false, isFocusRunning: false, style: .stacked, forcedDarkAppearance: true, sparklineValues: [10, 30, 50, 40, 70])
    let menuBarSparklineTestPassed = (imgSpark.size.height == 22.0 && imgSpark.size.width > imgStacked.size.width + 25.0)

    var maintNotifs: [(NotificationCategory, String, String, Bool)] = []
    let maintSvc = NotificationService(persistCooldowns: false) { c, t, b, s in maintNotifs.append((c, t, b, s)) }
    let m1 = maintSvc.evaluateMaintenanceDigest(reclaimableBytes: 4_500_000_000, trashBytes: 1_200_000_000, settings: notifSettings, suppressNonCritical: false, now: tBase)
    let m2 = maintSvc.evaluateMaintenanceDigest(reclaimableBytes: 6_000_000_000, trashBytes: 1_500_000_000, settings: notifSettings, suppressNonCritical: false, now: tBase.addingTimeInterval(3600))
    let maintenanceDigestTestPassed = (m1 && !m2 && maintNotifs.count == 1 && maintNotifs[0].0 == .maintenance)

    let relJSON = "{\"tag_name\":\"v5.1.0\",\"html_url\":\"https://github.com/trisnaadetia/MacPulse/releases/tag/v5.1.0\",\"body\":\"Pembaruan\"}".data(using: .utf8)!
    let parsedRel = UpdateCheckerService.parseGitHubReleaseJSON(relJSON, currentVersion: "5.0.0")
    let updateCheckerTestPassed = (UpdateCheckerService.compareVersions("5.0.0", "5.1.0") == .orderedAscending && parsedRel.hasUpdate && parsedRel.latestVersion == "5.1.0")

    let deepLinkRouterTestPassed = (
        DeepLinkRouter.parse(URL(string: "macpulse://awake?minutes=60")!) == .startAwake(minutes: 60)
        && DeepLinkRouter.parse(URL(string: "macpulse://focus?minutes=25&label=Kerja")!) == .startFocus(minutes: 25, label: "Kerja")
        && DeepLinkRouter.parse(URL(string: "macpulse://smart-clean")!) == .openSmartClean
        && DeepLinkRouter.parse(URL(string: "macpulse://freeze-idle")!) == .freezeIdle
        && DeepLinkRouter.parse(URL(string: "macpulse://export-report")!) == .exportReport
        && DeepLinkRouter.parse(URL(string: "https://example.com")!) == nil
    )

    let sampleMD = HealthReportService.generateMarkdownReport(
        appVersion: "5.0.0",
        healthScore: 86,
        overallHealth: .healthy,
        disk: disk,
        ssdHealth: parsedSSD,
        memory: mem,
        cpu: cpu,
        sensors: sensorSample,
        battery: batt,
        folders: folders,
        topProcesses: procs,
        speedTest: parsedParallel,
        networkDoctor: nil,
        anomalies: [],
        leaks: []
    )
    let healthReportTestPassed = (sampleMD.contains("Laporan Kesehatan MacBook") && sampleMD.contains("S.M.A.R.T.") && !sampleMD.contains("\u{2014}"))

    // v6.0 Self-Tests (Features #1 - #7)
    let btSampleJSON = """
    {"SPBluetoothDataType":[{"device_connected":[{"AirPods Pro":{"device_address":"AA:BB:CC:11:22:33","device_batteryLevelLeft":"85%","device_batteryLevelRight":"80%","device_batteryLevelCase":"62%"}},{"Magic Mouse":{"device_address":"DD:EE:FF:44:55:66","device_batteryLevelMain":"12%"}}]}]}
    """.data(using: .utf8)!
    let parsedBT = BluetoothBatteryService.parseBluetoothProfilerJSON(btSampleJSON)
    var btNotifs: [(NotificationCategory, String, String, Bool)] = []
    let btSvc = NotificationService(persistCooldowns: false) { c, t, b, s in btNotifs.append((c, t, b, s)) }
    let btAlert1 = btSvc.evaluatePeripheralBatteries(devices: parsedBT, settings: notifSettings, suppressNonCritical: false, now: tBase)
    let btAlert2 = btSvc.evaluatePeripheralBatteries(devices: parsedBT, settings: notifSettings, suppressNonCritical: false, now: tBase.addingTimeInterval(3600))
    let bluetoothParserTestPassed = (parsedBT.count == 2 && parsedBT.first(where: { $0.name == "AirPods Pro" })?.leftPercent == 85 && btAlert1 && !btAlert2 && btNotifs.first?.0 == .peripheralBattery)

    let tmOut = """
    Snapshots for disk /:
    com.apple.os.update-5EAEB3CC02791853
    com.apple.TimeMachine.2026-12-26-091500.local
    """
    let parsedSnaps = SnapshotAndInstallerService.parseLocalSnapshotsOutput(tmOut)
    let instDir = tempDir.appendingPathComponent("downloads_test", isDirectory: true)
    try? FileManager.default.createDirectory(at: instDir, withIntermediateDirectories: true)
    let fakeDMG = instDir.appendingPathComponent("old-app.dmg")
    try? Data(repeating: 0xAA, count: 6_000_000).write(to: fakeDMG)
    try? FileManager.default.setAttributes([.modificationDate: tBase.addingTimeInterval(-86400 * 14)], ofItemAtPath: fakeDMG.path)
    let foundInst = SnapshotAndInstallerService.scanStaleInstallers(downloadsURL: instDir, minSizeBytes: 5_000_000, staleDays: 7, now: tBase)
    let apfsSnapshotInstallerTestPassed = (
        parsedSnaps.contains(where: { $0.canDelete && $0.dateTag == "2026-12-26-091500" })
        && parsedSnaps.contains(where: { !$0.canDelete && $0.name.contains("os.update") })
        && !SnapshotAndInstallerService.isValidTimeMachineDateTag("2026-01-01; rm -rf")
        && foundInst.count == 1
    )

    let benchDir = tempDir.appendingPathComponent("bench", isDirectory: true)
    try? FileManager.default.createDirectory(at: benchDir, withIntermediateDirectories: true)
    let benchOutcome = DiskBenchmarkService.runSequentialBenchmark(sampleSizeMB: 8, freeDiskBytes: 20_000_000_000, freeDiskPercent: 12.0, directory: benchDir)
    let benchLeftover = (try? FileManager.default.contentsOfDirectory(atPath: benchDir.path)) ?? []
    let diskBenchmarkTestPassed = (benchOutcome.result != nil && (benchOutcome.result?.writeMBps ?? 0) > 0 && (benchOutcome.result?.readMBps ?? 0) > 0 && benchLeftover.isEmpty && (benchOutcome.result?.advisoryNote.contains("SLC") == true))

    let usbJSON = """
    {"SPUSBDataType":[{"_name":"USB31Bus","_items":[{"_name":"Samsung T7 Shield","manufacturer":"Samsung","device_speed":"up_to_10gb","bus_power_used":"900"}]}],"SPThunderboltDataType":[{"_name":"Thunderbolt/USB4 Bus 0","_items":[{"device_name_key":"CalDigit TS4","vendor_name_key":"CalDigit","receptacle_1_tag":{"current_speed_key":"40 Gbps"}}]}]}
    """.data(using: .utf8)!
    let parsedPorts = HardwarePortInspectorService.parseUSBAndThunderboltJSON(usbData: usbJSON, thunderboltData: usbJSON)
    let usbPortsParserTestPassed = (parsedPorts.devices.contains(where: { $0.name == "Samsung T7 Shield" && $0.speedLabel == "10 Gbps" }) && parsedPorts.devices.contains(where: { $0.name == "CalDigit TS4" && $0.speedLabel == "40 Gbps" }))

    let secretJWT = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N_XgL0n3I9PlFUP0THsR8U"
    let clipMon = ClipboardAutoClearMonitor(initialChangeCount: 0)
    let clipArmedSecret = clipMon.evaluateSimulatedText(secretJWT, now: tBase, settings: notifSettings)
    let clipIgnoredNormal = !clipMon.evaluateSimulatedText("Halo selamat malam", now: tBase, settings: notifSettings)
    let privacyGuardTestPassed = (
        PrivacyGuardService.looksLikeSensitiveSecret("sk-proj-1234567890abcdefghij")
        && PrivacyGuardService.looksLikeSensitiveSecret(secretJWT)
        && PrivacyGuardService.looksLikeSensitiveSecret("-----BEGIN RSA PRIVATE KEY-----\nMIIE...")
        && !PrivacyGuardService.looksLikeSensitiveSecret("Halo selamat malam")
        && clipArmedSecret
        && clipIgnoredNormal
    )

    let incStore = IncidentTimelineStore(baseDirectory: tempDir.appendingPathComponent("incidents", isDirectory: true))
    let incRec1 = incStore.recordIncidentIfNeeded(kind: .thermal, title: "Panas 85C", detail: "Tes", metricLabel: "85 °C", culprits: ["swiftc"], now: tBase)
    let incRec2 = incStore.recordIncidentIfNeeded(kind: .thermal, title: "Panas 86C", detail: "Tes", metricLabel: "86 °C", culprits: ["swiftc"], now: tBase.addingTimeInterval(300))
    let parsedCrash = IncidentTimelineStore.parseDiagnosticReportFilename("SampleApp-2026-12-26-101500.ips", modifiedAt: tBase, path: "/tmp/SampleApp.ips")
    let incidentTimelineTestPassed = (incRec1 && !incRec2 && parsedCrash?.kind == .crash && parsedCrash?.culprits.first == "SampleApp")

    let wStore = WidgetSnapshotStore(baseDirectory: tempDir.appendingPathComponent("widget", isDirectory: true))
    let wPayload = MacPulseWidgetPayload(updatedAt: tBase, healthScore: 88, healthLabel: "Sehat", healthLevelRaw: "healthy", ssdFreeText: "28.5G", ssdUsedPercent: 88.0, ramUsedPercent: 60.0, cpuPercent: 18.0, tempCelsius: 52.0, batteryPercent: 82, batteryCharging: true, isAwakeActive: false)
    wStore.saveAndReload(wPayload, reloadTimelines: false)
    let wLoaded = wStore.loadPayload()
    let widgetAppexURL = Bundle.main.bundleURL.appendingPathComponent("Contents/PlugIns/MacPulseWidgets.appex")
    let widgetSnapshotStoreTestPassed = (wLoaded?.healthScore == 88 && wLoaded?.ssdFreeText == "28.5G" && FileManager.default.fileExists(atPath: widgetAppexURL.path))

    try? FileManager.default.removeItem(at: tempDir)

    let elapsed = Date().timeIntervalSince(start)

    print("=== MacPulse v6.0 Self-Test Report ===")
    print(String(format: "Duration: %.2fs", elapsed))
    print("--- Storage & Explorer ---")
    print("Total: \(ByteFormatting.format(disk.totalBytes)), Used: \(ByteFormatting.format(disk.usedBytes)) (\(String(format: "%.2f%%", disk.usedPercent))), Free: \(ByteFormatting.format(disk.rawFreeBytes)), Snapshots: \(disk.apfsSnapshotCount), Folders: \(folders.count), HomeExplorerItems: \(explorerHome.count)")
    print("TrashSafetyGuardsPassed: \(trashGuardsPassed)")
    print("AppBundleTrashGuardsPassed: \(appBundleGuardsPassed)")
    print("StartupAgentGuardPassed: \(startupAgentGuardPassed) (scanned=\(launchAgentsCount))")
    print("DuplicateFinderTestPassed: \(duplicateFinderTestPassed)")
    print("SnapshotDiffTestPassed: \(snapshotDiffTestPassed)")
    print("KillPortGuardPassed: \(killPortGuardPassed)")
    print("BrowserCleanerTestPassed: \(browserTestPassed) (profiles=\(browserProfiles.count))")
    print("SystemJunkSafePassed: \(systemJunkSafePassed) (groups=\(junkGroups.count))")
    print("PhotoAnalyzerTestPassed: \(photoAnalyzerTestPassed) (similar=\(photoScanRes.similarGroups.count), issues=\(photoScanRes.qualityIssues.count))")
    print("StorageTimelineTestPassed: \(storageTimelineTestPassed) (points=\(timelineRes.points.count))")
    print("MemoryWatchdogTestPassed: \(memoryWatchdogTestPassed) (suspects=\(leakSuspects.count))")
    print("LiveNetworkRadarTestPassed: \(liveNetworkRadarTestPassed)")
    print("NotchHUDGeometryTestPassed: \(notchHUDGeometryTestPassed)")
    print("SmartContextBatteryTestPassed: \(smartContextBatteryTestPassed)")
    print("ContextAwakeNoConflictPassed: \(contextAwakeNoConflictPassed)")
    print("SpeedTestParserTestPassed: \(speedTestParserTestPassed)")
    print("NotificationThrottleTestPassed: \(notificationThrottleTestPassed)")
    print("MenuBarRendererTestPassed: \(menuBarRendererTestPassed)")
    print("SSDHealthParserTestPassed: \(ssdHealthParserTestPassed)")
    print("HardwareSensorsTestPassed: \(hardwareSensorsTestPassed)")
    print("NetworkDoctorParserTestPassed: \(networkDoctorParserTestPassed)")
    print("MenuBarSparklineTestPassed: \(menuBarSparklineTestPassed)")
    print("MaintenanceDigestTestPassed: \(maintenanceDigestTestPassed)")
    print("UpdateCheckerTestPassed: \(updateCheckerTestPassed)")
    print("DeepLinkRouterTestPassed: \(deepLinkRouterTestPassed)")
    print("HealthReportTestPassed: \(healthReportTestPassed)")
    print("BluetoothParserTestPassed: \(bluetoothParserTestPassed)")
    print("APFSSnapshotInstallerTestPassed: \(apfsSnapshotInstallerTestPassed)")
    print("DiskBenchmarkTestPassed: \(diskBenchmarkTestPassed)")
    print("USBPortsParserTestPassed: \(usbPortsParserTestPassed)")
    print("PrivacyGuardTestPassed: \(privacyGuardTestPassed)")
    print("IncidentTimelineTestPassed: \(incidentTimelineTestPassed)")
    print("WidgetSnapshotStoreTestPassed: \(widgetSnapshotStoreTestPassed)")
    print("TreemapLayoutValid: \(treemapValid) (tiles: \(treemapTiles.count))")
    print("CleanerScans: dev=\(devCleanup.count), apps=\(installedApps.count), orphans=\(orphanData.count)")
    print("MenuBarTitleSample: \(menuBarPreviewSample)")
    print("--- Telemetry & Processes ---")
    print(String(format: "CPU: %.1f%% (%d cores, load %.2f), RAM: %@ / %@, Swap: %@, Net: %@ down / %@ up, DiskIO: %@ r / %@ w, Procs: %d",
                 cpu.totalPercent, cpu.coreCount, cpu.loadAverage1m,
                 ByteFormatting.format(mem.usedBytes), ByteFormatting.format(mem.totalBytes),
                 ByteFormatting.format(mem.swapUsedBytes),
                 ByteFormatting.formatBytesPerSec(net.downloadBytesPerSec), ByteFormatting.formatBytesPerSec(net.uploadBytesPerSec),
                 ByteFormatting.formatBytesPerSec(diskIO.readBytesPerSec), ByteFormatting.formatBytesPerSec(diskIO.writeBytesPerSec),
                 procs.count))
    print("WiFiQuality: \(wifiSelfTest.qualityLabel) (\(wifiSelfTest.interfaceName)), ProcessNetItems: \(procNetSelfTest.count)")
    print("--- Developer ---")
    print("ListeningPorts: \(ports.count) (dev: \(ports.filter(\.isCommonDevPort).count))")
    print("--- Battery ---")
    if batt.isAvailable {
        print("Charge: \(batt.chargePercent)%, Watts: \(ByteFormatting.formatWatts(batt.watts)), Health: \(batt.healthPercent)%")
    } else {
        print("Battery telemetry unavailable in current sandbox (handled gracefully).")
    }
    print("--- Awake & Stores ---")
    print("IOPMAssertion create=\(awakeActivated) active=\(awakeWasActive) released=\(!awakeAfterStop)")
    print("History recorded=\(recorded.count) reloaded=\(loaded.count) csv=\(csvExists)")
    print("Focus recorded=\(focusRecs.count) reloaded=\(focusLoaded.count)")
    if !trashGuardsPassed || !appBundleGuardsPassed || !startupAgentGuardPassed || !killPortGuardPassed || !duplicateFinderTestPassed || !snapshotDiffTestPassed || !browserTestPassed || !systemJunkSafePassed || !photoAnalyzerTestPassed || !storageTimelineTestPassed || !memoryWatchdogTestPassed || !liveNetworkRadarTestPassed || !notchHUDGeometryTestPassed || !smartContextBatteryTestPassed || !contextAwakeNoConflictPassed || !speedTestParserTestPassed || !notificationThrottleTestPassed || !menuBarRendererTestPassed || !ssdHealthParserTestPassed || !hardwareSensorsTestPassed || !networkDoctorParserTestPassed || !menuBarSparklineTestPassed || !maintenanceDigestTestPassed || !updateCheckerTestPassed || !deepLinkRouterTestPassed || !healthReportTestPassed || !bluetoothParserTestPassed || !apfsSnapshotInstallerTestPassed || !diskBenchmarkTestPassed || !usbPortsParserTestPassed || !privacyGuardTestPassed || !incidentTimelineTestPassed || !widgetSnapshotStoreTestPassed {
        exit(2)
    }
    exit(0)
}

if let idx = CommandLine.arguments.firstIndex(of: "--render-preview") {
    let outDirPath = (idx + 1 < CommandLine.arguments.count)
        ? CommandLine.arguments[idx + 1]
        : "/tmp/macpulse-preview"
    let outDir = URL(fileURLWithPath: outDirPath, isDirectory: true)
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    let disk = DiskMonitorService.fetchDiskSnapshot()
    let folders = DiskMonitorService.scanTrackedFolders(previousSizes: [:])
    let mem = MemoryMonitorService.fetchMemorySnapshot()
    let procs = MemoryMonitorService.fetchTopMemoryProcesses(limit: 8)
    let batt = BatteryMonitorService.fetchBatterySnapshot()

    MainActor.assumeIsolated {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let specs: [(filename: String, tab: MainTab, dark: Bool)] = [
            ("tab1_ringkasan_dark.png", .overview, true),
            ("tab1_ringkasan_light.png", .overview, false),
            ("tab2_storage_dark.png", .storage, true),
            ("tab3_ram_dark.png", .memory, true),
            ("tab4_baterai_dark.png", .battery, true),
            ("tab5_awake_dark.png", .awake, true)
        ]

        for spec in specs {
            let vm = MacPulseViewModel.makePreviewInstance(
                diskSnapshot: disk,
                folders: folders,
                memorySnapshot: mem,
                topProcesses: procs,
                batterySnapshot: batt,
                tab: spec.tab
            )
            let rootView = PopoverView(
                viewModel: vm,
                isPreviewMode: true,
                previewDarkAppearance: spec.dark
            )
            .environment(\.colorScheme, spec.dark ? .dark : .light)

            let size = NSSize(width: 440, height: 610)
            let hosting = NSHostingView(rootView: rootView)
            hosting.frame = NSRect(origin: .zero, size: size)
            hosting.appearance = NSAppearance(named: spec.dark ? .darkAqua : .aqua)

            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: spec.dark ? .darkAqua : .aqua)
            window.contentView = hosting
            hosting.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.08))
            hosting.layoutSubtreeIfNeeded()

            guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
                exit(1)
            }
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            guard let pngData = rep.representation(using: .png, properties: [:]) else {
                exit(1)
            }
            let fileURL = outDir.appendingPathComponent(spec.filename)
            try? pngData.write(to: fileURL)
            print("Rendered: \(fileURL.path)")
        }
    }
    exit(0)
}

if let idx = CommandLine.arguments.firstIndex(of: "--render-desktop-preview") {
    let outDirPath = (idx + 1 < CommandLine.arguments.count)
        ? CommandLine.arguments[idx + 1]
        : "/tmp/macpulse-desktop-preview"
    let outDir = URL(fileURLWithPath: outDirPath, isDirectory: true)
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    let disk = DiskMonitorService.fetchDiskSnapshot()
    let folders = DiskMonitorService.scanTrackedFolders(previousSizes: [:])
    let mem = MemoryMonitorService.fetchMemorySnapshot()
    let telemetry = SystemTelemetryService.shared
    _ = telemetry.sampleCPU()
    _ = telemetry.sampleNetwork()
    _ = telemetry.sampleDiskIO()
    usleep(100_000)
    let cpu = telemetry.sampleCPU()
    let net = telemetry.sampleNetwork()
    let diskIO = telemetry.sampleDiskIO()
    let procs = telemetry.fetchProcessesWithCPU(limit: 20)
    let batt = BatteryMonitorService.fetchBatterySnapshot()
    let ports = DeveloperToolsService.fetchListeningPorts()

    MainActor.assumeIsolated {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let specs: [(filename: String, tab: DesktopTab, subTab: DesktopStorageSubTab, viewMode: ExplorerViewMode, cleanerTab: CleanerSubTab, dark: Bool)] = [
            ("desktop_1_ringkasan_dark.png", .overview, .explorer, .list, .devCleanup, true),
            ("desktop_1_ringkasan_light.png", .overview, .explorer, .list, .devCleanup, false),
            ("desktop_2_storage_explorer_dark.png", .storage, .explorer, .list, .devCleanup, true),
            ("desktop_3_telemetry_dark.png", .telemetry, .explorer, .list, .devCleanup, true),
            ("desktop_4_developer_dark.png", .developer, .explorer, .list, .devCleanup, true),
            ("desktop_5_baterai_dark.png", .battery, .explorer, .list, .devCleanup, true),
            ("desktop_6_fokus_awake_dark.png", .focus, .explorer, .list, .devCleanup, true),
            ("desktop_7_pembersih_dark.png", .cleaner, .explorer, .list, .devCleanup, true),
            ("desktop_8_treemap_light.png", .storage, .explorer, .treemap, .devCleanup, false),
            ("desktop_9_pengaturan_light.png", .settings, .explorer, .list, .devCleanup, false),
            ("desktop_10_startup_agents_light.png", .startupAgents, .explorer, .list, .devCleanup, false),
            ("desktop_11_duplicates_dark.png", .cleaner, .explorer, .list, .duplicates, true),
            ("desktop_12_smart_clean_light.png", .cleaner, .explorer, .list, .smartClean, false),
            ("desktop_13_browser_cleaner_dark.png", .cleaner, .explorer, .list, .browser, true),
            ("desktop_14_photo_finder_light.png", .cleaner, .explorer, .list, .photos, false),
            ("desktop_15_storage_timeline_light.png", .storage, .history, .list, .devCleanup, false),
            ("desktop_16_telemetry_v3_dark.png", .telemetry, .explorer, .list, .devCleanup, true),
            ("desktop_17_battery_drain_light.png", .battery, .explorer, .list, .devCleanup, false),
            ("desktop_18_context_profile_dark.png", .focus, .explorer, .list, .devCleanup, true),
            ("desktop_23_ssd_smart_light.png", .storage, .smartHealth, .list, .devCleanup, false),
            ("desktop_24_telemetry_v5_dark.png", .telemetry, .explorer, .list, .devCleanup, true),
            ("desktop_25_settings_v5_light.png", .settings, .explorer, .list, .devCleanup, false),
            ("desktop_26_battery_v6_dark.png", .battery, .explorer, .list, .devCleanup, true),
            ("desktop_27_privacy_incidents_light.png", .privacy, .explorer, .list, .devCleanup, false),
            ("desktop_28_ssd_benchmark_light.png", .storage, .smartHealth, .list, .devCleanup, false),
            ("desktop_29_snapshots_installers_dark.png", .storage, .history, .list, .devCleanup, true)
        ]

        for spec in specs {
            let vm = MacPulseViewModel.makeDesktopPreviewInstance(
                diskSnapshot: disk,
                folders: folders,
                memorySnapshot: mem,
                topProcesses: procs,
                batterySnapshot: batt,
                cpuSnapshot: cpu,
                networkSnapshot: net,
                diskIOSnapshot: diskIO,
                listeningPorts: ports,
                tab: spec.tab,
                storageSubTab: spec.subTab,
                explorerViewMode: spec.viewMode,
                cleanerSubTab: spec.cleanerTab
            )
            let rootView = DesktopDashboardView(
                viewModel: vm,
                isPreviewMode: true,
                previewDarkAppearance: spec.dark
            )
            .environment(\.colorScheme, spec.dark ? .dark : .light)

            let size = NSSize(width: 1200, height: 760)
            let hosting = NSHostingView(rootView: rootView)
            hosting.frame = NSRect(origin: .zero, size: size)
            hosting.appearance = NSAppearance(named: spec.dark ? .darkAqua : .aqua)

            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: spec.dark ? .darkAqua : .aqua)
            window.contentView = hosting
            hosting.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.08))
            hosting.layoutSubtreeIfNeeded()

            guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
                fputs("Failed to allocate desktop bitmapImageRep for \(spec.filename)\n", stderr)
                exit(1)
            }
            hosting.cacheDisplay(in: hosting.bounds, to: rep)

            guard let pngData = rep.representation(using: .png, properties: [:]) else {
                fputs("Failed to encode PNG for \(spec.filename)\n", stderr)
                exit(1)
            }
            let fileURL = outDir.appendingPathComponent(spec.filename)
            do {
                try pngData.write(to: fileURL)
                print("Rendered Desktop: \(fileURL.path)")
            } catch {
                fputs("Failed to write \(fileURL.path): \(error)\n", stderr)
                exit(1)
            }
        }

        // Render standalone Notch Hover HUD preview (expanded)
        let hudVM = MacPulseViewModel.makeDesktopPreviewInstance(
            diskSnapshot: disk,
            folders: folders,
            memorySnapshot: mem,
            topProcesses: procs,
            batterySnapshot: batt,
            cpuSnapshot: cpu,
            networkSnapshot: net,
            diskIOSnapshot: diskIO,
            listeningPorts: ports,
            tab: .overview
        )
        let hudCanvas = ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.78, green: 0.82, blue: 0.88),
                    Color(red: 0.68, green: 0.74, blue: 0.82)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            NotchHUDView(
                viewModel: hudVM,
                isExpanded: true,
                isDockedToNotch: false,
                onOpenDesktop: {},
                onOpenSmartClean: {},
                onOpenTelemetry: {}
            )
        }
        .frame(width: 560, height: 196)
        .environment(\.colorScheme, .dark)

        let hudHosting = NSHostingView(rootView: hudCanvas)
        hudHosting.frame = NSRect(origin: .zero, size: NSSize(width: 560, height: 196))
        hudHosting.appearance = NSAppearance(named: .darkAqua)
        let hudWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: NSSize(width: 560, height: 196)),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        hudWindow.appearance = NSAppearance(named: .darkAqua)
        hudWindow.contentView = hudHosting
        hudHosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.08))
        hudHosting.layoutSubtreeIfNeeded()

        if let hudRep = hudHosting.bitmapImageRepForCachingDisplay(in: hudHosting.bounds) {
            hudHosting.cacheDisplay(in: hudHosting.bounds, to: hudRep)
            if let hudPNG = hudRep.representation(using: .png, properties: [:]) {
                let hudURL = outDir.appendingPathComponent("desktop_19_notch_hud_dark.png")
                try? hudPNG.write(to: hudURL)
                print("Rendered Desktop: \(hudURL.path)")
            }
        }

        let speedSpecs: [(filename: String, dark: Bool)] = [
            ("desktop_20_speedtest_light.png", false),
            ("desktop_21_speedtest_dark.png", true)
        ]
        for sSpec in speedSpecs {
            let speedCanvas = ZStack {
                MacPulseTheme.canvas
                SpeedTestCard(viewModel: hudVM)
                    .padding(18)
            }
            .frame(width: 880, height: 360)
            .environment(\.colorScheme, sSpec.dark ? .dark : .light)

            let speedHosting = NSHostingView(rootView: speedCanvas)
            speedHosting.frame = NSRect(origin: .zero, size: NSSize(width: 880, height: 360))
            speedHosting.appearance = NSAppearance(named: sSpec.dark ? .darkAqua : .aqua)
            let speedWindow = NSWindow(
                contentRect: NSRect(origin: .zero, size: NSSize(width: 880, height: 360)),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            speedWindow.appearance = NSAppearance(named: sSpec.dark ? .darkAqua : .aqua)
            speedWindow.contentView = speedHosting
            speedHosting.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.08))
            speedHosting.layoutSubtreeIfNeeded()

            if let sRep = speedHosting.bitmapImageRepForCachingDisplay(in: speedHosting.bounds) {
                speedHosting.cacheDisplay(in: speedHosting.bounds, to: sRep)
                if let sPNG = sRep.representation(using: .png, properties: [:]) {
                    let sURL = outDir.appendingPathComponent(sSpec.filename)
                    try? sPNG.write(to: sURL)
                    print("Rendered Desktop: \(sURL.path)")
                }
            }
        }

        // Render narrow compact window check (960 x 700, matching user minimum resize)
        let compactSize = NSSize(width: 960, height: 700)
        let compactView = DesktopDashboardView(
            viewModel: hudVM,
            isPreviewMode: true,
            previewDarkAppearance: false
        )
        .environment(\.colorScheme, .light)

        let compactHosting = NSHostingView(rootView: compactView)
        compactHosting.frame = NSRect(origin: .zero, size: compactSize)
        compactHosting.appearance = NSAppearance(named: .aqua)
        let compactWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: compactSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        compactWindow.appearance = NSAppearance(named: .aqua)
        compactWindow.contentView = compactHosting
        compactHosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.08))
        compactHosting.layoutSubtreeIfNeeded()

        if let cRep = compactHosting.bitmapImageRepForCachingDisplay(in: compactHosting.bounds) {
            compactHosting.cacheDisplay(in: compactHosting.bounds, to: cRep)
            if let cPNG = cRep.representation(using: .png, properties: [:]) {
                let cURL = outDir.appendingPathComponent("desktop_22_ringkasan_compact_light.png")
                try? cPNG.write(to: cURL)
                print("Rendered Desktop: \(cURL.path)")
            }
        }

        // Render simulated macOS Menu Bar strips (Dark & Light) showing all 3 styles
        let previewMenuItems = [
            MenuBarMetricItem(label: "FOKUS", value: "18:40", level: .healthy, isAccent: true),
            MenuBarMetricItem(label: "SSD", value: "28.5G", level: .warning, isAccent: false),
            MenuBarMetricItem(label: "RAM", value: "61%", level: .healthy, isAccent: false),
            MenuBarMetricItem(label: "CPU", value: "31%", level: .healthy, isAccent: false)
        ]
        let mbDarkURL = outDir.appendingPathComponent("menubar_preview_dark.png")
        let mbLightURL = outDir.appendingPathComponent("menubar_preview_light.png")
        MenuBarStatusRenderer.renderPreviewStripPNG(items: previewMenuItems, overallHealth: .warning, isAwakeActive: true, isFocusRunning: true, dark: true, to: mbDarkURL)
        MenuBarStatusRenderer.renderPreviewStripPNG(items: previewMenuItems, overallHealth: .healthy, isAwakeActive: false, isFocusRunning: false, dark: false, to: mbLightURL)
        print("Rendered MenuBar: \(mbDarkURL.path)")
        print("Rendered MenuBar: \(mbLightURL.path)")
    }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
