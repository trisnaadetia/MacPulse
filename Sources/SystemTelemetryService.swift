import Foundation
import Darwin
import IOKit
import AppKit

final class SystemTelemetryService {
    static let shared = SystemTelemetryService()

    private let lock = NSLock()
    private var prevUserTicks: UInt64?
    private var prevSysTicks: UInt64?
    private var prevIdleTicks: UInt64?
    private var prevNiceTicks: UInt64?

    private var prevNetRxBytes: UInt64?
    private var prevNetTxBytes: UInt64?
    private var prevNetTimestamp: Date?

    private var prevDiskReadBytes: Int64?
    private var prevDiskWriteBytes: Int64?
    private var prevDiskTimestamp: Date?

    private var prevProcCPUTimes: [Int32: (totalNs: UInt64, time: Date)] = [:]

    private init() {}

    func sampleCPU() -> CPUSnapshot {
        let now = Date()
        let cores = max(1, ProcessInfo.processInfo.processorCount)

        var loadAvg = [Double](repeating: 0.0, count: 3)
        _ = getloadavg(&loadAvg, 3)

        var cpuInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &cpuInfo) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }

        guard kr == KERN_SUCCESS else {
            return CPUSnapshot(
                timestamp: now,
                totalPercent: 0,
                userPercent: 0,
                systemPercent: 0,
                idlePercent: 100,
                coreCount: cores,
                loadAverage1m: loadAvg[0],
                loadAverage5m: loadAvg[1],
                loadAverage15m: loadAvg[2]
            )
        }

        let userTicks = UInt64(cpuInfo.cpu_ticks.0)
        let sysTicks = UInt64(cpuInfo.cpu_ticks.1)
        let idleTicks = UInt64(cpuInfo.cpu_ticks.2)
        let niceTicks = UInt64(cpuInfo.cpu_ticks.3)

        lock.lock()
        defer { lock.unlock() }

        defer {
            prevUserTicks = userTicks
            prevSysTicks = sysTicks
            prevIdleTicks = idleTicks
            prevNiceTicks = niceTicks
        }

        guard let pu = prevUserTicks, let ps = prevSysTicks, let pi = prevIdleTicks, let pn = prevNiceTicks else {
            let approxPct = min(100.0, max(1.0, (loadAvg[0] / Double(cores)) * 100.0))
            return CPUSnapshot(
                timestamp: now,
                totalPercent: approxPct,
                userPercent: approxPct * 0.7,
                systemPercent: approxPct * 0.3,
                idlePercent: max(0.0, 100.0 - approxPct),
                coreCount: cores,
                loadAverage1m: loadAvg[0],
                loadAverage5m: loadAvg[1],
                loadAverage15m: loadAvg[2]
            )
        }

        let dUser = userTicks >= pu ? userTicks - pu : 0
        let dSys = sysTicks >= ps ? sysTicks - ps : 0
        let dIdle = idleTicks >= pi ? idleTicks - pi : 0
        let dNice = niceTicks >= pn ? niceTicks - pn : 0
        let total = Double(dUser + dSys + dIdle + dNice)

        guard total > 0 else {
            return CPUSnapshot(
                timestamp: now,
                totalPercent: 0,
                userPercent: 0,
                systemPercent: 0,
                idlePercent: 100,
                coreCount: cores,
                loadAverage1m: loadAvg[0],
                loadAverage5m: loadAvg[1],
                loadAverage15m: loadAvg[2]
            )
        }

        let userPct = (Double(dUser + dNice) / total) * 100.0
        let sysPct = (Double(dSys) / total) * 100.0
        let idlePct = (Double(dIdle) / total) * 100.0
        let totalPct = min(100.0, max(0.0, userPct + sysPct))

        return CPUSnapshot(
            timestamp: now,
            totalPercent: totalPct,
            userPercent: userPct,
            systemPercent: sysPct,
            idlePercent: idlePct,
            coreCount: cores,
            loadAverage1m: loadAvg[0],
            loadAverage5m: loadAvg[1],
            loadAverage15m: loadAvg[2]
        )
    }

    func sampleNetwork() -> NetworkSnapshot {
        let now = Date()
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        var totalRx: UInt64 = 0
        var totalTx: UInt64 = 0

        if getifaddrs(&ifaddr) == 0, let first = ifaddr {
            var ptr: UnsafeMutablePointer<ifaddrs>? = first
            while let p = ptr {
                let name = String(cString: p.pointee.ifa_name)
                if let addr = p.pointee.ifa_addr,
                   addr.pointee.sa_family == UInt8(AF_LINK),
                   name.hasPrefix("en"),
                   let rawData = p.pointee.ifa_data {
                    let data = rawData.assumingMemoryBound(to: if_data.self)
                    totalRx += UInt64(data.pointee.ifi_ibytes)
                    totalTx += UInt64(data.pointee.ifi_obytes)
                }
                ptr = p.pointee.ifa_next
            }
            freeifaddrs(first)
        }

        lock.lock()
        defer { lock.unlock() }

        defer {
            prevNetRxBytes = totalRx
            prevNetTxBytes = totalTx
            prevNetTimestamp = now
        }

        guard let pRx = prevNetRxBytes,
              let pTx = prevNetTxBytes,
              let pTime = prevNetTimestamp else {
            return NetworkSnapshot(
                timestamp: now,
                downloadBytesPerSec: 0,
                uploadBytesPerSec: 0,
                totalReceivedBytes: totalRx,
                totalSentBytes: totalTx
            )
        }

        let dt = max(0.25, now.timeIntervalSince(pTime))
        let dRx = totalRx >= pRx ? Double(totalRx - pRx) : 0.0
        let dTx = totalTx >= pTx ? Double(totalTx - pTx) : 0.0

        return NetworkSnapshot(
            timestamp: now,
            downloadBytesPerSec: dRx / dt,
            uploadBytesPerSec: dTx / dt,
            totalReceivedBytes: totalRx,
            totalSentBytes: totalTx
        )
    }

    func sampleDiskIO() -> DiskIOSnapshot {
        let now = Date()
        var iter: io_iterator_t = 0
        var readBytes: Int64 = 0
        var writeBytes: Int64 = 0

        if IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iter) == KERN_SUCCESS {
            defer { IOObjectRelease(iter) }
            var svc = IOIteratorNext(iter)
            while svc != 0 {
                var props: Unmanaged<CFMutableDictionary>?
                if IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                   let dict = props?.takeRetainedValue() as? [String: Any],
                   let stats = dict["Statistics"] as? [String: Any] {
                    readBytes += (stats["Bytes (Read)"] as? Int64) ?? 0
                    writeBytes += (stats["Bytes (Write)"] as? Int64) ?? 0
                }
                IOObjectRelease(svc)
                svc = IOIteratorNext(iter)
            }
        }

        lock.lock()
        defer { lock.unlock() }

        defer {
            prevDiskReadBytes = readBytes
            prevDiskWriteBytes = writeBytes
            prevDiskTimestamp = now
        }

        guard let pRead = prevDiskReadBytes,
              let pWrite = prevDiskWriteBytes,
              let pTime = prevDiskTimestamp else {
            return DiskIOSnapshot(
                timestamp: now,
                readBytesPerSec: 0,
                writeBytesPerSec: 0,
                totalReadBytes: readBytes,
                totalWriteBytes: writeBytes
            )
        }

        let dt = max(0.25, now.timeIntervalSince(pTime))
        let dRead = readBytes >= pRead ? Double(readBytes - pRead) : 0.0
        let dWrite = writeBytes >= pWrite ? Double(writeBytes - pWrite) : 0.0

        return DiskIOSnapshot(
            timestamp: now,
            readBytesPerSec: dRead / dt,
            writeBytesPerSec: dWrite / dt,
            totalReadBytes: readBytes,
            totalWriteBytes: writeBytes
        )
    }

    func fetchProcessesWithCPU(limit: Int = 40) -> [ProcessMemoryItem] {
        let now = Date()
        let initialCount = proc_listallpids(nil, 0)
        let capacity = max(512, Int(initialCount) + 64)
        var pids = [Int32](repeating: 0, count: capacity)
        let bytesWritten = proc_listallpids(&pids, Int32(capacity * MemoryLayout<Int32>.stride))
        guard bytesWritten > 0 else { return [] }

        let actualCount = min(capacity, Int(bytesWritten))
        let runningApps = Dictionary(
            NSWorkspace.shared.runningApplications.map { ($0.processIdentifier, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        let numer = Double(max(1, timebase.numer))
        let denom = Double(max(1, timebase.denom))

        var newCPUTimes: [Int32: (totalNs: UInt64, time: Date)] = [:]
        var items: [ProcessMemoryItem] = []
        let taskInfoSize = Int32(MemoryLayout<proc_taskinfo>.stride)

        lock.lock()
        let oldCPUTimes = prevProcCPUTimes
        lock.unlock()

        for i in 0..<actualCount {
            let pid = pids[i]
            if pid <= 0 { continue }

            var taskInfo = proc_taskinfo()
            let res = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, taskInfoSize)
            if res != taskInfoSize { continue }

            let rss = Int64(taskInfo.pti_resident_size)
            if rss < 10_000_000 { continue }

            let rawTicks = taskInfo.pti_total_user + taskInfo.pti_total_system
            let totalNs = UInt64((Double(rawTicks) * numer) / denom)
            newCPUTimes[pid] = (totalNs, now)

            var cpuPct = 0.0
            if let prev = oldCPUTimes[pid], totalNs >= prev.totalNs {
                let dt = now.timeIntervalSince(prev.time)
                if dt > 0.1 {
                    let deltaSec = Double(totalNs - prev.totalNs) / 1_000_000_000.0
                    cpuPct = min(800.0, max(0.0, (deltaSec / dt) * 100.0))
                }
            }

            let runningApp = runningApps[pid]
            let isUserApp = (runningApp?.activationPolicy == .regular)
            let name: String
            if let localized = runningApp?.localizedName, !localized.isEmpty {
                name = localized
            } else {
                var nameBuffer = [CChar](repeating: 0, count: 256)
                let len = proc_name(pid, &nameBuffer, UInt32(nameBuffer.count))
                if len > 0 {
                    name = String(cString: nameBuffer)
                } else {
                    var pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
                    let pLen = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
                    if pLen > 0 {
                        name = URL(fileURLWithPath: String(cString: pathBuffer)).lastPathComponent
                    } else {
                        name = "PID \(pid)"
                    }
                }
            }

            items.append(
                ProcessMemoryItem(
                    pid: pid,
                    name: name,
                    bundleIdentifier: runningApp?.bundleIdentifier,
                    memoryBytes: rss,
                    isUserApp: isUserApp,
                    cpuPercent: cpuPct
                )
            )
        }

        lock.lock()
        prevProcCPUTimes = newCPUTimes
        lock.unlock()

        return Array(items.sorted { $0.memoryBytes > $1.memoryBytes }.prefix(limit))
    }
}
