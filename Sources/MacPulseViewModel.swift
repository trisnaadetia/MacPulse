import Foundation
import AppKit
import Combine

@MainActor
final class MacPulseViewModel: ObservableObject {
    @Published var diskSnapshot: DiskSnapshot?
    @Published var folders: [FolderItem] = []
    @Published var history: [HistoryEntry] = []
    @Published var memorySnapshot: MemorySnapshot?
    @Published var topProcesses: [ProcessMemoryItem] = []
    @Published var batterySnapshot: BatterySnapshot?
    @Published var cpuSnapshot: CPUSnapshot?
    @Published var networkSnapshot: NetworkSnapshot?
    @Published var diskIOSnapshot: DiskIOSnapshot?

    @Published var cpuHistory: [TelemetryPoint] = []
    @Published var ramHistory: [TelemetryPoint] = []
    @Published var netDownHistory: [TelemetryPoint] = []
    @Published var netUpHistory: [TelemetryPoint] = []
    @Published var diskReadHistory: [TelemetryPoint] = []
    @Published var diskWriteHistory: [TelemetryPoint] = []
    @Published var batteryWattHistory: [TelemetryPoint] = []
    @Published var batteryPercentHistory: [TelemetryPoint] = []

    @Published var isScanningFolders: Bool = false
    @Published var lastDiskCheck: Date?
    @Published var lastFolderScan: Date?
    @Published var lastLivePoll: Date?

    @Published var isAwakeActive: Bool = false
    @Published var awakeMode: AwakeMode = .displayAndSystem
    @Published var awakeRemainingSeconds: Int? = nil
    @Published var awakeTotalSeconds: Int? = nil
    @Published var awakeAutoStoppedReason: String? = nil
    @Published var awakeTriggeredByApp: String? = nil

    @Published var isFocusRunning: Bool = false
    @Published var isFocusPaused: Bool = false
    @Published var focusLabel: String = "Fokus Kerja"
    @Published var focusRemainingSeconds: Int = 25 * 60
    @Published var focusTotalSeconds: Int = 25 * 60
    @Published var focusKeepAwakeLinked: Bool = true
    @Published var focusSessions: [FocusSessionRecord] = []
    @Published var newTriggerAppInput: String = ""

    @Published var isDesktopWindowOpen: Bool = false {
        didSet {
            guard !isPreviewMode, oldValue != isDesktopWindowOpen else { return }
            restartLiveTimer()
            if isDesktopWindowOpen {
                refreshDesktopOnAppear()
            }
        }
    }
    @Published var desktopTab: DesktopTab = .overview
    @Published var desktopStorageSubTab: DesktopStorageSubTab = .explorer
    @Published var explorerCurrentPath: String = FileManager.default.homeDirectoryForCurrentUser.path
    @Published var explorerEntries: [ExplorerEntry] = []
    @Published var explorerError: String? = nil
    @Published var explorerViewMode: ExplorerViewMode = .list
    @Published var selectedTreemapEntry: ExplorerEntry? = nil
    @Published var isScanningExplorer: Bool = false
    @Published var largeFiles: [LargeFileItem] = []
    @Published var largeFilesError: String? = nil
    @Published var isScanningLargeFiles: Bool = false
    @Published var devArtifacts: [DevArtifactItem] = []
    @Published var artifactsError: String? = nil
    @Published var artifactScanRoot: String? = nil
    @Published var isScanningArtifacts: Bool = false

    @Published var cleanerSubTab: CleanerSubTab = .smartClean
    @Published var systemJunkGroups: [SystemJunkGroup] = []
    @Published var selectedJunkGroupIDs: Set<String> = []
    @Published var isScanningSystemJunk: Bool = false
    @Published var browserProfiles: [BrowserCleanProfile] = []
    @Published var selectedBrowserCategoryIDs: Set<String> = []
    @Published var isScanningBrowsers: Bool = false
    @Published var similarPhotoGroups: [SimilarPhotoGroup] = []
    @Published var blurryPhotos: [AnalyzedPhotoItem] = []
    @Published var scannedPhotoCount: Int = 0
    @Published var photoFilterMode: Int = 0
    @Published var photoScanRoot: String? = nil
    @Published var isScanningPhotos: Bool = false
    @Published var devCleanupItems: [CleanupItem] = []
    @Published var devCleanupStaleOnly: Bool = false
    @Published var isScanningDevCleanup: Bool = false
    @Published var installedApps: [InstalledAppInfo] = []
    @Published var selectedUninstallAppID: String? = nil
    @Published var selectedAppLeftovers: [CleanupItem] = []
    @Published var isScanningInstalledApps: Bool = false
    @Published var isScanningAppLeftovers: Bool = false
    @Published var orphanItems: [CleanupItem] = []
    @Published var isScanningOrphans: Bool = false
    @Published var selectedCleanupIDs: Set<String> = []
    @Published var pendingBatchTrash: BatchTrashCandidate? = nil
    @Published var isTrashingBatch: Bool = false
    @Published var cleanerActionError: String? = nil

    @Published var activeAnomalies: [SystemAnomaly] = []
    @Published var dismissedAnomalyIDs: Set<String> = []

    @Published var isCommandPaletteOpen: Bool = false
    @Published var commandPaletteQuery: String = ""

    @Published var isOnboardingPresented: Bool = false
    @Published var onboardingStep: Int = 0
    @Published var isRunningHealthAudit: Bool = false
    @Published var healthAuditReport: QuickHealthAuditReport? = nil
    @Published var notificationAuthLabel: String = "Memeriksa..."
    @Published var hasFullDiskReadAccess: Bool = false

    @Published var launchAgents: [LaunchAgentItem] = []
    @Published var launchAgentFilterUserOnly: Bool = true
    @Published var isScanningLaunchAgents: Bool = false

    @Published var duplicateGroups: [DuplicateGroup] = []
    @Published var duplicateMinMB: Int = 5
    @Published var isScanningDuplicates: Bool = false
    @Published var duplicateScanRoot: String? = nil

    @Published var folderSnapshots: [FolderTreeSnapshot] = []
    @Published var selectedBaselineSnapshotID: UUID? = nil

    @Published var pendingKillPort: KillPortCandidate? = nil
    @Published var simulatorsSnapshot: XcodeSimulatorsSnapshot? = nil
    @Published var isScanningSimulators: Bool = false
    @Published var pendingDeleteSimulator: XcodeSimulatorItem? = nil

    @Published var wifiHealth: WiFiHealthSnapshot? = nil
    @Published var processNetworkUsage: [ProcessNetworkUsageItem] = []
    @Published var pingLatencyHistory: [TelemetryPoint] = []
    @Published var isScanningNetworkDetails: Bool = false

    @Published var storageTimelineWindow: StorageTimelineWindow = .hours24
    @Published var memoryLeakSuspects: [MemoryLeakSuspect] = []
    @Published var frozenProcesses: [FrozenProcessRecord] = []
    @Published var networkRadarSortMode: NetworkRadarSortMode = .liveSpeed
    @Published var smartContextState: SmartContextState = SmartContextState(
        activeProfile: .normal,
        isManualOverride: false,
        triggerReason: "Aktivitas harian standar tanpa pemicu khusus.",
        recommendedAwakeMode: nil,
        suppressNonCriticalAlerts: false
    )
    @Published var batteryDrainItems: [ProcessBatteryDrainItem] = []
    @Published var isNotchHUDExpandedPreview: Bool = true
    var onNotchHUDSettingChanged: (() -> Void)?

    @Published var speedTestMode: SpeedTestMode = .parallel
    @Published var isRunningSpeedTest: Bool = false
    @Published var latestSpeedTest: SpeedTestResult? = nil
    @Published var speedTestHistory: [SpeedTestResult] = []
    @Published var speedTestError: String? = nil

    // v5.0 SSD S.M.A.R.T., Hardware Sensors, Network Doctor, Maintenance & Updates
    @Published var ssdHealth: SSDHealthSnapshot? = nil
    @Published var isScanningSSDHealth: Bool = false
    @Published var hardwareSensors: HardwareSensorsSnapshot? = nil
    @Published var tempHistory: [TelemetryPoint] = []
    @Published var networkDoctorReport: NetworkDoctorReport? = nil
    @Published var isRunningNetworkDoctor: Bool = false
    @Published var trashSizeBytes: Int64 = 0
    @Published var updateCheckResult: UpdateCheckResult? = nil
    @Published var isCheckingUpdates: Bool = false

    // v6.0 Peripherals, Snapshots, Benchmark, USB/TB, Privacy, Incidents & Widgets
    @Published var bluetoothPeripherals: [BluetoothPeripheralBattery] = []
    @Published var isScanningPeripherals: Bool = false
    @Published var apfsLocalSnapshots: [APFSLocalSnapshotItem] = []
    @Published var staleInstallers: [StaleInstallerItem] = []
    @Published var isScanningSnapshotsAndInstallers: Bool = false
    @Published var diskBenchmarkResult: DiskBenchmarkResult? = nil
    @Published var isRunningDiskBenchmark: Bool = false
    @Published var diskBenchmarkSizeMB: Int = 128
    @Published var hardwarePorts: HardwarePortsSnapshot? = nil
    @Published var isScanningPortsHardware: Bool = false
    @Published var privacyStatus = PrivacyLiveStatus(
        timestamp: Date(),
        isMicrophoneActive: false,
        isCameraActive: false,
        activeMediaApps: [],
        clipboardCountdownSeconds: nil,
        clipboardHasSensitivePattern: false,
        clipboardAutoClearedCount: 0
    )
    @Published var incidentTimeline: [SystemIncidentItem] = []
    @Published var incidentFilter: IncidentFilterKind = .all
    @Published var widgetLastSyncedAt: Date? = nil

    private let clipboardMonitor = ClipboardAutoClearMonitor()
    private let incidentStore = IncidentTimelineStore()
    private let widgetSnapshotStore = WidgetSnapshotStore()
    private var lastPeripheralPollAt: Date? = nil
    private var lastWidgetSyncAt: Date? = nil
    private var prevSwapForIncident: Int64 = 0

    var onOpenSmartCleanFromNotification: (() -> Void)?
    var onOpenStorageFromNotification: (() -> Void)?

