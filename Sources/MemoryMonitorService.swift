import Foundation
import Darwin
import AppKit

struct MemoryMonitorService {
    static func fetchMemorySnapshot() -> MemorySnapshot {
        let totalBytes = Int64(ProcessInfo.processInfo.physicalMemory)

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let pageBytes = Int64(max(4096, pageSize))

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        var activeBytes: Int64 = 0
        var wiredBytes: Int64 = 0
        var compressedBytes: Int64 = 0
        var cachedFilesBytes: Int64 = 0

        if kr == KERN_SUCCESS {
            activeBytes = Int64(vmStats.active_count) * pageBytes
            wiredBytes = Int64(vmStats.wire_count) * pageBytes
            compressedBytes = Int64(vmStats.compressor_page_count) * pageBytes
            cachedFilesBytes = Int64(vmStats.external_page_count) * pageBytes
        }

        let usedBytes = min(totalBytes, max(0, activeBytes + wiredBytes + compressedBytes))
        let freeBytes = max(0, totalBytes - usedBytes)
        let usedPercent = totalBytes > 0
            ? min(100.0, max(0.0, (Double(usedBytes) / Double(totalBytes)) * 100.0))
            : 0.0

        var swapUsage = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.stride
        var swapTotalBytes: Int64 = 0
        var swapUsedBytes: Int64 = 0
        if sysctlbyname("vm.swapusage", &swapUsage, &swapSize, nil, 0) == 0 {
            swapTotalBytes = Int64(swapUsage.xsu_total)
            swapUsedBytes = Int64(swapUsage.xsu_used)
        }

        var pressureRaw: Int32 = 1
        var pressureSize = MemoryLayout<Int32>.stride
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &pressureRaw, &pressureSize, nil, 0) != 0 {
            pressureRaw = 1
        }
        let pressure: MemoryPressureLevel
        if pressureRaw >= 4 {
            pressure = .critical
        } else if pressureRaw >= 2 {
            pressure = .warning
        } else {
            pressure = .normal
        }

        let thermal = ThermalLevel(state: ProcessInfo.processInfo.thermalState)

        return MemorySnapshot(
            timestamp: Date(),
            totalBytes: totalBytes,
            usedBytes: usedBytes,
            activeBytes: activeBytes,
            wiredBytes: wiredBytes,
            compressedBytes: compressedBytes,
            cachedFilesBytes: cachedFilesBytes,
            freeBytes: freeBytes,
            usedPercent: usedPercent,
            swapTotalBytes: swapTotalBytes,
            swapUsedBytes: swapUsedBytes,
            pressure: pressure,
            thermal: thermal
        )
    }

    static func fetchTopMemoryProcesses(limit: Int = 15) -> [ProcessMemoryItem] {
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

        var items: [ProcessMemoryItem] = []
        let taskInfoSize = Int32(MemoryLayout<proc_taskinfo>.stride)

        for i in 0..<actualCount {
            let pid = pids[i]
            if pid <= 0 { continue }

            var taskInfo = proc_taskinfo()
            let res = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, taskInfoSize)
            if res != taskInfoSize { continue }

            let rss = Int64(taskInfo.pti_resident_size)
            if rss < 10_000_000 { continue }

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
                        let full = String(cString: pathBuffer)
                        name = URL(fileURLWithPath: full).lastPathComponent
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
                    isUserApp: isUserApp
                )
            )
        }

        return Array(items.sorted { $0.memoryBytes > $1.memoryBytes }.prefix(limit))
    }
}