    var appVersionString: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "5.0.0"
    }

    @Published var processSortField: ProcessSortField = .memory
    @Published var processSortAscending: Bool = false
    @Published var processFilterScope: ProcessFilterScope = .all

    @Published var listeningPorts: [ListeningPortItem] = []
    @Published var portsError: String? = nil
    @Published var portFilterDevOnly: Bool = false
    @Published var isScanningPorts: Bool = false
    @Published var dockerStatus: DockerStatusSnapshot?
    @Published var isScanningDocker: Bool = false

    @Published var pendingTrashCandidate: TrashCandidate? = nil

    @Published var settings: MacPulseSettings {
        didSet {
            guard !isPreviewMode else { return }
            let expectedIconOnly = (settings.menuBarLayoutStyle == .iconOnly)
            if settings.menuBarIconOnly != expectedIconOnly {
                settings.menuBarIconOnly = expectedIconOnly
            }
            settings.save()
            if oldValue.folderScanIntervalMinutes != settings.folderScanIntervalMinutes {
                restartFolderTimer()
            }
            if oldValue.notchHUDEnabled != settings.notchHUDEnabled || oldValue.notchHUDAlwaysCompact != settings.notchHUDAlwaysCompact {
                onNotchHUDSettingChanged?()
            }
        }
    }
    @Published var selectedTab: MainTab = .overview
    @Published var storageSubTab: StorageSubTab = .culprits
    @Published var sortMode: FolderSortMode = .largest
    @Published var selectedCategory: FolderCategory? = nil
    @Published var expandedFolderIDs: Set<String> = []
    @Published var historyWindow: HistoryWindow = .oneDay
    @Published var folderSearchQuery: String = ""
    @Published var processSearchQuery: String = ""
    @Published var copiedCommandID: String? = nil
    @Published var statusMessage: String? = nil
    @Published var launchAtLogin: Bool = false

    private let isPreviewMode: Bool
    private let historyStore = HistoryStore()
    private let folderSnapshotStore = FolderSnapshotStore()
    private let focusHistoryStore = FocusHistoryStore()
    private let notificationService = NotificationService()
    private let launchAgentManager = LaunchAgentManager()
    private let awakeService = AwakeService()
    private let telemetryService = SystemTelemetryService.shared
    private let memoryWatchdogService = MemoryWatchdogService()
    private let speedTestHistoryStore = SpeedTestHistoryStore()

    private var previousFolderSizes: [String: Int64] = [:]
    private var highCPUStartByPID: [Int32: Date] = [:]
    private var swapSamples: [(Date, Int64)] = []
    private var contextActivatedAwake: Bool = false
    private var dismissedAutoAwakeProfile: SmartContextProfileKind? = nil
    private var lastLiveNetSampleAt: Date? = nil
    private var activeSpeedTestProcess: Process? = nil
    private let speedTestQueue = DispatchQueue(label: "com.bitcorp.MacPulse.speedtest", qos: .userInitiated)
    private var tickTimer: Timer?
    private var liveTimer: Timer?
    private var diskTimer: Timer?
    private var folderTimer: Timer?
    private let workerQueue = DispatchQueue(label: "com.bitcorp.MacPulse.worker", qos: .utility)

    init() {
        self.isPreviewMode = false
        self.settings = MacPulseSettings.load()
        self.history = historyStore.loadEntries()
        self.folderSnapshots = folderSnapshotStore.loadSnapshots()
        self.selectedBaselineSnapshotID = self.folderSnapshots.first?.id
        self.focusSessions = focusHistoryStore.loadSessions()
        self.speedTestHistory = speedTestHistoryStore.loadHistory()
        self.latestSpeedTest = self.speedTestHistory.first
        self.launchAtLogin = launchAgentManager.isEnabled()
        notificationService.onNotificationAction = { [weak self] actionID in
            guard let self else { return }
            if actionID == NotificationService.actionOpenSmartClean {
                self.onOpenSmartCleanFromNotification?()
            } else if actionID == NotificationService.actionOpenStorage {
                self.onOpenStorageFromNotification?()
            }
        }
        notificationService.configure()
    }

    private init(previewSettings: MacPulseSettings) {
        self.isPreviewMode = true
        self.settings = previewSettings
    }

    // MARK: - Preview Factory (for --render-preview)

    static func makePreviewInstance(
        diskSnapshot: DiskSnapshot,
        folders: [FolderItem],
        memorySnapshot: MemorySnapshot,
        topProcesses: [ProcessMemoryItem],
        batterySnapshot: BatterySnapshot,
        tab: MainTab
    ) -> MacPulseViewModel {
        let vm = MacPulseViewModel(previewSettings: MacPulseSettings())

        var adjustedFolders = folders
        if !adjustedFolders.isEmpty {
            let first = adjustedFolders[0]
            adjustedFolders[0] = FolderItem(
                name: first.name,
                path: first.path,
                category: first.category,
                sizeBytes: first.sizeBytes,
                deltaBytes: 342_000_000,
                safetyNote: first.safetyNote,
                isPartialScan: first.isPartialScan,
                subfolders: first.subfolders
            )
        }

        let effectiveProcesses: [ProcessMemoryItem]
        if topProcesses.isEmpty {
            effectiveProcesses = [
                ProcessMemoryItem(pid: 1001, name: "Google Chrome", bundleIdentifier: "com.google.Chrome", memoryBytes: 3_420_000_000, isUserApp: true),
                ProcessMemoryItem(pid: 1002, name: "Docker Desktop", bundleIdentifier: "com.docker.docker", memoryBytes: 2_840_000_000, isUserApp: true),
                ProcessMemoryItem(pid: 1003, name: "Antigravity", bundleIdentifier: "com.google.antigravity", memoryBytes: 1_960_000_000, isUserApp: true),
                ProcessMemoryItem(pid: 1004, name: "WindowServer", bundleIdentifier: nil, memoryBytes: 780_000_000, isUserApp: false),
                ProcessMemoryItem(pid: 1005, name: "Finder", bundleIdentifier: "com.apple.finder", memoryBytes: 310_000_000, isUserApp: true)
            ]
        } else {
            effectiveProcesses = topProcesses
        }

        let effectiveBattery: BatterySnapshot
        if batterySnapshot.isAvailable {
            effectiveBattery = batterySnapshot
        } else {
            effectiveBattery = BatterySnapshot(
                timestamp: Date(),
                isAvailable: true,
                chargePercent: 82,
                isCharging: true,
                isPluggedIn: true,
                isFullyCharged: false,
                watts: 38.4,
                voltageVolts: 12.62,
                amperageMA: 3042,
                cycleCount: 114,
                healthPercent: 94,
                designCapacityMah: 4790,
                maxCapacityMah: 4502,
                currentCapacityMah: 3691,
                temperatureCelsius: 32.6,
                timeRemainingMinutes: 28,
                adapterWatts: 67,
                powerSourceName: "Power Adapter"
            )
        }

        let now = Date()
        let baseUsed = max(Int64(0), diskSnapshot.usedBytes - 1_450_000_000)
        let offsetsMB: [Double] = [0, 120, 95, 240, 410, 380, 620, 790, 910, 1120, 1310, 1450]
        let topName = adjustedFolders.first?.name ?? "Cache Aplikasi"
        let synthHistory: [HistoryEntry] = offsetsMB.enumerated().map { idx, mb in
            let ts = now.addingTimeInterval(Double(idx - 11) * 3600.0)
            let deltaPrev: Int64 = idx == 0 ? 0 : Int64((mb - offsetsMB[idx - 1]) * 1_000_000.0)
            let usedB = min(diskSnapshot.totalBytes, baseUsed + Int64(mb * 1_000_000.0))
            let freeB = max(Int64(0), diskSnapshot.totalBytes - usedB)
            let pct = diskSnapshot.totalBytes > 0 ? (Double(usedB) / Double(diskSnapshot.totalBytes)) * 100.0 : diskSnapshot.usedPercent
            return HistoryEntry(
                timestamp: ts,
                totalBytes: diskSnapshot.totalBytes,
                usedBytes: usedB,
                freeBytes: freeB,
                purgeableBytes: diskSnapshot.purgeableBytes,
                usedPercent: pct,
                deltaUsedBytes: deltaPrev,
                largestFolderName: topName,
                largestFolderBytes: adjustedFolders.first?.sizeBytes ?? 0,
                fastestGrowingName: topName,
                fastestGrowingDeltaBytes: max(0, deltaPrev)
            )
        }

        vm.diskSnapshot = diskSnapshot
        vm.folders = adjustedFolders
        vm.history = synthHistory
        vm.memorySnapshot = memorySnapshot
        vm.topProcesses = effectiveProcesses
        vm.batterySnapshot = effectiveBattery
        vm.lastDiskCheck = now
        vm.lastFolderScan = now
        vm.lastLivePoll = now
        vm.selectedTab = tab
        if tab == .overview {
            vm.smartContextState = SmartContextState(
                activeProfile: .batterySaver,
                isManualOverride: false,
                triggerReason: "Baterai 24% (tidak dicas): profil Hemat Daya aktif.",
                recommendedAwakeMode: nil,
                suppressNonCriticalAlerts: false
            )
        }
        vm.bluetoothPeripherals = [
            BluetoothPeripheralBattery(id: "bt-ap", name: "AirPods Pro", kindLabel: "AirPods", symbolName: "airpodspro", mainPercent: nil, leftPercent: 85, rightPercent: 80, casePercent: 62, transportLabel: "Bluetooth"),
            BluetoothPeripheralBattery(id: "bt-mm", name: "Magic Mouse", kindLabel: "Mouse", symbolName: "magicmouse.fill", mainPercent: 14, leftPercent: nil, rightPercent: nil, casePercent: nil, transportLabel: "Bluetooth")
        ]
        if tab == .awake {
            vm.isAwakeActive = true
            vm.awakeRemainingSeconds = 2415
            vm.awakeTotalSeconds = 3600
            vm.isFocusRunning = true
            vm.focusRemainingSeconds = 1120
            vm.focusTotalSeconds = 1500
        }
        return vm
    }

    static func makeDesktopPreviewInstance(
        diskSnapshot: DiskSnapshot,
        folders: [FolderItem],
        memorySnapshot: MemorySnapshot,
        topProcesses: [ProcessMemoryItem],
        batterySnapshot: BatterySnapshot,
        cpuSnapshot: CPUSnapshot,
        networkSnapshot: NetworkSnapshot,
        diskIOSnapshot: DiskIOSnapshot,
        listeningPorts: [ListeningPortItem],
        tab: DesktopTab,
        storageSubTab: DesktopStorageSubTab = .explorer,
        explorerViewMode: ExplorerViewMode = .list,
        cleanerSubTab: CleanerSubTab = .devCleanup
    ) -> MacPulseViewModel {
        let vm = makePreviewInstance(
            diskSnapshot: diskSnapshot,
            folders: folders,
            memorySnapshot: memorySnapshot,
            topProcesses: topProcesses,
            batterySnapshot: batterySnapshot,
            tab: .overview
        )

        let now = Date()
        let cpuVals: [Double] = [14, 18, 26, 22, 31, 42, 38, 29, 24, 35, 32, max(12, cpuSnapshot.totalPercent)]
        let ramBase = max(40.0, memorySnapshot.usedPercent - 6.0)
        let ramVals: [Double] = [ramBase, ramBase + 1.2, ramBase + 2.0, ramBase + 1.8, ramBase + 3.4, ramBase + 4.1, ramBase + 3.8, ramBase + 4.5, ramBase + 5.1, ramBase + 5.4, ramBase + 5.8, memorySnapshot.usedPercent]
        let downVals: [Double] = [180_000, 420_000, 1_850_000, 3_400_000, 1_200_000, 680_000, 2_900_000, 4_100_000, 1_650_000, 920_000, 2_150_000, max(350_000, networkSnapshot.downloadBytesPerSec)]
        let upVals: [Double] = [45_000, 110_000, 290_000, 410_000, 190_000, 140_000, 520_000, 610_000, 280_000, 160_000, 310_000, max(95_000, networkSnapshot.uploadBytesPerSec)]
        let readVals: [Double] = [1_200_000, 4_500_000, 12_800_000, 8_200_000, 3_100_000, 6_400_000, 18_200_000, 9_500_000, 4_200_000, 7_100_000, 5_300_000, max(2_400_000, diskIOSnapshot.readBytesPerSec)]
        let writeVals: [Double] = [800_000, 2_100_000, 5_400_000, 3_900_000, 1_500_000, 2_800_000, 7_600_000, 4_100_000, 1_900_000, 3_200_000, 2_400_000, max(1_100_000, diskIOSnapshot.writeBytesPerSec)]
        let wattVals: [Double] = [28.4, 31.2, 34.8, 36.5, 38.0, 39.2, 41.0, 40.4, 39.1, 38.8, 38.5, vm.batterySnapshot?.watts ?? 38.4]
        let battPctVals: [Double] = [62, 64, 66, 68, 70, 72, 74, 76, 78, 79, 81, Double(vm.batterySnapshot?.chargePercent ?? 82)]

        func buildPoints(_ vals: [Double]) -> [TelemetryPoint] {
            vals.enumerated().map { idx, v in
                TelemetryPoint(timestamp: now.addingTimeInterval(Double(idx - vals.count + 1) * 2.0), value: v)
            }
        }

        vm.cpuSnapshot = CPUSnapshot(
            timestamp: now,
            totalPercent: cpuVals.last ?? 24,
            userPercent: (cpuVals.last ?? 24) * 0.72,
            systemPercent: (cpuVals.last ?? 24) * 0.28,
            idlePercent: max(0, 100 - (cpuVals.last ?? 24)),
            coreCount: cpuSnapshot.coreCount,
            loadAverage1m: cpuSnapshot.loadAverage1m,
            loadAverage5m: cpuSnapshot.loadAverage5m,
            loadAverage15m: cpuSnapshot.loadAverage15m
        )
        vm.networkSnapshot = NetworkSnapshot(
            timestamp: now,
            downloadBytesPerSec: downVals.last ?? 0,
            uploadBytesPerSec: upVals.last ?? 0,
            totalReceivedBytes: max(1_500_000_000, networkSnapshot.totalReceivedBytes),
            totalSentBytes: max(420_000_000, networkSnapshot.totalSentBytes)
        )
        vm.diskIOSnapshot = DiskIOSnapshot(
            timestamp: now,
            readBytesPerSec: readVals.last ?? 0,
            writeBytesPerSec: writeVals.last ?? 0,
            totalReadBytes: diskIOSnapshot.totalReadBytes,
            totalWriteBytes: diskIOSnapshot.totalWriteBytes
        )
        vm.cpuHistory = buildPoints(cpuVals)
        vm.ramHistory = buildPoints(ramVals)
        vm.netDownHistory = buildPoints(downVals)
        vm.netUpHistory = buildPoints(upVals)
        vm.diskReadHistory = buildPoints(readVals)
        vm.diskWriteHistory = buildPoints(writeVals)
        vm.batteryWattHistory = buildPoints(wattVals)
        vm.batteryPercentHistory = buildPoints(battPctVals)

        let home = FileManager.default.homeDirectoryForCurrentUser.path
        vm.explorerCurrentPath = home
        vm.explorerEntries = folders.prefix(8).map { item in
            ExplorerEntry(
                name: item.name,
                path: item.path,
                isDirectory: true,
                sizeBytes: item.sizeBytes,
                modifiedAt: now.addingTimeInterval(-3600 * 6),
                isPartialScan: item.isPartialScan,
                canMoveToTrash: StorageExplorerService.isSafeToTrash(path: item.path)
            )
        }
        vm.largeFiles = [
            LargeFileItem(name: "Docker.raw", path: "\(home)/Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw", sizeBytes: 12_840_000_000, fileExtension: "raw", modifiedAt: now.addingTimeInterval(-86400 * 2), canMoveToTrash: false),
            LargeFileItem(name: "xcode_16_installer.xip", path: "\(home)/Downloads/xcode_16_installer.xip", sizeBytes: 3_420_000_000, fileExtension: "xip", modifiedAt: now.addingTimeInterval(-86400 * 14), canMoveToTrash: true),
            LargeFileItem(name: "playwright-chromium.zip", path: "\(home)/Library/Caches/ms-playwright/chromium.zip", sizeBytes: 562_200_000, fileExtension: "zip", modifiedAt: now.addingTimeInterval(-86400 * 5), canMoveToTrash: true)
        ]
        vm.devArtifacts = [
            DevArtifactItem(projectName: "web-dashboard", artifactKind: "node_modules", path: "\(home)/Projects/web-dashboard/node_modules", sizeBytes: 1_240_000_000, modifiedAt: now.addingTimeInterval(-86400 * 18), canMoveToTrash: true),
            DevArtifactItem(projectName: "mobile-app", artifactKind: ".gradle", path: "\(home)/Projects/mobile-app/.gradle", sizeBytes: 521_900_000, modifiedAt: now.addingTimeInterval(-86400 * 9), canMoveToTrash: true),
            DevArtifactItem(projectName: "landing-site", artifactKind: ".next", path: "\(home)/Projects/landing-site/.next", sizeBytes: 348_000_000, modifiedAt: now.addingTimeInterval(-86400 * 3), canMoveToTrash: true)
        ]

        vm.listeningPorts = listeningPorts.isEmpty ? [
            ListeningPortItem(pid: 4120, processName: "node", port: 3000, address: "127.0.0.1", isCommonDevPort: true),
            ListeningPortItem(pid: 4215, processName: "vite", port: 5173, address: "127.0.0.1", isCommonDevPort: true),
            ListeningPortItem(pid: 763, processName: "ControlCenter", port: 7000, address: "*", isCommonDevPort: false)
        ] : listeningPorts

        vm.dockerStatus = DockerStatusSnapshot(
            isAvailable: true,
            isDaemonRunning: true,
            rows: [
                DockerDiskRow(typeName: "Images", totalCount: "7", activeCount: "2", sizeText: "6.42 GB", reclaimableText: "4.18 GB (65%)"),
                DockerDiskRow(typeName: "Containers", totalCount: "3", activeCount: "1", sizeText: "320 MB", reclaimableText: "180 MB (56%)"),
                DockerDiskRow(typeName: "Local Volumes", totalCount: "5", activeCount: "2", sizeText: "2.85 GB", reclaimableText: "1.90 GB (66%)"),
                DockerDiskRow(typeName: "Build Cache", totalCount: "48", activeCount: "0", sizeText: "4.54 GB", reclaimableText: "4.54 GB (100%)")
            ],
            message: nil
        )

        vm.focusSessions = [
            FocusSessionRecord(id: UUID(), completedAt: now.addingTimeInterval(-3600 * 2), label: "Deep Work", durationMinutes: 50),
            FocusSessionRecord(id: UUID(), completedAt: now.addingTimeInterval(-3600 * 5), label: "Fokus 25m", durationMinutes: 25),
            FocusSessionRecord(id: UUID(), completedAt: now.addingTimeInterval(-86400), label: "Fokus 25m", durationMinutes: 25)
        ]

        vm.devCleanupItems = [
            CleanupItem(
                title: "Xcode DerivedData",
                subtitle: "Cache kompilasi Xcode yang dapat dibangun ulang",
                categoryLabel: "Cache Toolchain",
                path: "\(home)/Library/Developer/Xcode/DerivedData",
                sizeBytes: 3_420_000_000,
                modifiedAt: now.addingTimeInterval(-86400 * 42),
                isStale30Days: true,
                isAppBundle: false,
                canMoveToTrash: true
            ),
            CleanupItem(
                title: "web-dashboard/node_modules",
                subtitle: "Artefak proyek tidak aktif (>30 hari)",
                categoryLabel: "node_modules",
                path: "\(home)/Projects/web-dashboard/node_modules",
                sizeBytes: 1_240_000_000,
                modifiedAt: now.addingTimeInterval(-86400 * 38),
                isStale30Days: true,
                isAppBundle: false,
                canMoveToTrash: true
            ),
            CleanupItem(
                title: "PNPM Store",
                subtitle: "Penyimpanan paket PNPM global",
                categoryLabel: "Cache Toolchain",
                path: "\(home)/Library/pnpm/store",
                sizeBytes: 1_710_000_000,
                modifiedAt: now.addingTimeInterval(-86400 * 3),
                isStale30Days: false,
                isAppBundle: false,
                canMoveToTrash: true
            )
        ]
        vm.installedApps = [
            InstalledAppInfo(
                name: "Xcode",
                bundleIdentifier: "com.apple.dt.Xcode",
                version: "16.2",
                path: "/Applications/Xcode.app",
                sizeBytes: 11_400_000_000,
                relatedItems: []
            ),
            InstalledAppInfo(
                name: "Docker",
                bundleIdentifier: "com.docker.docker",
                version: "4.36.0",
                path: "/Applications/Docker.app",
                sizeBytes: 2_350_000_000,
                relatedItems: []
            ),
            InstalledAppInfo(
                name: "Figma",
                bundleIdentifier: "com.figma.Desktop",
                version: "124.7.2",
                path: "/Applications/Figma.app",
                sizeBytes: 640_000_000,
                relatedItems: []
            )
        ]
        vm.selectedUninstallAppID = vm.installedApps.first?.id
        vm.selectedAppLeftovers = [
            CleanupItem(
                title: "com.apple.dt.Xcode",
                subtitle: "Caches",
                categoryLabel: "Caches",
                path: "\(home)/Library/Caches/com.apple.dt.Xcode",
                sizeBytes: 620_000_000,
                modifiedAt: now.addingTimeInterval(-86400 * 12),
                isStale30Days: false,
                isAppBundle: false,
                canMoveToTrash: true
            ),
            CleanupItem(
                title: "Xcode",
                subtitle: "Application Support",
                categoryLabel: "Application Support",
                path: "\(home)/Library/Application Support/Xcode",
                sizeBytes: 380_000_000,
                modifiedAt: now.addingTimeInterval(-86400 * 4),
                isStale30Days: false,
                isAppBundle: false,
                canMoveToTrash: true
            )
        ]
        vm.orphanItems = [
            CleanupItem(
                title: "com.oldcompany.SampleTool",
                subtitle: "Sisa di Application Support (aplikasi tidak terpasang)",
                categoryLabel: "Application Support",
                path: "\(home)/Library/Application Support/com.oldcompany.SampleTool",
                sizeBytes: 412_000_000,
                modifiedAt: now.addingTimeInterval(-86400 * 65),
                isStale30Days: true,
                isAppBundle: false,
                canMoveToTrash: true
            )
        ]
        vm.selectedCleanupIDs = [vm.devCleanupItems[0].id, vm.devCleanupItems[1].id]
        vm.healthAuditReport = QuickHealthAuditReport(
            score: 78,
            gradeLabel: "Cukup Sehat",
            diskScore: 68,
            ramScore: 86,
            batteryScore: 90,
            reclaimableBytes: 6_782_000_000,
            staleCount: 2,
            orphanCount: 1,
            recommendations: [
                "Bersihkan 2 proyek & cache >30 hari (~4,66 GB) di tab Pembersih.",
                "Periksa 1 sisa folder aplikasi terhapus (~412 MB)."
            ],
            generatedAt: now
        )

        vm.launchAgents = [
            LaunchAgentItem(
                label: "com.bitcorp.MacPulse",
                programSummary: "/Applications/MacPulse.app/Contents/MacOS/MacPulse",
                plistPath: "\(home)/Library/LaunchAgents/com.bitcorp.MacPulse.plist",
                scope: .user,
                isLoaded: true,
                isDisabled: false,
                runAtLoad: true,
                canToggle: false,
                isProtected: true
            ),
            LaunchAgentItem(
                label: "com.figma.agent",
                programSummary: "\(home)/Library/Application Support/Figma/FigmaAgent.app/Contents/MacOS/figma_agent",
                plistPath: "\(home)/Library/LaunchAgents/com.figma.agent.plist",
                scope: .user,
                isLoaded: true,
                isDisabled: false,
                runAtLoad: true,
                canToggle: true,
                isProtected: false
            ),
            LaunchAgentItem(
                label: "com.raycast.launcher",
                programSummary: "/Applications/Raycast.app/Contents/MacOS/Raycast",
                plistPath: "\(home)/Library/LaunchAgents/com.raycast.launcher.plist",
                scope: .user,
                isLoaded: false,
                isDisabled: true,
                runAtLoad: true,
                canToggle: true,
                isProtected: false
            ),
            LaunchAgentItem(
                label: "com.docker.helper",
                programSummary: "/Library/PrivilegedHelperTools/com.docker.vmnetd",
                plistPath: "/Library/LaunchAgents/com.docker.helper.plist",
                scope: .global,
                isLoaded: true,
                isDisabled: false,
                runAtLoad: true,
                canToggle: false,
                isProtected: false
            )
        ]

        vm.duplicateGroups = [
            DuplicateGroup(
                sha256: "a4b891e03c22f4189d108c4f12b3a910",
                fileSizeBytes: 1_240_000_000,
                files: [
                    DuplicateFileEntry(name: "Xcode_Command_Line_Tools.dmg", path: "\(home)/Downloads/Xcode_Command_Line_Tools.dmg", sizeBytes: 1_240_000_000, modifiedAt: now.addingTimeInterval(-86400 * 2), canMoveToTrash: true),
                    DuplicateFileEntry(name: "Xcode_Command_Line_Tools (1).dmg", path: "\(home)/Downloads/Xcode_Command_Line_Tools (1).dmg", sizeBytes: 1_240_000_000, modifiedAt: now.addingTimeInterval(-86400 * 9), canMoveToTrash: true)
                ]
            ),
            DuplicateGroup(
                sha256: "f9c210b83e71d050a22e77a8c90123ef",
                fileSizeBytes: 342_000_000,
                files: [
                    DuplicateFileEntry(name: "presentasi-produk-final.mov", path: "\(home)/Movies/presentasi-produk-final.mov", sizeBytes: 342_000_000, modifiedAt: now.addingTimeInterval(-86400 * 1), canMoveToTrash: true),
                    DuplicateFileEntry(name: "presentasi-produk-copy.mov", path: "\(home)/Desktop/presentasi-produk-copy.mov", sizeBytes: 342_000_000, modifiedAt: now.addingTimeInterval(-86400 * 6), canMoveToTrash: true)
                ]
            )
        ]

        let baselineRecords = folders.prefix(5).enumerated().map { idx, item -> FolderSizeRecord in
            let deltaOffset: Int64 = idx == 0 ? -1_850_000_000 : (idx == 1 ? -920_000_000 : 410_000_000)
            return FolderSizeRecord(name: item.name, path: item.path, sizeBytes: max(10_000_000, item.sizeBytes + deltaOffset))
        }
        let currentRecords = folders.prefix(5).map {
            FolderSizeRecord(name: $0.name, path: $0.path, sizeBytes: $0.sizeBytes)
        }
        let baseSnap = FolderTreeSnapshot(
            id: UUID(),
            timestamp: now.addingTimeInterval(-3600 * 18),
            totalUsedBytes: max(0, diskSnapshot.usedBytes - 3_180_000_000),
            freeBytes: diskSnapshot.rawFreeBytes + 3_180_000_000,
            folders: baselineRecords
        )
        let midSnap1 = FolderTreeSnapshot(
            id: UUID(),
            timestamp: now.addingTimeInterval(-3600 * 12),
            totalUsedBytes: max(0, diskSnapshot.usedBytes - 2_240_000_000),
            freeBytes: diskSnapshot.rawFreeBytes + 2_240_000_000,
            folders: currentRecords.map { FolderSizeRecord(name: $0.name, path: $0.path, sizeBytes: max(10_000_000, $0.sizeBytes - 1_450_000_000)) }
        )
        let midSnap2 = FolderTreeSnapshot(
            id: UUID(),
            timestamp: now.addingTimeInterval(-3600 * 6),
            totalUsedBytes: max(0, diskSnapshot.usedBytes - 980_000_000),
            freeBytes: diskSnapshot.rawFreeBytes + 980_000_000,
            folders: currentRecords.map { FolderSizeRecord(name: $0.name, path: $0.path, sizeBytes: max(10_000_000, $0.sizeBytes - 620_000_000)) }
        )
        let nowSnap = FolderTreeSnapshot(
            id: UUID(),
            timestamp: now,
            totalUsedBytes: diskSnapshot.usedBytes,
            freeBytes: diskSnapshot.rawFreeBytes,
            folders: currentRecords
        )
        vm.folderSnapshots = [baseSnap, midSnap1, midSnap2, nowSnap]
        vm.selectedBaselineSnapshotID = baseSnap.id

        vm.simulatorsSnapshot = XcodeSimulatorsSnapshot(
            isAvailable: true,
            simulators: [
                XcodeSimulatorItem(udid: "A1B2C3D4-0001", name: "iPhone 16 Pro", runtimeName: "iOS 18.2", state: "Shutdown", isAvailable: true, dataPath: "\(home)/Library/Developer/CoreSimulator/Devices/A1B2C3D4-0001/data", sizeBytes: 4_850_000_000),
                XcodeSimulatorItem(udid: "E5F6G7H8-0002", name: "iPad Pro 13-inch", runtimeName: "iOS 18.2", state: "Shutdown", isAvailable: true, dataPath: "\(home)/Library/Developer/CoreSimulator/Devices/E5F6G7H8-0002/data", sizeBytes: 2_120_000_000)
            ],
            totalBytes: 6_970_000_000,
            message: nil
        )

        vm.wifiHealth = WiFiHealthSnapshot(
            isConnected: true,
            interfaceName: "en0",
            ssidDisplay: "Studio-WiFi-5G",
            rssiDbm: -53,
            noiseDbm: -91,
            snrDb: 38,
            transmitRateMbps: 866,
            channelNumber: 149,
            bandLabel: "5 GHz",
            qualityLabel: "Sangat Baik",
            pingLatencyMs: 8.4,
            pingTarget: "1.1.1.1",
            message: nil
        )
        vm.processNetworkUsage = [
            ProcessNetworkUsageItem(pid: 4120, processName: "Docker", bytesIn: 342_000_000, bytesOut: 118_000_000, downloadBytesPerSec: 1_850_000, uploadBytesPerSec: 940_000, isSuspiciousBackground: true),
            ProcessNetworkUsageItem(pid: 3120, processName: "Google Chrome", bytesIn: 248_000_000, bytesOut: 42_000_000, downloadBytesPerSec: 1_240_000, uploadBytesPerSec: 185_000, isSuspiciousBackground: false),
            ProcessNetworkUsageItem(pid: 2210, processName: "Antigravity", bytesIn: 185_000_000, bytesOut: 28_000_000, downloadBytesPerSec: 420_000, uploadBytesPerSec: 92_000, isSuspiciousBackground: false),
            ProcessNetworkUsageItem(pid: 1180, processName: "cloudd", bytesIn: 19_000_000, bytesOut: 94_500_000, downloadBytesPerSec: 28_000, uploadBytesPerSec: 1_420_000, isSuspiciousBackground: true),
            ProcessNetworkUsageItem(pid: 980, processName: "node", bytesIn: 31_000_000, bytesOut: 9_500_000, downloadBytesPerSec: 84_000, uploadBytesPerSec: 24_000, isSuspiciousBackground: false)
        ]

        vm.memoryLeakSuspects = [
            MemoryLeakSuspect(
                pid: 4120,
                name: "Code Helper (Renderer)",
                isUserApp: true,
                currentBytes: 1_940_000_000,
                growthBytes: 420_000_000,
                rateMBPerMinute: 28.4,
                windowMinutes: 14.8,
                severity: .critical
            )
        ]
        vm.frozenProcesses = [
            FrozenProcessRecord(
                pid: 5510,
                name: "Adobe Photoshop",
                memoryBytes: 1_480_000_000,
                frozenAt: now.addingTimeInterval(-420)
            )
        ]
        vm.smartContextState = SmartContextState(
            activeProfile: .coding,
            isManualOverride: false,
            triggerReason: "Terdeteksi lingkungan dev/build aktif (Xcode & Docker).",
            recommendedAwakeMode: .systemOnly,
            suppressNonCriticalAlerts: false
        )
        vm.batteryDrainItems = [
            ProcessBatteryDrainItem(pid: 3120, name: "Google Chrome", isUserApp: true, cpuPercent: 42.5, memoryBytes: 1_820_000_000, estimatedWatts: 6.4, estimatedMinutesSaved: 46, isEstimateOnPluggedIn: true),
            ProcessBatteryDrainItem(pid: 4120, name: "Code Helper (Renderer)", isUserApp: true, cpuPercent: 26.8, memoryBytes: 1_940_000_000, estimatedWatts: 4.1, estimatedMinutesSaved: 28, isEstimateOnPluggedIn: true),
            ProcessBatteryDrainItem(pid: 2210, name: "Docker", isUserApp: true, cpuPercent: 18.4, memoryBytes: 1_320_000_000, estimatedWatts: 2.8, estimatedMinutesSaved: 19, isEstimateOnPluggedIn: true)
        ]

        let speedSample1 = SpeedTestResult(
            id: UUID(),
            timestamp: now,
            mode: SpeedTestMode.parallel.rawValue,
            downloadMbps: 148.4,
            uploadMbps: 42.8,
            responsivenessRPM: 1120,
            downlinkRPM: nil,
            uplinkRPM: nil,
            idleLatencyMs: 11.4,
            interfaceName: "en0",
            dlFlows: 12,
            ulFlows: 8
        )
        let speedSample2 = SpeedTestResult(
            id: UUID(),
            timestamp: now.addingTimeInterval(-3600 * 3),
            mode: SpeedTestMode.sequential.rawValue,
            downloadMbps: 136.2,
            uploadMbps: 39.5,
            responsivenessRPM: 840,
            downlinkRPM: 910,
            uplinkRPM: 770,
            idleLatencyMs: 14.2,
            interfaceName: "en0",
            dlFlows: 10,
            ulFlows: 8
        )
        let speedSample3 = SpeedTestResult(
            id: UUID(),
            timestamp: now.addingTimeInterval(-3600 * 9),
            mode: SpeedTestMode.parallel.rawValue,
            downloadMbps: 92.6,
            uploadMbps: 24.1,
            responsivenessRPM: 360,
            downlinkRPM: nil,
            uplinkRPM: nil,
            idleLatencyMs: 28.5,
            interfaceName: "en0",
            dlFlows: 8,
            ulFlows: 6
        )
        vm.latestSpeedTest = speedSample1
        vm.speedTestHistory = [speedSample1, speedSample2, speedSample3]

        vm.ssdHealth = SSDHealthSnapshot(
            isAvailable: true,
            isDetailedNVMe: true,
            modelName: "APPLE SSD AP0256Z",
            smartStatusLabel: "Terverifikasi",
            percentageUsed: 6,
            healthRemainingPercent: 94,
            availableSparePercent: 100,
            temperatureCelsius: 38.5,
            dataUnitsReadBytes: 18_420_000_000_000,
            dataUnitsWrittenBytes: 14_260_000_000_000,
            powerOnHours: 1482,
            powerCycles: 326,
            unsafeShutdowns: 3,
            mediaErrors: 0,
            criticalWarning: 0,
            sourceNote: "Dibaca langsung dari IOKit NVMe S.M.A.R.T. UserClient."
        )
        vm.hardwareSensors = HardwareSensorsSnapshot(
            timestamp: now,
            isAvailable: true,
            cpuCelsius: 54.2,
            gpuCelsius: 48.6,
            ssdCelsius: 38.5,
            batteryCelsius: 32.8,
            peakCelsius: 54.2,
            fans: [
                FanReadingItem(id: "fan-0", index: 0, currentRPM: 1840, minRPM: 1200, maxRPM: 5800)
            ],
            isFanless: false,
            allReadings: [],
            sourceNote: "Dibaca real-time dari sensor HID Apple Silicon (14 titik suhu)."
        )
        vm.tempHistory = buildPoints([46, 47, 48, 50, 52, 54, 53, 55, 58, 56, 54, 53, 54, 55, 54.2])
        vm.networkDoctorReport = NetworkDoctorReport(
            timestamp: now,
            gatewayIP: "192.168.1.1",
            gatewayPingMs: 3.4,
            internetPingMs: 14.2,
            currentDNSServers: ["192.168.1.1"],
            dnsBenchmarks: [
                DNSBenchmarkItem(id: "sys", name: "DNS Sistem (192.168.1.1)", serverIP: nil, latencyMs: 44.0, isCurrentSystem: true, isFastest: false),
                DNSBenchmarkItem(id: "cf", name: "Cloudflare (1.1.1.1)", serverIP: "1.1.1.1", latencyMs: 12.0, isCurrentSystem: false, isFastest: true),
                DNSBenchmarkItem(id: "gg", name: "Google (8.8.8.8)", serverIP: "8.8.8.8", latencyMs: 21.0, isCurrentSystem: false, isFastest: false),
                DNSBenchmarkItem(id: "q9", name: "Quad9 (9.9.9.9)", serverIP: "9.9.9.9", latencyMs: 27.0, isCurrentSystem: false, isFastest: false)
            ],
            diagnosisTitle: "DNS Sistem Lebih Lambat dari Alternatif",
            diagnosisDetail: "DNS saat ini 44 ms vs Cloudflare (1.1.1.1) 12 ms. Ganti DNS ke opsi tercepat atau flush cache.",
            diagnosisLevel: .warning
        )
        vm.updateCheckResult = UpdateCheckResult(
            checkedAt: now,
            currentVersion: "6.0.0",
            latestVersion: "6.0.0",
            hasUpdate: false,
            releaseURL: "https://github.com/trisnaadetia/MacPulse/releases",
            releaseNotes: nil,
            statusMessage: "MacPulse sudah versi terbaru (v6.0.0)."
        )

        vm.bluetoothPeripherals = [
            BluetoothPeripheralBattery(id: "bt-airpods", name: "AirPods Pro (Gen 2)", kindLabel: "AirPods", symbolName: "airpodspro", mainPercent: nil, leftPercent: 85, rightPercent: 80, casePercent: 62, transportLabel: "Bluetooth"),
            BluetoothPeripheralBattery(id: "bt-mouse", name: "Magic Mouse", kindLabel: "Mouse", symbolName: "magicmouse.fill", mainPercent: 14, leftPercent: nil, rightPercent: nil, casePercent: nil, transportLabel: "Bluetooth"),
            BluetoothPeripheralBattery(id: "bt-kbd", name: "Magic Keyboard", kindLabel: "Keyboard", symbolName: "keyboard.fill", mainPercent: 72, leftPercent: nil, rightPercent: nil, casePercent: nil, transportLabel: "Bluetooth")
        ]
        vm.apfsLocalSnapshots = [
            APFSLocalSnapshotItem(id: "tm-1", name: "com.apple.TimeMachine.2026-12-26-091500.local", dateTag: "2026-12-26-091500", kindLabel: "Time Machine Lokal", canDelete: true),
            APFSLocalSnapshotItem(id: "os-1", name: "com.apple.os.update-5EAEB3CC0279", dateTag: nil, kindLabel: "Snapshot Update macOS (Dilindungi)", canDelete: false)
        ]
        vm.staleInstallers = [
            StaleInstallerItem(id: "inst-1", name: "Docker-4.36.dmg", path: "\(home)/Downloads/Docker-4.36.dmg", fileExtension: "DMG", sizeBytes: 642_000_000, modifiedAt: now.addingTimeInterval(-86400 * 19), ageDays: 19, canMoveToTrash: true),
            StaleInstallerItem(id: "inst-2", name: "Node-v22-Installer.pkg", path: "\(home)/Downloads/Node-v22-Installer.pkg", fileExtension: "PKG", sizeBytes: 118_500_000, modifiedAt: now.addingTimeInterval(-86400 * 31), ageDays: 31, canMoveToTrash: true)
        ]
        vm.diskBenchmarkResult = DiskBenchmarkResult(
            timestamp: now,
            sampleSizeMB: 128,
            writeMBps: 2410.0,
            readMBps: 2840.0,
            freeDiskPercentAtTest: 18.4,
            gradeLabel: "Sangat Cepat",
            advisoryNote: "Kecepatan sekuensial NVMe sangat baik untuk multitasking berat, kompilasi proyek, dan Swap memori."
        )
        vm.hardwarePorts = HardwarePortsSnapshot(
            timestamp: now,
            devices: [
                ConnectedPortDevice(id: "tb-dock", name: "CalDigit TS4 Dock", busType: "Thunderbolt / USB4", speedLabel: "40 Gbps", vendorName: "CalDigit", currentLabel: nil),
                ConnectedPortDevice(id: "usb-ssd", name: "Samsung T7 Shield", busType: "USB", speedLabel: "10 Gbps", vendorName: "Samsung", currentLabel: "900 mA")
            ],
            sourceNote: "Terdeteksi 2 perangkat pada bus USB / Thunderbolt."
        )
        vm.privacyStatus = PrivacyLiveStatus(
            timestamp: now,
            isMicrophoneActive: true,
            isCameraActive: false,
            activeMediaApps: ["Zoom", "Google Chrome"],
            clipboardCountdownSeconds: 142,
            clipboardHasSensitivePattern: true,
            clipboardAutoClearedCount: 2
        )
        vm.incidentTimeline = [
            SystemIncidentItem(id: "inc-1", timestamp: now.addingTimeInterval(-1800), kind: .thermal, title: "Lonjakan Suhu CPU (84 °C)", detail: "Suhu SoC melewati ambang 80 °C saat kompilasi paralel.", metricLabel: "84 °C", culprits: ["swiftc", "Xcode", "Docker"], logPath: nil),
            SystemIncidentItem(id: "inc-2", timestamp: now.addingTimeInterval(-7200), kind: .swap, title: "Lonjakan Swap SSD (+2,4 GB)", detail: "Swap naik cepat akibat beberapa tab browser & container aktif.", metricLabel: "+2.4 GB", culprits: ["Google Chrome", "Docker Desktop"], logPath: nil),
            SystemIncidentItem(id: "inc-3", timestamp: now.addingTimeInterval(-19400), kind: .crash, title: "Crash Aplikasi: PreviewHelper", detail: "Tercatat oleh macOS di DiagnosticReports.", metricLabel: "Crash", culprits: ["PreviewHelper"], logPath: "\(home)/Library/Logs/DiagnosticReports/PreviewHelper.ips")
        ]
        vm.widgetLastSyncedAt = now

        vm.systemJunkGroups = [
            SystemJunkGroup(
                kind: .browserCaches,
                summary: "Cache sementara dari Safari, Chrome, Arc, Brave, Firefox, dan Edge.",
                icon: "globe",
                defaultSelected: true,
                items: [
                    CleanupItem(title: "Google Chrome: Default Cache", subtitle: "Cache Browser", categoryLabel: "Cache Browser", path: "\(home)/Library/Caches/Google/Chrome/Default", sizeBytes: 1_180_000_000, modifiedAt: now, isStale30Days: false, isAppBundle: false, canMoveToTrash: true)
                ]
            ),
            SystemJunkGroup(
                kind: .logs,
                summary: "Log aplikasi dan laporan crash diagnostik di ~/Library/Logs.",
                icon: "doc.text.magnifyingglass",
                defaultSelected: true,
                items: [
                    CleanupItem(title: "DiagnosticReports", subtitle: "Log Sistem", categoryLabel: "Log Sistem", path: "\(home)/Library/Logs/DiagnosticReports", sizeBytes: 315_000_000, modifiedAt: now.addingTimeInterval(-86400 * 6), isStale30Days: false, isAppBundle: false, canMoveToTrash: true)
                ]
            ),
            SystemJunkGroup(
                kind: .oldInstallers,
                summary: "Installer .dmg dan .pkg di Downloads yang lebih dari 14 hari.",
                icon: "shippingbox.fill",
                defaultSelected: true,
                items: [
                    CleanupItem(title: "Docker-4.35.dmg", subtitle: "Installer lama di Downloads (>14 hari)", categoryLabel: "Installer Lama", path: "\(home)/Downloads/Docker-4.35.dmg", sizeBytes: 645_000_000, modifiedAt: now.addingTimeInterval(-86400 * 21), isStale30Days: true, isAppBundle: false, canMoveToTrash: true)
                ]
            ),
            SystemJunkGroup(
                kind: .mailDownloads,
                summary: "Salinan cache lampiran Apple Mail yang sudah pernah dibuka.",
                icon: "envelope.fill",
                defaultSelected: true,
                items: [
                    CleanupItem(title: "Proposal-Q4.pdf", subtitle: "Lampiran Mail", categoryLabel: "Lampiran Mail", path: "\(home)/Library/Mail Downloads/Proposal-Q4.pdf", sizeBytes: 84_000_000, modifiedAt: now.addingTimeInterval(-86400 * 11), isStale30Days: false, isAppBundle: false, canMoveToTrash: true)
                ]
            ),
            SystemJunkGroup(
                kind: .brokenLoginItems,
                summary: "File LaunchAgent pengguna yang target aplikasinya sudah tidak ada.",
                icon: "exclamationmark.arrow.triangle.2.circlepath",
                defaultSelected: true,
                items: []
            ),
            SystemJunkGroup(
                kind: .iosBackups,
                summary: "Backup iPhone/iPad lokal (opsional, tidak dicentang otomatis).",
                icon: "iphone",
                defaultSelected: false,
                items: []
            )
        ]
        vm.selectedJunkGroupIDs = Set(vm.systemJunkGroups.filter { $0.defaultSelected && !$0.items.isEmpty }.map(\.id))

        vm.browserProfiles = [
            BrowserCleanProfile(
                browser: .chrome,
                isInstalled: true,
                isRunning: true,
                categories: [
                    BrowserCategoryEntry(browser: .chrome, category: .cache, paths: ["\(home)/Library/Caches/Google/Chrome"], sizeBytes: 1_180_000_000, itemCount: 3, requiresFullDiskAccess: false),
                    BrowserCategoryEntry(browser: .chrome, category: .cookies, paths: ["\(home)/Library/Application Support/Google/Chrome/Default/Cookies"], sizeBytes: 18_400_000, itemCount: 1, requiresFullDiskAccess: false),
                    BrowserCategoryEntry(browser: .chrome, category: .history, paths: ["\(home)/Library/Application Support/Google/Chrome/Default/History"], sizeBytes: 34_200_000, itemCount: 1, requiresFullDiskAccess: false)
                ]
            ),
            BrowserCleanProfile(
                browser: .safari,
                isInstalled: true,
                isRunning: false,
                categories: [
                    BrowserCategoryEntry(browser: .safari, category: .cache, paths: ["\(home)/Library/Caches/com.apple.Safari"], sizeBytes: 245_000_000, itemCount: 2, requiresFullDiskAccess: false),
                    BrowserCategoryEntry(browser: .safari, category: .cookies, paths: [], sizeBytes: 0, itemCount: 0, requiresFullDiskAccess: true),
                    BrowserCategoryEntry(browser: .safari, category: .history, paths: [], sizeBytes: 0, itemCount: 0, requiresFullDiskAccess: true)
                ]
            ),
            BrowserCleanProfile(
                browser: .brave,
                isInstalled: true,
                isRunning: false,
                categories: [
                    BrowserCategoryEntry(browser: .brave, category: .cache, paths: ["\(home)/Library/Caches/BraveSoftware/Brave-Browser"], sizeBytes: 412_000_000, itemCount: 2, requiresFullDiskAccess: false),
                    BrowserCategoryEntry(browser: .brave, category: .cookies, paths: ["\(home)/Library/Application Support/BraveSoftware/Brave-Browser/Default/Cookies"], sizeBytes: 6_200_000, itemCount: 1, requiresFullDiskAccess: false),
                    BrowserCategoryEntry(browser: .brave, category: .history, paths: ["\(home)/Library/Application Support/BraveSoftware/Brave-Browser/Default/History"], sizeBytes: 11_500_000, itemCount: 1, requiresFullDiskAccess: false)
                ]
            )
        ]
        vm.selectedBrowserCategoryIDs = [
            BrowserCategoryEntry(browser: .chrome, category: .cache, paths: [], sizeBytes: 0, itemCount: 0, requiresFullDiskAccess: false).id,
            BrowserCategoryEntry(browser: .safari, category: .cache, paths: [], sizeBytes: 0, itemCount: 0, requiresFullDiskAccess: false).id,
            BrowserCategoryEntry(browser: .brave, category: .cache, paths: [], sizeBytes: 0, itemCount: 0, requiresFullDiskAccess: false).id
        ]

        vm.scannedPhotoCount = 86
        vm.similarPhotoGroups = [
            SimilarPhotoGroup(
                id: "sim-preview-1",
                photos: [
                    AnalyzedPhotoItem(name: "IMG_4821.HEIC", path: "\(home)/Pictures/IMG_4821.HEIC", sizeBytes: 4_850_000, pixelWidth: 4032, pixelHeight: 3024, modifiedAt: now.addingTimeInterval(-86400 * 3), dHash: 0xAA11, sharpnessScore: 164.2, meanLuminance: 132.0, issueKind: nil, canMoveToTrash: true),
                    AnalyzedPhotoItem(name: "IMG_4822_copy.HEIC", path: "\(home)/Pictures/IMG_4822_copy.HEIC", sizeBytes: 4_620_000, pixelWidth: 4032, pixelHeight: 3024, modifiedAt: now.addingTimeInterval(-86400 * 3), dHash: 0xAA13, sharpnessScore: 98.4, meanLuminance: 129.0, issueKind: nil, canMoveToTrash: true)
                ]
            )
        ]
        vm.blurryPhotos = [
            AnalyzedPhotoItem(name: "IMG_4790_blur.jpg", path: "\(home)/Desktop/IMG_4790_blur.jpg", sizeBytes: 3_120_000, pixelWidth: 3024, pixelHeight: 4032, modifiedAt: now.addingTimeInterval(-86400 * 7), dHash: 0x1100, sharpnessScore: 11.8, meanLuminance: 114.0, issueKind: .blurry, canMoveToTrash: true),
            AnalyzedPhotoItem(name: "IMG_4712_gelap.jpg", path: "\(home)/Downloads/IMG_4712_gelap.jpg", sizeBytes: 2_640_000, pixelWidth: 4032, pixelHeight: 3024, modifiedAt: now.addingTimeInterval(-86400 * 12), dHash: 0x0012, sharpnessScore: 18.5, meanLuminance: 21.0, issueKind: .tooDark, canMoveToTrash: true)
        ]

        vm.isDesktopWindowOpen = true
        vm.desktopTab = tab
        vm.desktopStorageSubTab = storageSubTab
        vm.explorerViewMode = explorerViewMode
        vm.cleanerSubTab = cleanerSubTab
        vm.isAwakeActive = true
        vm.awakeRemainingSeconds = 2415
        vm.awakeTotalSeconds = 3600
        vm.isFocusRunning = true
        vm.focusRemainingSeconds = 1120
        vm.focusTotalSeconds = 1500
        return vm
    }

    // MARK: - Overall Health

    var overallHealth: HealthLevel {
        var levels: [HealthLevel] = []
        if let d = diskSnapshot { levels.append(d.healthLevel(settings: settings)) }
        if let m = memorySnapshot { levels.append(m.healthLevel(settings: settings)) }
        if let b = batterySnapshot, b.isAvailable { levels.append(b.healthLevel(settings: settings)) }
        if levels.contains(.critical) { return .critical }
        if levels.contains(.warning) { return .warning }
        return .healthy
    }

    var liveHealthScore: Int {
        var score = 100
        if let d = diskSnapshot {
            if d.usedPercent >= 95.0 { score -= 28 }
            else if d.usedPercent >= 90.0 { score -= 20 }
            else if d.usedPercent >= 80.0 { score -= 10 }
        }
        if let m = memorySnapshot {
            if m.pressure == .critical { score -= 22 }
            else if m.pressure == .warning { score -= 12 }
            if m.swapUsedBytes >= 6_000_000_000 { score -= 8 }
            else if m.swapUsedBytes >= 3_000_000_000 { score -= 4 }
            switch m.thermal {
            case .critical: score -= 18
            case .serious: score -= 10
            case .fair: score -= 4
            case .nominal: break
            }
        }
        if let b = batterySnapshot, b.isAvailable, b.healthPercent < 80 {
            score -= 8
        }
        return min(100, max(15, score))
    }

    var liveHealthSummaryText: String {
        switch overallHealth {
        case .critical: return "Perlu Tindakan"
        case .warning: return "Perlu Perhatian"
        case .healthy:
            return liveHealthScore >= 85 ? "Optimal" : "Cukup Baik"
        }
    }

    // MARK: - Monitoring Lifecycle

    func startMonitoring() {
        memoryWatchdogService.recoverStaleFrozenProcesses()
        frozenProcesses = memoryWatchdogService.frozenRecords
        refreshAll(forceHistoryLog: true)

        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleSecondTick()
            }
        }

        restartLiveTimer()

        diskTimer?.invalidate()
        diskTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshDiskOnly(forceHistoryLog: false)
            }
        }

        restartFolderTimer()
    }

    private func restartLiveTimer() {
        liveTimer?.invalidate()
        let interval: TimeInterval = isDesktopWindowOpen ? 2.0 : 5.0
        liveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshLiveTelemetry()
            }
        }
    }

    func stopMonitoring() {
        tickTimer?.invalidate()
        liveTimer?.invalidate()
        diskTimer?.invalidate()
        folderTimer?.invalidate()
        tickTimer = nil
        liveTimer = nil
        diskTimer = nil
        folderTimer = nil
        _ = memoryWatchdogService.thawAllProcesses()
        frozenProcesses = []
        activeSpeedTestProcess?.terminate()
        activeSpeedTestProcess = nil
        awakeService.deactivate()
    }

    private func restartFolderTimer() {
        folderTimer?.invalidate()
        let sec = TimeInterval(max(1, settings.folderScanIntervalMinutes) * 60)
        folderTimer = Timer.scheduledTimer(withTimeInterval: sec, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFoldersOnly()
            }
        }
    }

    func refreshAll(forceHistoryLog: Bool = true) {
        refreshLiveTelemetry()
        refreshDiskOnly(forceHistoryLog: forceHistoryLog)
        refreshFoldersOnly()
    }

    func refreshLiveTelemetry() {
        let currentSettings = settings
        let procLimit = isDesktopWindowOpen ? 40 : 15
        let ssdTempFallback = ssdHealth?.temperatureCelsius
        workerQueue.async { [weak self] in
            let telemetry = SystemTelemetryService.shared
            let mem = MemoryMonitorService.fetchMemorySnapshot()
            let procs = telemetry.fetchProcessesWithCPU(limit: procLimit)
            let batt = BatteryMonitorService.fetchBatterySnapshot()
            let cpu = telemetry.sampleCPU()
            let net = telemetry.sampleNetwork()
            let diskIO = telemetry.sampleDiskIO()
            let sensors = HardwareSensorsService.fetchSnapshot(
                batteryFallbackCelsius: batt.temperatureCelsius,
                ssdFallbackCelsius: ssdTempFallback
            )

            Task { @MainActor in
                guard let self else { return }
                let now = Date()
                self.memorySnapshot = mem
                self.topProcesses = procs
                self.batterySnapshot = batt
                self.cpuSnapshot = cpu
                self.networkSnapshot = net
                self.diskIOSnapshot = diskIO
                self.hardwareSensors = sensors
                self.lastLivePoll = now

                self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: cpu.totalPercent), to: &self.cpuHistory)
                self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: mem.usedPercent), to: &self.ramHistory)
                self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: net.downloadBytesPerSec), to: &self.netDownHistory)
                self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: net.uploadBytesPerSec), to: &self.netUpHistory)
                self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: diskIO.readBytesPerSec), to: &self.diskReadHistory)
                self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: diskIO.writeBytesPerSec), to: &self.diskWriteHistory)
                if let temp = sensors.cpuCelsius ?? sensors.peakCelsius {
                    self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: temp), to: &self.tempHistory)
                }
                if batt.isAvailable {
                    self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: batt.watts), to: &self.batteryWattHistory)
                    self.appendTelemetryPoint(TelemetryPoint(timestamp: now, value: Double(batt.chargePercent)), to: &self.batteryPercentHistory)
                }

                self.notificationService.evaluateMemory(
                    snapshot: mem,
                    topProcesses: procs,
                    settings: currentSettings,
                    suppressNonCritical: self.smartContextState.suppressNonCriticalAlerts
                )
                self.notificationService.evaluateBattery(
                    snapshot: batt,
                    settings: currentSettings,
                    suppressNonCritical: self.smartContextState.suppressNonCriticalAlerts
                )
                self.checkAwakeBatterySafety()
                self.evaluateSmartContextAndDrain(mem: mem, cpu: cpu, procs: procs, batt: batt)
                self.evaluateSmartAppTriggers()
                self.evaluateMemoryWatchdog(procs: procs)
                self.evaluateAnomalies(mem: mem, procs: procs, batt: batt)
                self.pollLiveNetworkIfNeeded()

                // v6.0 live privacy & incident checks
                let mediaStatus = PrivacyGuardService.fetchLiveMediaStatus(
                    countdownSeconds: self.clipboardMonitor.remainingSeconds(at: now),
                    hasSensitivePattern: self.clipboardMonitor.hasSensitivePattern,
                    autoClearedCount: self.clipboardMonitor.autoClearedCount
                )
                self.privacyStatus = mediaStatus

                let peakTemp = sensors.cpuCelsius ?? sensors.peakCelsius ?? 0
                if peakTemp >= currentSettings.thermalIncidentThresholdC || mem.thermal == .serious || mem.thermal == .critical {
                    let topNames = procs.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(3).map(\.name)
                    if self.incidentStore.recordIncidentIfNeeded(
                        kind: .thermal,
                        title: peakTemp > 0 ? String(format: "Lonjakan Suhu CPU (%.0f °C)", peakTemp) : "Tekanan Suhu \(mem.thermal.label)",
                        detail: "Suhu melewati ambang \(Int(currentSettings.thermalIncidentThresholdC)) °C saat beban aktif.",
                        metricLabel: peakTemp > 0 ? String(format: "%.0f °C", peakTemp) : mem.thermal.label,
                        culprits: topNames,
                        now: now
                    ) {
                        self.incidentTimeline = self.incidentStore.loadCombinedTimeline()
                    }
                }
                if self.prevSwapForIncident > 0 && (mem.swapUsedBytes - self.prevSwapForIncident) >= 2_000_000_000 {
                    let delta = mem.swapUsedBytes - self.prevSwapForIncident
                    let topNames = procs.prefix(3).map(\.name)
                    if self.incidentStore.recordIncidentIfNeeded(
                        kind: .swap,
                        title: "Lonjakan Swap SSD (+\(ByteFormatting.format(delta)))",
                        detail: "Swap SSD naik drastis hingga \(ByteFormatting.format(mem.swapUsedBytes)).",
                        metricLabel: "+\(ByteFormatting.format(delta))",
                        culprits: topNames,
                        now: now
                    ) {
                        self.incidentTimeline = self.incidentStore.loadCombinedTimeline()
                    }
                }
                if self.prevSwapForIncident == 0 || mem.swapUsedBytes < self.prevSwapForIncident {
                    self.prevSwapForIncident = mem.swapUsedBytes
                }

                if self.lastPeripheralPollAt == nil || now.timeIntervalSince(self.lastPeripheralPollAt!) >= 30.0 {
                    self.lastPeripheralPollAt = now
                    self.refreshBluetoothPeripherals()
                }
                if self.lastWidgetSyncAt == nil || now.timeIntervalSince(self.lastWidgetSyncAt!) >= 60.0 {
                    self.lastWidgetSyncAt = now
                    self.syncWidgetSnapshot(reload: true)
                }
            }
        }
    }

    private func appendTelemetryPoint(_ point: TelemetryPoint, to array: inout [TelemetryPoint]) {
        array.append(point)
        if array.count > 60 {
            array.removeFirst(array.count - 60)
        }
    }

    func refreshDiskOnly(forceHistoryLog: Bool) {
        let currentFolders = folders
        let currentSettings = settings
        workerQueue.async { [weak self] in
            let snap = DiskMonitorService.fetchDiskSnapshot()
            Task { @MainActor in
                guard let self else { return }
                self.diskSnapshot = snap
                self.lastDiskCheck = snap.timestamp
                self.history = self.historyStore.recordIfNeeded(
                    snapshot: snap,
                    folders: currentFolders,
                    force: forceHistoryLog
                )
                self.notificationService.evaluateStorage(
                    snapshot: snap,
                    folders: currentFolders,
                    settings: currentSettings,
                    suppressNonCritical: self.smartContextState.suppressNonCriticalAlerts
                )
            }
        }
    }

    func refreshFoldersOnly() {
        guard !isScanningFolders else { return }
        isScanningFolders = true
        let prevSizes = previousFolderSizes

        workerQueue.async { [weak self] in
            let scanned = DiskMonitorService.scanTrackedFolders(previousSizes: prevSizes)
            let snap = DiskMonitorService.fetchDiskSnapshot()
            let ssd = SSDHealthService.fetchSSDHealth()
            let trashURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
            let trashBytes = DiskMonitorService.directoryAllocatedSize(at: trashURL, timeBudget: 1.0).bytes
            Task { @MainActor in
                guard let self else { return }
                self.folders = scanned
                self.diskSnapshot = snap
                self.ssdHealth = ssd
                self.trashSizeBytes = trashBytes
                self.lastDiskCheck = snap.timestamp
                self.lastFolderScan = Date()
                self.isScanningFolders = false

                var nextPrev: [String: Int64] = [:]
                for item in scanned {
                    nextPrev[item.path] = item.sizeBytes
                }
                self.previousFolderSizes = nextPrev

                self.history = self.historyStore.recordIfNeeded(
                    snapshot: snap,
                    folders: scanned,
                    force: false
                )
                let recordedSnaps = self.folderSnapshotStore.recordSnapshot(
                    disk: snap,
                    folders: scanned,
                    force: false
                )
                self.folderSnapshots = recordedSnaps
                if self.selectedBaselineSnapshotID == nil {
                    self.selectedBaselineSnapshotID = recordedSnaps.first?.id
                }
                self.notificationService.evaluateStorage(
                    snapshot: snap,
                    folders: scanned,
                    settings: self.settings,
                    suppressNonCritical: self.smartContextState.suppressNonCriticalAlerts
                )
                self.notificationService.evaluateMaintenanceDigest(
                    reclaimableBytes: self.totalReclaimableBytes,
                    trashBytes: trashBytes,
                    settings: self.settings,
                    suppressNonCritical: self.smartContextState.suppressNonCriticalAlerts
                )
                self.refreshSnapshotsAndInstallers()
                self.refreshIncidentTimeline()
            }
        }
    }

    // MARK: - Awake & Focus Controls

    private func handleSecondTick() {
        if isAwakeActive, let remaining = awakeRemainingSeconds {
            if remaining <= 1 {
                stopAwake(reason: "Durasi Keep-Awake selesai.")
            } else {
                awakeRemainingSeconds = remaining - 1
            }
        }

        if isAwakeActive {
            checkAwakeBatterySafety()
        }

        let clip = clipboardMonitor.tick(now: Date(), settings: settings)
        if clip.didAutoClear {
            showToast("Clipboard sensitif dibersihkan otomatis.")
        }
        if privacyStatus.clipboardCountdownSeconds != clip.countdown ||
            privacyStatus.clipboardHasSensitivePattern != clip.isSensitive ||
            privacyStatus.clipboardAutoClearedCount != clipboardMonitor.autoClearedCount {
            privacyStatus = PrivacyLiveStatus(
                timestamp: Date(),
                isMicrophoneActive: privacyStatus.isMicrophoneActive,
                isCameraActive: privacyStatus.isCameraActive,
                activeMediaApps: privacyStatus.activeMediaApps,
                clipboardCountdownSeconds: clip.countdown,
                clipboardHasSensitivePattern: clip.isSensitive,
                clipboardAutoClearedCount: clipboardMonitor.autoClearedCount
            )
        }

        if isFocusRunning && !isFocusPaused {
            if focusRemainingSeconds <= 1 {
                let finishedLabel = focusLabel
                let completedMins = max(1, Int(round(Double(focusTotalSeconds) / 60.0)))
                isFocusRunning = false
                isFocusPaused = false
                focusRemainingSeconds = 0
                focusSessions = focusHistoryStore.recordSession(label: finishedLabel, durationMinutes: completedMins)
                if focusKeepAwakeLinked && isAwakeActive {
                    stopAwake(reason: nil)
                }
                notificationService.notifyFocusCompleted(label: finishedLabel)
                showToast("Sesi fokus selesai: \(finishedLabel)")
            } else {
                focusRemainingSeconds -= 1
            }
        }
    }

    func startAwake(durationMinutes: Int?) {
        if let batt = batterySnapshot,
           batt.isAvailable && !batt.isPluggedIn &&
           settings.awakeAutoStopBatteryEnabled &&
           batt.chargePercent <= settings.awakeAutoStopBatteryPercent {
            showToast("Baterai ≤\(settings.awakeAutoStopBatteryPercent)% (tidak dicas). Hubungkan charger untuk Keep-Awake.")
            return
        }

        awakeAutoStoppedReason = nil
        dismissedAutoAwakeProfile = nil
        if awakeService.activate(mode: awakeMode, reason: "MacPulse Keep-Awake") {
            isAwakeActive = true
            if let mins = durationMinutes, mins > 0 {
                let total = mins * 60
                awakeTotalSeconds = total
                awakeRemainingSeconds = total
                showToast("Keep-Awake aktif (\(mins) menit).")
            } else {
                awakeTotalSeconds = nil
                awakeRemainingSeconds = nil
                showToast("Keep-Awake aktif (tanpa batas).")
            }
        } else {
            showToast("Gagal membuat IOPMAssertion.")
        }
    }

    func stopAwake(reason: String? = nil, markContextDismissed: Bool = true) {
        if markContextDismissed && contextActivatedAwake {
            dismissedAutoAwakeProfile = smartContextState.activeProfile
        }
        contextActivatedAwake = false
        awakeTriggeredByApp = nil
        awakeService.deactivate()
        isAwakeActive = false
        awakeRemainingSeconds = nil
        awakeTotalSeconds = nil
        if let reason {
            showToast(reason)
        }
    }

    func setAwakeMode(_ mode: AwakeMode) {
        awakeMode = mode
        if isAwakeActive {
            _ = awakeService.activate(mode: mode, reason: "MacPulse Keep-Awake")
            showToast("Mode diubah: \(mode.label)")
        }
    }

    func checkAwakeBatterySafety() {
        guard isAwakeActive,
              settings.awakeAutoStopBatteryEnabled,
              let batt = batterySnapshot,
              batt.isAvailable,
              !batt.isPluggedIn,
              batt.chargePercent <= settings.awakeAutoStopBatteryPercent else {
            return
        }

        stopAwake(reason: nil)
        awakeAutoStoppedReason = "Dihentikan otomatis karena baterai mencapai \(batt.chargePercent)% (tidak dicas)."
        notificationService.notifyAwakeAutoStopped(batteryPercent: batt.chargePercent)
        showToast("Keep-Awake berhenti otomatis (baterai \(batt.chargePercent)%).")
    }

    func selectFocusPreset(label: String, minutes: Int) {
        focusLabel = label
        focusTotalSeconds = minutes * 60
        focusRemainingSeconds = minutes * 60
        isFocusRunning = false
        isFocusPaused = false
    }

    func startOrResumeFocus() {
        if focusRemainingSeconds <= 0 {
            focusRemainingSeconds = max(60, focusTotalSeconds)
        }
        isFocusRunning = true
        isFocusPaused = false
        if focusKeepAwakeLinked && !isAwakeActive {
            let mins = max(1, Int(ceil(Double(focusRemainingSeconds) / 60.0)))
            startAwake(durationMinutes: mins)
        }
    }

    func togglePauseFocus() {
        guard isFocusRunning else { return }
        isFocusPaused.toggle()
    }

    func resetFocus() {
        isFocusRunning = false
        isFocusPaused = false
        focusRemainingSeconds = focusTotalSeconds
    }

    // MARK: - Smart App-Triggered Keep-Awake & Desktop Scanners

    func evaluateSmartAppTriggers() {
        guard settings.smartAwakeTriggersEnabled, !settings.smartAwakeTriggerApps.isEmpty else {
            if awakeTriggeredByApp != nil && !contextActivatedAwake {
                stopAwake(reason: "Auto Keep-Awake dimatikan.", markContextDismissed: false)
            }
            return
        }

        let runningNames = NSWorkspace.shared.runningApplications.compactMap { $0.localizedName?.lowercased() }
        let procNames = topProcesses.map { $0.name.lowercased() }
        let allActive = runningNames + procNames

        let matchedApp = settings.smartAwakeTriggerApps.first { trigger in
            let q = trigger.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !q.isEmpty else { return false }
            return allActive.contains { $0.contains(q) }
        }

        if let matched = matchedApp {
            if !isAwakeActive {
                if let batt = batterySnapshot,
                   batt.isAvailable && !batt.isPluggedIn &&
                   settings.awakeAutoStopBatteryEnabled &&
                   batt.chargePercent <= settings.awakeAutoStopBatteryPercent {
                    return
                }
                if awakeService.activate(mode: awakeMode, reason: "MacPulse Smart Trigger: \(matched)") {
                    isAwakeActive = true
                    awakeTriggeredByApp = matched
                    awakeTotalSeconds = nil
                    awakeRemainingSeconds = nil
                    awakeAutoStoppedReason = nil
                }
            }
        } else if awakeTriggeredByApp != nil && !contextActivatedAwake {
            stopAwake(reason: "Aplikasi pemicu selesai; Keep-Awake otomatis dimatikan.", markContextDismissed: false)
        }
    }

    func addSmartAwakeTriggerApp() {
        let trimmed = newTriggerAppInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !settings.smartAwakeTriggerApps.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            settings.smartAwakeTriggerApps.append(trimmed)
        }
        newTriggerAppInput = ""
    }

    func removeSmartAwakeTriggerApp(_ appName: String) {
        settings.smartAwakeTriggerApps.removeAll { $0 == appName }
    }

    func refreshDesktopOnAppear() {
        if explorerEntries.isEmpty { scanExplorer(at: explorerCurrentPath) }
        if listeningPorts.isEmpty { scanListeningPorts() }
        if dockerStatus == nil { scanDockerStatus() }
        checkPermissionsStatus()
        if !isPreviewMode && !settings.hasCompletedOnboardingV22 {
            isOnboardingPresented = true
            onboardingStep = 0
        }
    }

    func scanExplorer(at path: String) {
        guard !isScanningExplorer else { return }
        explorerCurrentPath = path
        explorerError = nil
        isScanningExplorer = true
        workerQueue.async { [weak self] in
            let result = StorageExplorerService.scanDirectoryChildrenWithResult(at: path, totalBudget: 5.0)
            Task { @MainActor in
                self?.explorerEntries = result.entries
                self?.explorerError = result.errorMessage
                self?.isScanningExplorer = false
            }
        }
    }

    func navigateExplorerUp() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let currentURL = URL(fileURLWithPath: explorerCurrentPath)
        let parent = currentURL.deletingLastPathComponent().path
        if parent.count >= home.count {
            scanExplorer(at: parent)
        } else if explorerCurrentPath != "/" {
            scanExplorer(at: parent)
        }
    }

    func scanLargeFiles(customRoot: String? = nil) {
        guard !isScanningLargeFiles else { return }
        largeFilesError = nil
        isScanningLargeFiles = true
        let minBytes = Int64(max(10, settings.largeFileMinMB)) * 1_000_000
        workerQueue.async { [weak self] in
            let result = StorageExplorerService.findLargeFilesWithResult(minSizeBytes: minBytes, customRoot: customRoot, timeBudget: 6.0)
            Task { @MainActor in
                self?.largeFiles = result.files
                self?.largeFilesError = result.errorMessage
                self?.isScanningLargeFiles = false
            }
        }
    }

    func scanDevArtifacts() {
        guard !isScanningArtifacts else { return }
        artifactsError = nil
        isScanningArtifacts = true
        let root = artifactScanRoot
        workerQueue.async { [weak self] in
            let result = StorageExplorerService.scanDeveloperArtifactsWithResult(customRoot: root, timeBudget: 6.0)
            Task { @MainActor in
                self?.devArtifacts = result.artifacts
                self?.artifactsError = result.errorMessage
                self?.isScanningArtifacts = false
            }
        }
    }

    func chooseCustomArtifactRoot() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Pilih Folder Proyek"
        if panel.runModal() == .OK, let url = panel.url {
            artifactScanRoot = url.path
            scanDevArtifacts()
        }
    }

    func scanListeningPorts() {
        guard !isScanningPorts else { return }
        portsError = nil
        isScanningPorts = true
        workerQueue.async { [weak self] in
            let result = DeveloperToolsService.fetchListeningPortsWithResult()
            Task { @MainActor in
                self?.listeningPorts = result.ports
                self?.portsError = result.errorMessage
                self?.isScanningPorts = false
            }
        }
    }

    func scanDockerStatus() {
        guard !isScanningDocker else { return }
        isScanningDocker = true
        workerQueue.async { [weak self] in
            let status = DeveloperToolsService.fetchDockerDiskUsage()
            Task { @MainActor in
                self?.dockerStatus = status
                self?.isScanningDocker = false
            }
        }
    }

    func openPortInBrowser(port: Int) {
        if let url = URL(string: "http://localhost:\(port)") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Safe Reversible Trash Actions

    func requestMoveToTrash(name: String, path: String, sizeBytes: Int64, kindLabel: String) {
        guard StorageExplorerService.isSafeToTrash(path: path) else {
            showToast("Item ini dilindungi dan tidak dapat dipindahkan ke Trash.")
            return
        }
        pendingTrashCandidate = TrashCandidate(
            name: name,
            path: path,
            sizeBytes: sizeBytes,
            kindLabel: kindLabel
        )
    }

    func cancelMoveToTrash() {
        pendingTrashCandidate = nil
    }

    func confirmMoveToTrash() {
        guard let candidate = pendingTrashCandidate else { return }
        pendingTrashCandidate = nil

        do {
            _ = try StorageExplorerService.moveToTrashSafely(path: candidate.path)
            explorerEntries.removeAll { $0.path == candidate.path }
            largeFiles.removeAll { $0.path == candidate.path }
            devArtifacts.removeAll { $0.path == candidate.path }
            refreshDiskOnly(forceHistoryLog: true)
            showToast("\(candidate.name) dipindahkan ke Trash (dapat dikembalikan).")
        } catch {
            showToast("Gagal memindahkan ke Trash: \(error.localizedDescription)")
        }
    }

    func focusStats() -> (todaySessions: Int, todayMinutes: Int, weekMinutes: Int, streakDays: Int) {
        let today = focusHistoryStore.todaySummary(records: focusSessions)
        let week = focusHistoryStore.weekMinutes(records: focusSessions)
        let streak = focusHistoryStore.streakDays(records: focusSessions)
        return (today.sessions, today.minutes, week, streak)
    }

    // MARK: - Storage & History Actions

    func historyInsights(windowHours: Double) -> HistoryInsights {
        historyStore.computeInsights(entries: history, windowHours: windowHours)
    }

    func filteredHistory(windowHours: Double) -> [HistoryEntry] {
        let cutoff = Date().addingTimeInterval(-windowHours * 3600.0)
        return history.filter { $0.timestamp >= cutoff }.sorted { $0.timestamp < $1.timestamp }
    }

    func estimatedTimeToFull(windowHours: Double) -> String {
        guard let snap = diskSnapshot, snap.rawFreeBytes > 0 else { return "Penuh" }
        let insights = historyInsights(windowHours: windowHours)
        if insights.growthRatePerHourBytes <= 5_000_000 {
            return "Stabil"
        }
        let hoursLeft = Double(snap.rawFreeBytes) / insights.growthRatePerHourBytes
        if hoursLeft < 1.0 {
            return "< 1 jam"
        } else if hoursLeft < 48.0 {
            return "~\(Int(round(hoursLeft))) jam"
        } else {
            let days = Int(round(hoursLeft / 24.0))
            return "~\(days) hari"
        }
    }

    func clearHistory() {
        historyStore.clearHistory()
        history = []
        showToast("Log riwayat berhasil direset.")
    }

    func openHistoryCSV() {
        if !FileManager.default.fileExists(atPath: historyStore.csvURL.path) {
            if let snap = diskSnapshot {
                history = historyStore.recordIfNeeded(snapshot: snap, folders: folders, force: true)
            }
        }
        NSWorkspace.shared.activateFileViewerSelecting([historyStore.csvURL])
    }

    func revealInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else {
            showToast("Folder tidak ditemukan: \(url.lastPathComponent)")
            return
        }
        if isDir.boolValue {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func openStorageSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.settings.Storage",
            "x-apple.systempreferences:com.apple.Settings.Storage",
            "x-apple.systempreferences:com.apple.preferences.storage"
        ]
        for str in urls {
            if let url = URL(string: str), NSWorkspace.shared.open(url) {
                return
            }
        }
        showToast("Buka System Settings > General > Storage secara manual.")
    }

    func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func quitUserApp(pid: Int32, name: String) {
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            showToast("Aplikasi tidak ditemukan.")
            return
        }
        if app.terminate() {
            showToast("Permintaan tutup dikirim ke \(name).")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.refreshLiveTelemetry()
            }
        } else {
            showToast("Tidak bisa menutup \(name) secara normal; cek Activity Monitor.")
        }
    }

    func copyToClipboard(_ text: String, label: String = "Perintah", commandID: String? = nil) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        copiedCommandID = commandID
        showToast("\(label) disalin ke Clipboard.")
        if let commandID {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                if self?.copiedCommandID == commandID {
                    self?.copiedCommandID = nil
                }
            }
        }
    }

    func sendTestNotification() {
        notificationService.sendTestNotification()
        showToast("Notifikasi percobaan dikirim.")
    }

    func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            try launchAgentManager.setEnabled(enabled)
            launchAtLogin = enabled
            showToast(enabled ? "Aktif saat login." : "Dinonaktifkan saat login.")
        } catch {
            launchAtLogin = launchAgentManager.isEnabled()
            showToast("Gagal mengubah LaunchAgent: \(error.localizedDescription)")
        }
    }

    func availableSafeCommands() -> [SafeCommand] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let fm = FileManager.default
        let all: [SafeCommand] = [
            SafeCommand(
                id: "caches-top",
                title: "Cek 15 Cache Terbesar",
                description: "Menampilkan daftar subfolder terbesar di ~/Library/Caches tanpa menghapus apapun.",
                command: "du -sh ~/Library/Caches/* 2>/dev/null | sort -hr | head -n 15",
                onlyIfPathExists: nil
            ),
            SafeCommand(
                id: "snapshots",
                title: "Cek APFS Local Snapshots",
                description: "Melihat daftar snapshot Time Machine lokal yang memakan ruang tersembunyi.",
                command: "tmutil listlocalsnapshots /",
                onlyIfPathExists: nil
            ),
            SafeCommand(
                id: "brew-dry",
                title: "Simulasi Cleanup Homebrew (Dry Run)",
                description: "Melihat berapa banyak cache Homebrew yang bisa dibersihkan tanpa mengeksekusinya.",
                command: "brew cleanup --dry-run",
                onlyIfPathExists: "\(home)/Library/Caches/Homebrew"
            ),
            SafeCommand(
                id: "docker-df",
                title: "Cek Penggunaan Disk Docker",
                description: "Melihat ringkasan image, container, dan build cache Docker.",
                command: "docker system df",
                onlyIfPathExists: "\(home)/.docker"
            ),
            SafeCommand(
                id: "simctl-list",
                title: "Cek Daftar iOS Simulator",
                description: "Menampilkan runtime dan perangkat simulator yang terpasang.",
                command: "xcrun simctl list devices",
                onlyIfPathExists: "\(home)/Library/Developer/CoreSimulator"
            )
        ]

        return all.filter { cmd in
            guard let path = cmd.onlyIfPathExists else { return true }
            return fm.fileExists(atPath: path)
        }
    }

    func showToast(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            if self?.statusMessage == message {
                self?.statusMessage = nil
            }
        }
    }

    // MARK: - Menu Bar Custom Formatter

    private func compactSSDText(_ bytes: Int64) -> String {
        let clamped = max(0, bytes)
        let gb = Double(clamped) / 1_000_000_000.0
        if gb < 1.0 {
            let mb = Int(round(Double(clamped) / 1_000_000.0))
            return "\(mb)M"
        } else if gb < 100.0 {
            return String(format: "%.1fG", gb)
        } else {
            return String(format: "%.0fG", gb)
        }
    }

    private func compactNetText(_ bytesPerSec: Double) -> String {
        let val = max(0.0, bytesPerSec)
        if val >= 1_000_000.0 {
            return String(format: "%.1fM", val / 1_000_000.0)
        } else if val >= 1_000.0 {
            return String(format: "%.0fK", val / 1_000.0)
        } else {
            return "0K"
        }
    }

    func menuBarMetricItems() -> [MenuBarMetricItem] {
        if settings.menuBarLayoutStyle == .iconOnly || settings.menuBarIconOnly {
            return []
        }

        var items: [MenuBarMetricItem] = []

        if isFocusRunning {
            items.append(
                MenuBarMetricItem(
                    label: "FOKUS",
                    value: ByteFormatting.formatDuration(seconds: focusRemainingSeconds),
                    level: .healthy,
                    isAccent: true
                )
            )
        } else if isAwakeActive {
            items.append(
                MenuBarMetricItem(
                    label: "AWAKE",
                    value: "ON",
                    level: .healthy,
                    isAccent: true
                )
            )
        }

        if settings.menuBarShowSSD {
            let ssdVal = diskSnapshot.map { compactSSDText($0.rawFreeBytes) } ?? "..."
            let ssdLevel = diskSnapshot?.healthLevel(settings: settings) ?? .healthy
            items.append(MenuBarMetricItem(label: "SSD", value: ssdVal, level: ssdLevel, isAccent: false))
        }

        if settings.menuBarShowRAM {
            let ramVal = memorySnapshot.map { "\(Int(round($0.usedPercent)))%" } ?? "..."
            let ramLevel = memorySnapshot?.healthLevel(settings: settings) ?? .healthy
            items.append(MenuBarMetricItem(label: "RAM", value: ramVal, level: ramLevel, isAccent: false))
        }

        if settings.menuBarShowCPU {
            let cpuPct = cpuSnapshot?.totalPercent ?? 0
            let cpuVal = cpuSnapshot.map { "\(Int(round($0.totalPercent)))%" } ?? "..."
            let cpuLevel: HealthLevel = cpuPct >= 85 ? .critical : (cpuPct >= 65 ? .warning : .healthy)
            items.append(MenuBarMetricItem(label: "CPU", value: cpuVal, level: cpuLevel, isAccent: false))
        }

        if settings.menuBarShowWatt {
            let wattVal: String
            if let batt = batterySnapshot, batt.isAvailable {
                wattVal = "\(Int(round(abs(batt.watts))))W"
            } else {
                wattVal = "AC"
            }
            items.append(MenuBarMetricItem(label: "DAYA", value: wattVal, level: .healthy, isAccent: false))
        }

        if settings.menuBarShowNetwork {
            let total = networkSnapshot.map { $0.downloadBytesPerSec + $0.uploadBytesPerSec } ?? 0
            items.append(MenuBarMetricItem(label: "NET", value: compactNetText(total), level: .healthy, isAccent: false))
        }

        if settings.menuBarShowTemp {
            let tempC = hardwareSensors?.cpuCelsius ?? hardwareSensors?.peakCelsius
            let tempVal = tempC.map { "\(Int(round($0)))°" } ?? "-"
            let tempLvl: HealthLevel = (tempC ?? 0) >= 85 ? .critical : ((tempC ?? 0) >= 70 ? .warning : .healthy)
            items.append(MenuBarMetricItem(label: "SUHU", value: tempVal, level: tempLvl, isAccent: false))
        }

        return items
    }

    func menuBarSparklineValues() -> [Double] {
        guard settings.menuBarShowSparkline else { return [] }
        switch settings.menuBarSparklineSource {
        case .cpu:
            return Array(cpuHistory.suffix(16).map(\.value))
        case .ram:
            return Array(ramHistory.suffix(16).map(\.value))
        case .network:
            let combined = zip(netDownHistory.suffix(16), netUpHistory.suffix(16)).map { $0.value + $1.value }
            let maxVal = max(100_000.0, combined.max() ?? 100_000.0)
            return combined.map { ($0 / maxVal) * 100.0 }
        }
    }

    // MARK: - v5.0 SSD Health, Network Doctor, Updates, Shortcuts & Report Export

    func refreshSSDHealth() {
        guard !isScanningSSDHealth else { return }
        isScanningSSDHealth = true
        workerQueue.async { [weak self] in
            let snap = SSDHealthService.fetchSSDHealth()
            Task { @MainActor in
                guard let self else { return }
                self.ssdHealth = snap
                self.isScanningSSDHealth = false
            }
        }
    }

    func runNetworkDoctor() {
        guard !isRunningNetworkDoctor else { return }
        isRunningNetworkDoctor = true
        workerQueue.async { [weak self] in
            let report = NetworkInspectorService.runNetworkDoctor()
            Task { @MainActor in
                guard let self else { return }
                self.networkDoctorReport = report
                self.isRunningNetworkDoctor = false
                self.showToast("Diagnosis jaringan selesai: \(report.diagnosisTitle)")
            }
        }
    }

    func flushDNSCache() {
        workerQueue.async { [weak self] in
            let res = NetworkInspectorService.flushDNSCache()
            Task { @MainActor in
                self?.showToast(res.message)
            }
        }
    }

    func checkForUpdates() {
        guard !isCheckingUpdates else { return }
        isCheckingUpdates = true
        let current = appVersionString
        UpdateCheckerService.checkLatestRelease(currentVersion: current) { [weak self] result in
            guard let self else { return }
            self.updateCheckResult = result
            self.isCheckingUpdates = false
            self.showToast(result.statusMessage)
        }
    }

    func buildCurrentHealthReportMarkdown() -> String {
        HealthReportService.generateMarkdownReport(
            appVersion: appVersionString,
            healthScore: liveHealthScore,
            overallHealth: overallHealth,
            disk: diskSnapshot,
            ssdHealth: ssdHealth,
            memory: memorySnapshot,
            cpu: cpuSnapshot,
            sensors: hardwareSensors,
            battery: batterySnapshot,
            folders: folders,
            topProcesses: topProcesses,
            speedTest: latestSpeedTest,
            networkDoctor: networkDoctorReport,
            anomalies: activeAnomalies,
            leaks: memoryLeakSuspects
        )
    }

    func exportHealthReportToFile() {
        let md = buildCurrentHealthReportMarkdown()
        if let savedURL = HealthReportService.saveReportInteractive(markdown: md) {
            showToast("Laporan disimpan ke \(savedURL.lastPathComponent)")
        }
    }

    func copyHealthReportToClipboard() {
        let md = buildCurrentHealthReportMarkdown()
        HealthReportService.copyToClipboard(md)
        showToast("Laporan kesehatan disalin ke Clipboard.")
    }

    func copyDeepLinkURL(_ urlString: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(urlString, forType: .string)
        showToast("Tautan disalin: \(urlString)")
    }

    func executeDeepLink(_ action: DeepLinkAction) {
        switch action {
        case .openOverview:
            desktopTab = .overview
        case .openSmartClean:
            desktopTab = .cleaner
            cleanerSubTab = .smartClean
            scanSystemJunk()
        case .openStorage:
            desktopTab = .storage
            desktopStorageSubTab = .explorer
        case .openSSDHealth:
            desktopTab = .storage
            desktopStorageSubTab = .smartHealth
            refreshSSDHealth()
        case .openTelemetry:
            desktopTab = .telemetry
            refreshNetworkDetails()
        case .openBattery:
            desktopTab = .battery
        case .startAwake(let mins):
            startAwake(durationMinutes: mins)
        case .stopAwake:
            stopAwake(reason: "Keep-Awake dimatikan lewat Shortcuts.")
        case .startFocus(let mins, let label):
            selectFocusPreset(label: label, minutes: mins)
            startOrResumeFocus()
        case .stopFocus:
            resetFocus()
        case .freezeIdle:
            freezeHeavyIdleApps()
        case .runSpeedTest:
            desktopTab = .telemetry
            runSpeedTest()
        case .runNetworkDoctor:
            desktopTab = .telemetry
            runNetworkDoctor()
        case .exportReport:
            exportHealthReportToFile()
        case .checkUpdates:
            desktopTab = .settings
            checkForUpdates()
        case .openPrivacy:
            desktopTab = .privacy
            refreshIncidentTimeline()
        case .runDiskBenchmark:
            desktopTab = .storage
            desktopStorageSubTab = .smartHealth
            runDiskBenchmark()
        case .clearClipboard:
            clearClipboardNow()
        }
    }

    // MARK: - v6.0 Peripherals, Snapshots, Benchmark, Ports, Privacy, Incidents & Widgets

    func refreshBluetoothPeripherals() {
        guard !isScanningPeripherals else { return }
        isScanningPeripherals = true
        let currentSettings = settings
        let suppress = smartContextState.suppressNonCriticalAlerts
        workerQueue.async { [weak self] in
            let devices = BluetoothBatteryService.fetchConnectedPeripherals()
            Task { @MainActor in
                guard let self else { return }
                self.bluetoothPeripherals = devices
                self.isScanningPeripherals = false
                self.notificationService.evaluatePeripheralBatteries(
                    devices: devices,
                    settings: currentSettings,
                    suppressNonCritical: suppress
                )
            }
        }
    }

    func refreshSnapshotsAndInstallers() {
        guard !isScanningSnapshotsAndInstallers else { return }
        isScanningSnapshotsAndInstallers = true
        workerQueue.async { [weak self] in
            let snaps = SnapshotAndInstallerService.fetchLocalSnapshots()
            let installers = SnapshotAndInstallerService.scanStaleInstallers()
            Task { @MainActor in
                guard let self else { return }
                self.apfsLocalSnapshots = snaps
                self.staleInstallers = installers
                self.isScanningSnapshotsAndInstallers = false
            }
        }
    }

    func deleteTimeMachineSnapshot(_ item: APFSLocalSnapshotItem) {
        guard item.canDelete, let tag = item.dateTag else {
            showToast("Snapshot ini dilindungi macOS dan tidak dapat dihapus.")
            return
        }
        workerQueue.async { [weak self] in
            let res = SnapshotAndInstallerService.deleteTimeMachineSnapshot(dateTag: tag)
            Task { @MainActor in
                guard let self else { return }
                self.showToast(res.message)
                self.refreshSnapshotsAndInstallers()
            }
        }
    }

    func runDiskBenchmark() {
        guard !isRunningDiskBenchmark else { return }
        let sampleMB = diskBenchmarkSizeMB
        let freeBytes = diskSnapshot?.rawFreeBytes ?? 0
        let freePct = diskSnapshot.map { max(0.0, 100.0 - $0.usedPercent) } ?? 0.0
        isRunningDiskBenchmark = true
        workerQueue.async { [weak self] in
            let outcome = DiskBenchmarkService.runSequentialBenchmark(
                sampleSizeMB: sampleMB,
                freeDiskBytes: freeBytes,
                freeDiskPercent: freePct
            )
            Task { @MainActor in
                guard let self else { return }
                self.isRunningDiskBenchmark = false
                if let result = outcome.result {
                    self.diskBenchmarkResult = result
                    self.showToast(String(format: "Benchmark selesai: Tulis %.0f MB/s · Baca %.0f MB/s", result.writeMBps, result.readMBps))
                } else {
                    self.showToast(outcome.errorMessage ?? "Benchmark SSD gagal.")
                }
            }
        }
    }

    func refreshHardwarePorts() {
        guard !isScanningPortsHardware else { return }
        isScanningPortsHardware = true
        workerQueue.async { [weak self] in
            let snap = HardwarePortInspectorService.fetchConnectedPorts()
            Task { @MainActor in
                guard let self else { return }
                self.hardwarePorts = snap
                self.isScanningPortsHardware = false
            }
        }
    }

    func clearClipboardNow() {
        clipboardMonitor.clearNow()
        privacyStatus = PrivacyLiveStatus(
            timestamp: Date(),
            isMicrophoneActive: privacyStatus.isMicrophoneActive,
            isCameraActive: privacyStatus.isCameraActive,
            activeMediaApps: privacyStatus.activeMediaApps,
            clipboardCountdownSeconds: nil,
            clipboardHasSensitivePattern: false,
            clipboardAutoClearedCount: clipboardMonitor.autoClearedCount
        )
        showToast("Clipboard telah dikosongkan.")
    }

    func openPrivacySettings(pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    func refreshIncidentTimeline() {
        let store = incidentStore
        workerQueue.async { [weak self] in
            let merged = store.loadCombinedTimeline()
            Task { @MainActor in
                self?.incidentTimeline = merged
            }
        }
    }

    func syncWidgetSnapshot(reload: Bool) {
        let payload = MacPulseWidgetPayload(
            updatedAt: Date(),
            healthScore: liveHealthScore,
            healthLabel: overallHealth.label,
            healthLevelRaw: overallHealth == .critical ? "critical" : (overallHealth == .warning ? "warning" : "healthy"),
            ssdFreeText: diskSnapshot.map { compactSSDText($0.rawFreeBytes) } ?? "-",
            ssdUsedPercent: diskSnapshot?.usedPercent ?? 0,
            ramUsedPercent: memorySnapshot?.usedPercent ?? 0,
            cpuPercent: cpuSnapshot?.totalPercent ?? 0,
            tempCelsius: hardwareSensors?.cpuCelsius ?? hardwareSensors?.peakCelsius,
            batteryPercent: batterySnapshot?.isAvailable == true ? batterySnapshot?.chargePercent : nil,
            batteryCharging: batterySnapshot?.isCharging == true,
            isAwakeActive: isAwakeActive
        )
        widgetSnapshotStore.saveAndReload(payload, reloadTimelines: reload)
        widgetLastSyncedAt = payload.updatedAt
    }

    func reloadWidgetsNow() {
        syncWidgetSnapshot(reload: true)
        showToast("Data Widget Desktop disegarkan.")
    }

    func formattedMenuBarTitle() -> String {
        let items = menuBarMetricItems()
        if items.isEmpty {
            return ""
        }
        return " " + items.map { "\($0.label) \($0.value)" }.joined(separator: " · ")
    }

    // MARK: - Pembersih & App Uninstaller

    var totalReclaimableBytes: Int64 {
        let devBytes = devCleanupItems.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
        let orphanBytes = orphanItems.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
        let dupBytes = duplicateGroups.reduce(Int64(0)) { $0 + max(0, $1.reclaimableBytes) }
        let junkBytes = systemJunkGroups.reduce(Int64(0)) { $0 + max(0, $1.totalBytes) }
        let photoBytes = similarPhotoGroups.reduce(Int64(0)) { $0 + max(0, $1.reclaimableBytes) }
        return devBytes + orphanBytes + dupBytes + junkBytes + photoBytes
    }

    func scanSmartDevCleanup() {
        guard !isScanningDevCleanup else { return }
        isScanningDevCleanup = true
        workerQueue.async { [weak self] in
            let items = CleanerService.scanSmartDevCleanup(timeBudget: 5.0)
            Task { @MainActor in
                self?.devCleanupItems = items
                self?.isScanningDevCleanup = false
            }
        }
    }

    func scanInstalledApps() {
        guard !isScanningInstalledApps else { return }
        isScanningInstalledApps = true
        workerQueue.async { [weak self] in
            let apps = CleanerService.scanInstalledApps(timeBudget: 4.5)
            Task { @MainActor in
                guard let self else { return }
                self.installedApps = apps
                if let currentID = self.selectedUninstallAppID,
                   let match = apps.first(where: { $0.id == currentID }) {
                    self.selectInstalledApp(match)
                } else if let first = apps.first {
                    self.selectInstalledApp(first)
                } else {
                    self.selectedUninstallAppID = nil
                    self.selectedAppLeftovers = []
                }
                self.isScanningInstalledApps = false
            }
        }
    }

    func selectInstalledApp(_ app: InstalledAppInfo) {
        selectedUninstallAppID = app.id
        isScanningAppLeftovers = true
        workerQueue.async { [weak self] in
            let leftovers = CleanerService.findRelatedFiles(for: app)
            Task { @MainActor in
                guard let self else { return }
                self.selectedAppLeftovers = leftovers
                for item in leftovers {
                    self.selectedCleanupIDs.insert(item.id)
                }
                self.isScanningAppLeftovers = false
            }
        }
    }

    func scanOrphans() {
        guard !isScanningOrphans else { return }
        isScanningOrphans = true
        workerQueue.async { [weak self] in
            let items = CleanerService.scanOrphanedAppData(timeBudget: 4.0)
            Task { @MainActor in
                self?.orphanItems = items
                self?.isScanningOrphans = false
            }
        }
    }

    func toggleCleanupSelection(id: String) {
        if selectedCleanupIDs.contains(id) {
            selectedCleanupIDs.remove(id)
        } else {
            selectedCleanupIDs.insert(id)
        }
    }

    func requestBatchMoveToTrash(items: [CleanupItem]) {
        let valid = items.filter { item in
            item.isAppBundle
                ? CleanerService.isSafeAppBundleToTrash(path: item.path)
                : StorageExplorerService.isSafeToTrash(path: item.path)
        }
        guard !valid.isEmpty else {
            showToast("Tidak ada item aman yang memenuhi syarat untuk dipindahkan ke Trash.")
            return
        }
        pendingBatchTrash = BatchTrashCandidate(items: valid)
    }

    func cancelBatchMoveToTrash() {
        pendingBatchTrash = nil
    }

    func confirmBatchMoveToTrash() {
        guard let candidate = pendingBatchTrash, !isTrashingBatch else { return }
        pendingBatchTrash = nil
        cleanerActionError = nil
        isTrashingBatch = true

        // Process app bundles first so running apps quit cleanly before moving their ~/Library files
        let orderedItems = candidate.items.sorted { $0.isAppBundle && !$1.isAppBundle }

        workerQueue.async { [weak self] in
            var movedPaths = Set<String>()
            var movedCount = 0
            var movedBytes: Int64 = 0
            var failedItems: [(name: String, reason: String)] = []
            var wasCancelled = false

            for item in orderedItems {
                let res = CleanerService.moveCleanupItemToTrashWithFallback(item)
                if res.success {
                    movedPaths.insert(item.path)
                    movedCount += 1
                    movedBytes += item.sizeBytes
                } else if res.cancelled {
                    wasCancelled = true
                } else {
                    failedItems.append((item.title, res.errorMessage ?? "Tidak memiliki izin memindahkan item."))
                }
            }

            Task { @MainActor in
                guard let self else { return }
                self.isTrashingBatch = false

                if !movedPaths.isEmpty {
                    self.selectedCleanupIDs.subtract(movedPaths)
                    self.devCleanupItems.removeAll { movedPaths.contains($0.path) }
                    self.orphanItems.removeAll { movedPaths.contains($0.path) }
                    self.selectedAppLeftovers.removeAll { movedPaths.contains($0.path) }
                    self.duplicateGroups = self.duplicateGroups.compactMap { group in
                        let remaining = group.files.filter { !movedPaths.contains($0.path) }
                        guard remaining.count >= 2 else { return nil }
                        return DuplicateGroup(sha256: group.sha256, fileSizeBytes: group.fileSizeBytes, files: remaining)
                    }
                    self.systemJunkGroups = self.systemJunkGroups.map { group in
                        SystemJunkGroup(
                            kind: group.kind,
                            summary: group.summary,
                            icon: group.icon,
                            defaultSelected: group.defaultSelected,
                            items: group.items.filter { !movedPaths.contains($0.path) }
                        )
                    }
                    self.browserProfiles = self.browserProfiles.map { profile in
                        let updatedCats = profile.categories.map { cat in
                            let remPaths = cat.paths.filter { !movedPaths.contains($0) }
                            let removedAll = remPaths.isEmpty
                            return BrowserCategoryEntry(
                                browser: cat.browser,
                                category: cat.category,
                                paths: remPaths,
                                sizeBytes: removedAll ? 0 : cat.sizeBytes,
                                itemCount: remPaths.count,
                                requiresFullDiskAccess: cat.requiresFullDiskAccess
                            )
                        }
                        return BrowserCleanProfile(browser: profile.browser, isInstalled: profile.isInstalled, isRunning: profile.isRunning, categories: updatedCats)
                    }
                    self.similarPhotoGroups = self.similarPhotoGroups.compactMap { group in
                        let remaining = group.photos.filter { !movedPaths.contains($0.path) }
                        guard remaining.count >= 2 else { return nil }
                        return SimilarPhotoGroup(id: group.id, photos: remaining)
                    }
                    self.blurryPhotos.removeAll { movedPaths.contains($0.path) }
                    self.installedApps.removeAll { movedPaths.contains($0.path) }
                    if let selectedID = self.selectedUninstallAppID, movedPaths.contains(selectedID) {
                        self.selectedUninstallAppID = self.installedApps.first?.id
                        self.selectedAppLeftovers = []
                        if let nextApp = self.installedApps.first {
                            self.selectInstalledApp(nextApp)
                        }
                    }
                    self.refreshDiskOnly(forceHistoryLog: true)
                }

                if let firstFail = failedItems.first {
                    self.cleanerActionError = "Gagal memindahkan \(firstFail.name): \(firstFail.reason)"
                    self.showToast("Gagal memindahkan \(failedItems.count) item ke Trash.")
                } else if wasCancelled && movedCount == 0 {
                    self.showToast("Uninstall dibatalkan.")
                } else if movedCount > 0 {
                    self.showToast("\(movedCount) item (\(ByteFormatting.format(movedBytes))) dipindahkan ke Trash.")
                }
            }
        }
    }

    // MARK: - Smart Anomaly Alerts

    func evaluateAnomalies(mem: MemorySnapshot, procs: [ProcessMemoryItem], batt: BatterySnapshot?) {
        guard settings.smartAnomalyAlertsEnabled else {
            activeAnomalies = []
            return
        }

        let now = Date()
        var detected: [SystemAnomaly] = []

        // 1. Sustained CPU >= 85% for 3 minutes (180s)
        let hotPIDs = Set(procs.filter { $0.cpuPercent >= 85.0 }.map(\.pid))
        for pid in highCPUStartByPID.keys where !hotPIDs.contains(pid) {
            highCPUStartByPID.removeValue(forKey: pid)
        }
        for proc in procs where proc.cpuPercent >= 85.0 {
            let startTime = highCPUStartByPID[proc.pid] ?? now
            highCPUStartByPID[proc.pid] = startTime
            if now.timeIntervalSince(startTime) >= 180.0 {
                let onBatterySuffix = (batt?.isAvailable == true && batt?.isPluggedIn == false) ? " saat menggunakan baterai" : ""
                let anomaly = SystemAnomaly(
                    id: "cpu-\(proc.pid)",
                    kind: .sustainedHighCPU,
                    title: "CPU Tinggi Berkelanjutan: \(proc.name)",
                    detail: String(format: "Memakai %.0f%% CPU >3 menit%@. Periksa proses agar suhu & daya tetap hemat.", proc.cpuPercent, onBatterySuffix),
                    severity: .warning,
                    targetTab: .telemetry,
                    actionLabel: "Cek Proses",
                    targetPID: proc.pid,
                    targetProcessName: proc.name,
                    detectedAt: now
                )
                detected.append(anomaly)
            }
        }

        // 2. Swap spike >= 2.0 GB within 10 minutes (600s)
        swapSamples.append((now, mem.swapUsedBytes))
        swapSamples.removeAll { now.timeIntervalSince($0.0) > 600.0 }
        if let oldest = swapSamples.first, (mem.swapUsedBytes - oldest.1) >= 2_000_000_000 {
            let delta = mem.swapUsedBytes - oldest.1
            detected.append(
                SystemAnomaly(
                    id: "swap-spike",
                    kind: .swapSpike,
                    title: "Lonjakan Swap SSD +\(ByteFormatting.format(delta))",
                    detail: "Swap naik cepat dalam 10 menit terakhir (total \(ByteFormatting.format(mem.swapUsedBytes))).",
                    severity: .critical,
                    targetTab: .telemetry,
                    actionLabel: "Lihat RAM",
                    targetPID: procs.first?.pid,
                    targetProcessName: procs.first?.name,
                    detectedAt: now
                )
            )
        }

        // 3. Single heavy memory process >= 4.5 GB
        if let heavy = procs.first(where: { $0.memoryBytes >= 4_500_000_000 }) {
            detected.append(
                SystemAnomaly(
                    id: "ram-\(heavy.pid)",
                    kind: .heavyMemoryProcess,
                    title: "Konsumsi RAM Besar: \(heavy.name)",
                    detail: "Menggunakan \(ByteFormatting.format(heavy.memoryBytes)) memori saat ini.",
                    severity: .warning,
                    targetTab: .telemetry,
                    actionLabel: "Kelola RAM",
                    targetPID: heavy.pid,
                    targetProcessName: heavy.name,
                    detectedAt: now
                )
            )
        }

        activeAnomalies = detected.filter { !dismissedAnomalyIDs.contains($0.id) }

        if settings.notificationsEnabled && settings.smartAnomalyNotificationsEnabled {
            for anomaly in activeAnomalies {
                let category: NotificationCategory
                let dedupeKey: String
                switch anomaly.kind {
                case .sustainedHighCPU:
                    category = .anomalyCPU
                    dedupeKey = "anomaly-cpu-\(NotificationService.normalizeProcessKey(anomaly.targetProcessName ?? anomaly.id))"
                case .swapSpike:
                    category = .anomalySwap
                    dedupeKey = "anomaly-swap"
                case .heavyMemoryProcess:
                    category = .anomalyRAM
                    dedupeKey = "anomaly-ram-\(NotificationService.normalizeProcessKey(anomaly.targetProcessName ?? anomaly.id))"
                    if settings.notificationDensity == .balanced,
                       let pid = anomaly.targetPID,
                       let proc = procs.first(where: { $0.pid == pid }),
                       proc.memoryBytes < 6_000_000_000 {
                        continue
                    }
                }

                notificationService.notifyAnomalyIfAllowed(
                    dedupeKey: dedupeKey,
                    category: category,
                    title: anomaly.title,
                    body: anomaly.detail,
                    isCritical: anomaly.severity == .critical,
                    suppressNonCritical: smartContextState.suppressNonCriticalAlerts,
                    settings: settings,
                    now: now
                )
            }
        }
    }

    func dismissAnomaly(id: String) {
        dismissedAnomalyIDs.insert(id)
        activeAnomalies.removeAll { $0.id == id }
    }

    // MARK: - Command Palette

    func openCommandPalette() {
        commandPaletteQuery = ""
        isCommandPaletteOpen = true
    }

    func closeCommandPalette() {
        isCommandPaletteOpen = false
        commandPaletteQuery = ""
    }

    // MARK: - Onboarding & Quick Health Audit

    func checkPermissionsStatus() {
        notificationService.checkNotificationAuthorizationStatus { [weak self] label in
            self?.notificationAuthLabel = label
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let downloadsReadable = FileManager.default.isReadableFile(atPath: "\(home)/Downloads")
        let docsReadable = FileManager.default.isReadableFile(atPath: "\(home)/Documents")
        hasFullDiskReadAccess = downloadsReadable && docsReadable
    }

    func openPrivacyDiskSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    func openAppManagementPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles") {
            NSWorkspace.shared.open(url)
        }
    }

    func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.NotificationsSettings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    func startQuickHealthAudit() {
        guard !isRunningHealthAudit else { return }
        isRunningHealthAudit = true
        onboardingStep = 1

        let disk = diskSnapshot ?? DiskMonitorService.fetchDiskSnapshot()
        let mem = memorySnapshot ?? MemoryMonitorService.fetchMemorySnapshot()
        let batt = batterySnapshot

        workerQueue.async { [weak self] in
            let devItems = CleanerService.scanSmartDevCleanup(timeBudget: 2.5)
            let orphans = CleanerService.scanOrphanedAppData(timeBudget: 2.0)

            let devBytes = devItems.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
            let orphanBytes = orphans.reduce(Int64(0)) { $0 + max(0, $1.sizeBytes) }
            let reclaimable = devBytes + orphanBytes
            let staleCount = devItems.filter(\.isStale30Days).count

            let diskScore = max(15, min(100, Int(100.0 - max(0.0, disk.usedPercent - 45.0) * 1.45)))
            let swapGB = ByteFormatting.toGB(mem.swapUsedBytes)
            let ramScore = max(20, min(100, Int(100.0 - max(0.0, mem.usedPercent - 50.0) * 1.1 - swapGB * 4.0)))
            let battScore: Int = {
                guard let batt, batt.isAvailable else { return 95 }
                return max(40, min(100, batt.healthPercent))
            }()

            let totalScore = Int((Double(diskScore) * 0.45) + (Double(ramScore) * 0.35) + (Double(battScore) * 0.20))
            let grade: String
            if totalScore >= 85 {
                grade = "Prima"
            } else if totalScore >= 65 {
                grade = "Cukup Sehat"
            } else {
                grade = "Perlu Perhatian"
            }

            var recs: [String] = []
            if disk.usedPercent >= 80 {
                recs.append("Kapasitas SSD \(String(format: "%.0f%%", disk.usedPercent)) terpakai. Pindahkan cache & artefak lama di Pembersih.")
            }
            if reclaimable >= 500_000_000 {
                recs.append("Terdapat \(ByteFormatting.format(reclaimable)) ruang aman yang bisa dibersihkan via Trash.")
            }
            if !orphans.isEmpty {
                recs.append("Ditemukan \(orphans.count) folder sisa aplikasi yang sudah dihapus di ~/Library.")
            }
            if recs.isEmpty {
                recs.append("Kondisi sistem stabil. Aktifkan Smart Anomaly Alerts agar lonjakan CPU/RAM tetap terpantau.")
            }

            let report = QuickHealthAuditReport(
                score: totalScore,
                gradeLabel: grade,
                diskScore: diskScore,
                ramScore: ramScore,
                batteryScore: battScore,
                reclaimableBytes: reclaimable,
                staleCount: staleCount,
                orphanCount: orphans.count,
                recommendations: recs,
                generatedAt: Date()
            )

            Task { @MainActor in
                guard let self else { return }
                self.devCleanupItems = devItems
                self.orphanItems = orphans
                self.healthAuditReport = report
                self.isRunningHealthAudit = false
            }
        }
    }

    func completeOnboarding() {
        settings.hasCompletedOnboardingV22 = true
        isOnboardingPresented = false
    }

    func replayOnboarding() {
        checkPermissionsStatus()
        onboardingStep = 0
        healthAuditReport = nil
        isOnboardingPresented = true
    }

    // MARK: - Startup & Background Agent Manager

    func scanLaunchAgents() {
        guard !isScanningLaunchAgents else { return }
        isScanningLaunchAgents = true
        workerQueue.async { [weak self] in
            let agents = StartupAgentService.scanLaunchAgents()
            Task { @MainActor in
                self?.launchAgents = agents
                self?.isScanningLaunchAgents = false
            }
        }
    }

    func toggleLaunchAgent(_ item: LaunchAgentItem) {
        guard item.canToggle, !item.isProtected else {
            showToast("Agen sistem ini dilindungi dan tidak dapat diubah.")
            return
        }
        let targetEnable = !item.isLoaded || item.isDisabled
        workerQueue.async { [weak self] in
            let res = StartupAgentService.setUserAgentEnabled(item, enabled: targetEnable)
            let updated = StartupAgentService.scanLaunchAgents()
            Task { @MainActor in
                self?.launchAgents = updated
                self?.showToast(res.message)
            }
        }
    }

    // MARK: - Fast Duplicate File Finder (SHA-256)

    func scanDuplicates() {
        guard !isScanningDuplicates else { return }
        isScanningDuplicates = true
        let minBytes = Int64(max(1, duplicateMinMB)) * 1_000_000
        let roots = duplicateScanRoot.map { [$0] }
        workerQueue.async { [weak self] in
            let groups = DuplicateFinderService.scanDuplicates(roots: roots, minSizeBytes: minBytes, timeBudget: 7.0)
            Task { @MainActor in
                self?.duplicateGroups = groups
                self?.isScanningDuplicates = false
            }
        }
    }

    func chooseCustomDuplicateRoot() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Pilih Folder Duplikat"
        if panel.runModal() == .OK, let url = panel.url {
            duplicateScanRoot = url.path
            scanDuplicates()
        }
    }

    func autoSelectDuplicateFiles() {
        var added = 0
        for group in duplicateGroups {
            guard group.files.count >= 2 else { continue }
            selectedCleanupIDs.remove(group.files[0].id)
            for dup in group.files.dropFirst() where dup.canMoveToTrash {
                selectedCleanupIDs.insert(dup.id)
                added += 1
            }
        }
        showToast("\(added) file duplikat dipilih otomatis (salinan terbaru tetap aman).")
    }

    // MARK: - Storage Snapshot Diff

    func saveManualFolderSnapshot() {
        let currentFolders = folders
        workerQueue.async { [weak self] in
            let snap = DiskMonitorService.fetchDiskSnapshot()
            Task { @MainActor in
                guard let self else { return }
                let updated = self.folderSnapshotStore.recordSnapshot(disk: snap, folders: currentFolders, force: true)
                self.folderSnapshots = updated
                if self.selectedBaselineSnapshotID == nil {
                    self.selectedBaselineSnapshotID = updated.first?.id
                }
                self.showToast("Snapshot folder disimpan (\(updated.count) titik tercatat).")
            }
        }
    }

    func computeSelectedFolderDiff() -> (netDiskDelta: Int64, items: [FolderDiffItem], baselineDate: Date?) {
        guard let latest = folderSnapshots.last,
              let baseline = folderSnapshots.first(where: { $0.id == selectedBaselineSnapshotID }) ?? folderSnapshots.first,
              baseline.id != latest.id else {
            return (0, [], nil)
        }
        let diff = FolderSnapshotStore.computeDiff(baseline: baseline, current: latest)
        return (diff.netDiskDelta, diff.items, baseline.timestamp)
    }

    // MARK: - Developer Action Center v2 (Kill Port & Simulators)

    func requestKillPort(_ item: ListeningPortItem) {
        guard DeveloperToolsService.isSafeToKillProcess(pid: item.pid, processName: item.processName) else {
            showToast("Proses sistem \(item.processName) dilindungi dan tidak dapat dihentikan.")
            return
        }
        pendingKillPort = KillPortCandidate(
            pid: item.pid,
            processName: item.processName,
            port: item.port,
            address: item.address
        )
    }

    func cancelKillPort() {
        pendingKillPort = nil
    }

    func confirmKillPort() {
        guard let candidate = pendingKillPort else { return }
        pendingKillPort = nil
        let result = DeveloperToolsService.terminateProcessSafely(pid: candidate.pid, processName: candidate.processName)
        showToast(result.message)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.scanListeningPorts()
        }
    }

    func scanXcodeSimulators() {
        guard !isScanningSimulators else { return }
        isScanningSimulators = true
        workerQueue.async { [weak self] in
            let snap = DeveloperToolsService.fetchXcodeSimulators(timeBudget: 4.0)
            Task { @MainActor in
                self?.simulatorsSnapshot = snap
                self?.isScanningSimulators = false
            }
        }
    }

    func requestDeleteSimulator(_ sim: XcodeSimulatorItem) {
        guard sim.state.lowercased() != "booted" else {
            showToast("Matikan simulator yang sedang berjalan sebelum menghapusnya.")
            return
        }
        pendingDeleteSimulator = sim
    }

    func cancelDeleteSimulator() {
        pendingDeleteSimulator = nil
    }

    func confirmDeleteSimulator() {
        guard let sim = pendingDeleteSimulator else { return }
        pendingDeleteSimulator = nil
        workerQueue.async { [weak self] in
            let res = DeveloperToolsService.deleteShutdownSimulator(udid: sim.udid)
            Task { @MainActor in
                self?.showToast(res.message)
                self?.scanXcodeSimulators()
            }
        }
    }

    // MARK: - Network Per-Proses & Wi-Fi Health

    func refreshNetworkDetails() {
        guard !isScanningNetworkDetails else { return }
        isScanningNetworkDetails = true
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let hotspot = settings.hotspotQuotaModeEnabled
        workerQueue.async { [weak self] in
            let wifi = NetworkInspectorService.fetchWiFiHealth(includePing: true)
            let procNet = NetworkInspectorService.sampleLiveProcessNetwork(
                limit: 12,
                frontmostPID: frontmostPID,
                hotspotMode: hotspot
            )
            Task { @MainActor in
                guard let self else { return }
                self.wifiHealth = wifi
                self.processNetworkUsage = procNet
                self.lastLiveNetSampleAt = Date()
                if let ms = wifi.pingLatencyMs {
                    self.appendTelemetryPoint(TelemetryPoint(timestamp: Date(), value: ms), to: &self.pingLatencyHistory)
                }
                self.isScanningNetworkDetails = false
            }
        }
    }

    private func pollLiveNetworkIfNeeded() {
        guard isDesktopWindowOpen, desktopTab == .telemetry, !isScanningNetworkDetails else { return }
        let now = Date()
        if let last = lastLiveNetSampleAt, now.timeIntervalSince(last) < 5.0 { return }
        lastLiveNetSampleAt = now
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let hotspot = settings.hotspotQuotaModeEnabled
        workerQueue.async { [weak self] in
            let procNet = NetworkInspectorService.sampleLiveProcessNetwork(
                limit: 12,
                frontmostPID: frontmostPID,
                hotspotMode: hotspot
            )
            Task { @MainActor in
                guard let self else { return }
                self.processNetworkUsage = procNet
            }
        }
    }

    // MARK: - Smart Clean (System Junk)

    func scanSystemJunk() {
        guard !isScanningSystemJunk else { return }
        isScanningSystemJunk = true
        workerQueue.async { [weak self] in
            let groups = SystemJunkService.scanSystemJunk(timeBudget: 5.0)
            Task { @MainActor in
                guard let self else { return }
                self.systemJunkGroups = groups
                self.selectedJunkGroupIDs = Set(groups.filter { $0.defaultSelected && !$0.items.isEmpty }.map(\.id))
                self.isScanningSystemJunk = false
            }
        }
    }

    func toggleJunkGroupSelection(id: String) {
        if selectedJunkGroupIDs.contains(id) {
            selectedJunkGroupIDs.remove(id)
        } else {
            selectedJunkGroupIDs.insert(id)
        }
    }

    func runSmartCleanSelected() {
        let items = systemJunkGroups
            .filter { selectedJunkGroupIDs.contains($0.id) }
            .flatMap(\.items)
        requestBatchMoveToTrash(items: items)
    }

    // MARK: - Browser Cache, Cookie & History Cleaner

    func scanBrowsers() {
        guard !isScanningBrowsers else { return }
        isScanningBrowsers = true
        workerQueue.async { [weak self] in
            let profiles = BrowserCleanerService.scanBrowsers(timeBudget: 4.0)
            Task { @MainActor in
                guard let self else { return }
                self.browserProfiles = profiles
                if self.selectedBrowserCategoryIDs.isEmpty {
                    var defaults = Set<String>()
                    for prof in profiles {
                        for cat in prof.categories where cat.category == .cache && cat.sizeBytes > 0 {
                            defaults.insert(cat.id)
                        }
                    }
                    self.selectedBrowserCategoryIDs = defaults
                }
                self.isScanningBrowsers = false
            }
        }
    }

    func toggleBrowserCategorySelection(id: String) {
        if selectedBrowserCategoryIDs.contains(id) {
            selectedBrowserCategoryIDs.remove(id)
        } else {
            selectedBrowserCategoryIDs.insert(id)
        }
    }

    func quitBrowserAndRescan(_ browser: BrowserKind) {
        workerQueue.async { [weak self] in
            _ = BrowserCleanerService.quitBrowser(browser)
            let updated = BrowserCleanerService.scanBrowsers(timeBudget: 4.0)
            Task { @MainActor in
                self?.browserProfiles = updated
                self?.showToast("\(browser.displayName) ditutup.")
            }
        }
    }

    func cleanSelectedBrowserCategories() {
        var items: [CleanupItem] = []
        let fm = FileManager.default
        for profile in browserProfiles {
            for cat in profile.categories where selectedBrowserCategoryIDs.contains(cat.id) {
                for path in cat.paths where StorageExplorerService.isSafeToTrash(path: path) {
                    var isDir: ObjCBool = false
                    guard fm.fileExists(atPath: path, isDirectory: &isDir) else { continue }
                    let size: Int64
                    if isDir.boolValue {
                        size = DiskMonitorService.directoryAllocatedSize(at: URL(fileURLWithPath: path, isDirectory: true), timeBudget: 0.2).bytes
                    } else {
                        let vals = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey])
                        size = Int64(vals?.totalFileAllocatedSize ?? vals?.fileAllocatedSize ?? vals?.fileSize ?? 0)
                    }
                    items.append(
                        CleanupItem(
                            title: "\(profile.browser.displayName) \(cat.category.rawValue): \(URL(fileURLWithPath: path).lastPathComponent)",
                            subtitle: profile.browser.displayName,
                            categoryLabel: cat.category.rawValue,
                            path: path,
                            sizeBytes: max(0, size),
                            modifiedAt: nil,
                            isStale30Days: false,
                            isAppBundle: false,
                            canMoveToTrash: true
                        )
                    )
                }
            }
        }
        requestBatchMoveToTrash(items: items)
    }

    // MARK: - Similar & Blurry Photo Finder

    func scanPhotos() {
        guard !isScanningPhotos else { return }
        isScanningPhotos = true
        let roots = photoScanRoot.map { [$0] }
        workerQueue.async { [weak self] in
            let res = PhotoAnalyzerService.scanPhotos(roots: roots, timeBudget: 7.0, maxPhotos: 220)
            Task { @MainActor in
                guard let self else { return }
                self.similarPhotoGroups = res.similarGroups
                self.blurryPhotos = res.qualityIssues
                self.scannedPhotoCount = res.scannedCount
                self.isScanningPhotos = false
            }
        }
    }

    func chooseCustomPhotoRoot() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Pilih Folder Foto"
        if panel.runModal() == .OK, let url = panel.url {
            photoScanRoot = url.path
            scanPhotos()
        }
    }

    func autoSelectSimilarPhotos() {
        var added = 0
        for group in similarPhotoGroups {
            guard group.photos.count >= 2 else { continue }
            selectedCleanupIDs.remove(group.photos[0].id)
            for copy in group.photos.dropFirst() where copy.canMoveToTrash {
                selectedCleanupIDs.insert(copy.id)
                added += 1
            }
        }
        showToast("\(added) foto mirip dipilih otomatis (foto paling tajam tetap aman).")
    }

    func autoSelectBlurryPhotos() {
        var added = 0
        for photo in blurryPhotos where photo.canMoveToTrash {
            selectedCleanupIDs.insert(photo.id)
            added += 1
        }
        showToast("\(added) foto buram/kurang jelas dipilih.")
    }

    // MARK: - v3.0 Storage Timeline, Watchdog, Freeze, Context & Battery Drain

    func computeStorageTimeline() -> StorageTimelineReport {
        FolderSnapshotStore.computeTimeline(
            snapshots: folderSnapshots,
            windowHours: storageTimelineWindow.rawValue
        )
    }

    func sortedNetworkRadarItems() -> [ProcessNetworkUsageItem] {
        switch networkRadarSortMode {
        case .liveSpeed:
            return processNetworkUsage.sorted { a, b in
                if a.isSuspiciousBackground != b.isSuspiciousBackground {
                    return a.isSuspiciousBackground
                }
                if abs(a.totalBytesPerSec - b.totalBytesPerSec) > 50.0 {
                    return a.totalBytesPerSec > b.totalBytesPerSec
                }
                return a.totalBytes > b.totalBytes
            }
        case .sessionTotal:
            return processNetworkUsage.sorted { $0.totalBytes > $1.totalBytes }
        }
    }

    private func evaluateMemoryWatchdog(procs: [ProcessMemoryItem]) {
        memoryWatchdogService.pruneExitedFrozenProcesses()
        frozenProcesses = memoryWatchdogService.frozenRecords

        guard settings.memoryWatchdogEnabled else {
            memoryLeakSuspects = []
            return
        }

        let suspects = memoryWatchdogService.recordAndAnalyze(processes: procs)
        memoryLeakSuspects = suspects

        if settings.notificationsEnabled && settings.memoryLeakNotifyEnabled {
            let now = Date()
            if let topLeak = suspects.first {
                let meetsDensityThreshold: Bool
                switch settings.notificationDensity {
                case .criticalOnly:
                    meetsDensityThreshold = (topLeak.severity == .critical)
                case .balanced:
                    meetsDensityThreshold = (topLeak.severity == .critical || topLeak.growthBytes >= 350_000_000)
                case .detailed:
                    meetsDensityThreshold = true
                }
                if meetsDensityThreshold {
                    let key = "leak-\(NotificationService.normalizeProcessKey(topLeak.name))"
                    notificationService.notifyAnomalyIfAllowed(
                        dedupeKey: key,
                        category: .memoryLeak,
                        title: "Memory Leak Terdeteksi: \(topLeak.name)",
                        body: "RAM naik \(ByteFormatting.format(topLeak.growthBytes)) (+\(String(format: "%.0f", topLeak.rateMBPerMinute)) MB/menit).",
                        isCritical: topLeak.severity == .critical,
                        suppressNonCritical: smartContextState.suppressNonCriticalAlerts,
                        settings: settings,
                        now: now
                    )
                }
            }
        }
    }

    func isProcessFrozen(pid: Int32) -> Bool {
        frozenProcesses.contains(where: { $0.pid == pid })
    }

    func freezeUserProcess(pid: Int32, name: String, memoryBytes: Int64, isUserApp: Bool) {
        let result = memoryWatchdogService.freezeProcess(
            pid: pid,
            name: name,
            memoryBytes: memoryBytes,
            isUserApp: isUserApp
        )
        frozenProcesses = memoryWatchdogService.frozenRecords
        showToast(result.message)
    }

    func thawFrozenProcess(pid: Int32) {
        let result = memoryWatchdogService.thawProcess(pid: pid)
        frozenProcesses = memoryWatchdogService.frozenRecords
        showToast(result.message)
    }

    func thawAllFrozenProcesses() {
        let count = memoryWatchdogService.thawAllProcesses()
        frozenProcesses = []
        showToast(count > 0 ? "\(count) aplikasi dibekukan telah dicairkan." : "Tidak ada aplikasi dalam status beku.")
    }

    func freezeHeavyIdleApps() {
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let candidates = topProcesses.filter { proc in
            proc.pid != frontmostPID &&
            proc.memoryBytes >= 700_000_000 &&
            !isProcessFrozen(pid: proc.pid) &&
            MemoryWatchdogService.isSafeToFreeze(pid: proc.pid, processName: proc.name, isUserApp: proc.isUserApp)
        }

        guard !candidates.isEmpty else {
            showToast("Tidak ada aplikasi latar >= 700 MB yang aman dibekukan.")
            return
        }

        var frozenCount = 0
        for proc in candidates.prefix(3) {
            let res = memoryWatchdogService.freezeProcess(
                pid: proc.pid,
                name: proc.name,
                memoryBytes: proc.memoryBytes,
                isUserApp: proc.isUserApp
            )
            if res.success { frozenCount += 1 }
        }
        frozenProcesses = memoryWatchdogService.frozenRecords
        showToast(frozenCount > 0 ? "\(frozenCount) aplikasi idle berat dibekukan sementara (CPU 0%)." : "Gagal membekukan aplikasi target.")
    }

    private func evaluateSmartContextAndDrain(
        mem: MemorySnapshot,
        cpu: CPUSnapshot,
        procs: [ProcessMemoryItem],
        batt: BatterySnapshot?
    ) {
        let runningApps = NSWorkspace.shared.runningApplications.compactMap { $0.localizedName }
        let state = SmartContextService.detectContextProfile(
            runningAppNames: runningApps,
            processes: procs,
            battery: batt,
            memory: mem,
            settings: settings
        )
        smartContextState = state

        batteryDrainItems = SmartContextService.estimateProcessBatteryDrains(
            battery: batt,
            processes: procs,
            totalCPUPercent: cpu.totalPercent,
            limit: 6
        )

        if let prevDismissed = dismissedAutoAwakeProfile, prevDismissed != state.activeProfile {
            dismissedAutoAwakeProfile = nil
        }

        if settings.smartContextProfilesEnabled && !settings.smartAwakeTriggersEnabled {
            if state.activeProfile == .batterySaver && contextActivatedAwake {
                stopAwake(reason: "Profil Hemat Daya aktif: Keep-Awake dimatikan otomatis.", markContextDismissed: false)
            } else if let recMode = state.recommendedAwakeMode {
                let lowBatteryGuard = (batt?.isAvailable == true && batt?.isPluggedIn == false && settings.awakeAutoStopBatteryEnabled && batt!.chargePercent <= settings.awakeAutoStopBatteryPercent)
                if !isAwakeActive && !lowBatteryGuard && dismissedAutoAwakeProfile != state.activeProfile {
                    if awakeService.activate(mode: recMode, reason: "MacPulse Profil \(state.activeProfile.rawValue)") {
                        awakeMode = recMode
                        isAwakeActive = true
                        contextActivatedAwake = true
                        awakeTriggeredByApp = "Profil \(state.activeProfile.rawValue)"
                        awakeTotalSeconds = nil
                        awakeRemainingSeconds = nil
                        awakeAutoStoppedReason = nil
                    }
                }
            } else if contextActivatedAwake {
                stopAwake(reason: "Profil \(state.activeProfile.rawValue) aktif: Keep-Awake otomatis dilepas.", markContextDismissed: false)
            }
        }
    }

    func setManualContextProfile(_ kind: SmartContextProfileKind) {
        dismissedAutoAwakeProfile = nil
        settings.manualContextProfileOverride = kind
        let runningApps = NSWorkspace.shared.runningApplications.compactMap { $0.localizedName }
        smartContextState = SmartContextService.detectContextProfile(
            runningAppNames: runningApps,
            processes: topProcesses,
            battery: batterySnapshot,
            memory: memorySnapshot,
            settings: settings
        )
        showToast("Profil konteks diatur ke \(kind.rawValue).")
    }

    func toggleNotchHUD() {
        settings.notchHUDEnabled.toggle()
        onNotchHUDSettingChanged?()
        showToast(settings.notchHUDEnabled ? "Notch Hover HUD diaktifkan." : "Notch Hover HUD dimatikan.")
    }

    func toggleHotspotQuotaMode() {
        settings.hotspotQuotaModeEnabled.toggle()
        refreshNetworkDetails()
        showToast(settings.hotspotQuotaModeEnabled ? "Mode Hotspot diaktifkan (deteksi sedot kuota lebih sensitif)." : "Mode Hotspot dimatikan.")
    }

    // MARK: - v3.1 Live Speed Test (Apple networkQuality)

    func runSpeedTest() {
        guard !isRunningSpeedTest else { return }
        isRunningSpeedTest = true
        speedTestError = nil
        let sequential = (speedTestMode == .sequential)

        speedTestQueue.async { [weak self] in
            let outcome = NetworkInspectorService.runNetworkQualityTest(sequential: sequential) { proc in
                Task { @MainActor in
                    self?.activeSpeedTestProcess = proc
                }
            }
            Task { @MainActor in
                guard let self else { return }
                self.activeSpeedTestProcess = nil
                self.isRunningSpeedTest = false

                if let res = outcome.result {
                    self.latestSpeedTest = res
                    self.speedTestHistory = self.speedTestHistoryStore.recordResult(res)
                    self.speedTestError = nil
                    self.showToast(String(format: "Speed Test selesai: Unduh %.1f Mbps · Unggah %.1f Mbps · %d RPM", res.downloadMbps, res.uploadMbps, res.responsivenessRPM))
                } else if let err = outcome.errorMessage {
                    self.speedTestError = err
                    if err != "Uji kecepatan dibatalkan." {
                        self.showToast(err)
                    }
                }
            }
        }
    }

    func cancelSpeedTest() {
        guard isRunningSpeedTest else { return }
        activeSpeedTestProcess?.terminate()
        activeSpeedTestProcess = nil
        isRunningSpeedTest = false
        showToast("Uji kecepatan dibatalkan.")
    }

    static func verifyNoContextAwakeConflict() -> Bool {
        var testSettings = MacPulseSettings()
        testSettings.smartContextProfilesEnabled = true
        testSettings.smartAwakeTriggersEnabled = false

        let vm = MacPulseViewModel(previewSettings: testSettings)
        vm.isAwakeActive = true
        vm.contextActivatedAwake = true
        vm.awakeTriggeredByApp = "Profil Coding"
        vm.smartContextState = SmartContextState(
            activeProfile: .coding,
            isManualOverride: false,
            triggerReason: "Test",
            recommendedAwakeMode: .systemOnly,
            suppressNonCriticalAlerts: false
        )
        vm.statusMessage = nil

        // When smartAwakeTriggersEnabled == false, evaluateSmartAppTriggers must NOT kill context-activated Awake
        vm.evaluateSmartAppTriggers()
        let preservedContextAwake = vm.isAwakeActive && vm.awakeTriggeredByApp == "Profil Coding" && vm.statusMessage == nil

        // Manual stop should dismiss the current context profile so it doesn't re-trigger immediately
        vm.stopAwake(reason: "Dimatikan manual")
        let dismissedProperly = !vm.isAwakeActive && vm.dismissedAutoAwakeProfile == .coding

        // When contextActivatedAwake == false and an old app trigger remains, evaluateSmartAppTriggers should clean it up
        vm.isAwakeActive = true
        vm.contextActivatedAwake = false
        vm.awakeTriggeredByApp = "Docker"
        vm.evaluateSmartAppTriggers()
        let cleanedLegacyTrigger = !vm.isAwakeActive && vm.awakeTriggeredByApp == nil

        return preservedContextAwake && dismissedProperly && cleanedLegacyTrigger
    }
}
