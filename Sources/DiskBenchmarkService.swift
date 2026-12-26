import Foundation
import Darwin

struct DiskBenchmarkService {
    static func evaluateResult(
        writeMBps: Double,
        readMBps: Double,
        sampleSizeMB: Int,
        freeDiskPercent: Double,
        timestamp: Date = Date()
    ) -> DiskBenchmarkResult {
        let minSpeed = min(writeMBps, readMBps)
        let grade: String
        if minSpeed >= 2000 {
            grade = "Sangat Cepat"
        } else if minSpeed >= 1000 {
            grade = "Cepat"
        } else if minSpeed >= 450 {
            grade = "Normal"
        } else {
            grade = "Perlu Perhatian"
        }

        var advisory: String
        if freeDiskPercent < 15.0 {
            advisory = String(
                format: "Ruang kosong SSD tinggal %.1f%% (<15%%). Cache SLC bisa jenuh sehingga kecepatan tulis menurun; rapikan minimal 10 sampai 15 GB.",
                freeDiskPercent
            )
        } else if minSpeed >= 1500 {
            advisory = "Kecepatan sekuensial NVMe sangat baik untuk multitasking berat, kompilasi proyek, dan Swap memori."
        } else if minSpeed >= 700 {
            advisory = "Performa baca/tulis berada di rentang sehat untuk pemakaian harian."
        } else {
            advisory = "Kecepatan terukur relatif rendah. Pastikan tidak ada proses backup/build berat berjalan saat menguji."
        }

        return DiskBenchmarkResult(
            timestamp: timestamp,
            sampleSizeMB: sampleSizeMB,
            writeMBps: writeMBps,
            readMBps: readMBps,
            freeDiskPercentAtTest: freeDiskPercent,
            gradeLabel: grade,
            advisoryNote: advisory
        )
    }

    static func runSequentialBenchmark(
        sampleSizeMB: Int = 128,
        freeDiskBytes: Int64,
        freeDiskPercent: Double,
        directory: URL? = nil
    ) -> (result: DiskBenchmarkResult?, errorMessage: String?) {
        let clampedMB = max(8, min(512, sampleSizeMB))
        guard freeDiskBytes >= 2_000_000_000 else {
            return (nil, "Ruang kosong SSD kurang dari 2 GB. Kosongkan ruang terlebih dahulu demi keamanan sebelum menjalankan benchmark.")
        }

        let baseDir = directory ?? FileManager.default.temporaryDirectory
        let fileURL = baseDir.appendingPathComponent("macpulse-bench-\(UUID().uuidString).bin")
        defer {
            try? FileManager.default.removeItem(at: fileURL)
        }

        let chunkMB = 4
        let chunkBytes = chunkMB * 1024 * 1024
        let iterations = max(1, clampedMB / chunkMB)
        let actualTotalMB = Double(iterations * chunkMB)

        // Non-zero pseudo-random pattern so APFS does not compress or skip writes
        var pattern = [UInt8](repeating: 0, count: chunkBytes)
        var seed: UInt32 = 0x5A3C9E17
        pattern.withUnsafeMutableBytes { rawBuf in
            guard let ptr = rawBuf.baseAddress?.assumingMemoryBound(to: UInt32.self) else { return }
            let wordCount = chunkBytes / 4
            for i in 0..<wordCount {
                seed = seed &* 1664525 &+ 1013904223
                ptr[i] = seed
            }
        }

        let path = fileURL.path

        // 1. Sequential Write with F_NOCACHE + fsync
        let wfd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o600)
        guard wfd >= 0 else {
            return (nil, "Gagal membuat file uji sementara untuk benchmark SSD.")
        }
        _ = fcntl(wfd, F_NOCACHE, 1)

        let writeStart = CFAbsoluteTimeGetCurrent()
        var writeFailed = false
        pattern.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            for _ in 0..<iterations {
                var written = 0
                while written < chunkBytes {
                    let n = Darwin.write(wfd, base.advanced(by: written), chunkBytes - written)
                    if n <= 0 {
                        writeFailed = true
                        break
                    }
                    written += n
                }
                if writeFailed { break }
            }
        }
        fsync(wfd)
        let writeElapsed = max(0.001, CFAbsoluteTimeGetCurrent() - writeStart)
        close(wfd)

        if writeFailed {
            return (nil, "Pengujian tulis SSD gagal sebelum selesai.")
        }

        // 2. Sequential Read with F_NOCACHE
        let rfd = open(path, O_RDONLY)
        guard rfd >= 0 else {
            return (nil, "Gagal membuka kembali file uji untuk pengujian baca SSD.")
        }
        _ = fcntl(rfd, F_NOCACHE, 1)

        var readBuffer = [UInt8](repeating: 0, count: chunkBytes)
        let readStart = CFAbsoluteTimeGetCurrent()
        var readFailed = false
        readBuffer.withUnsafeMutableBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            for _ in 0..<iterations {
                var totalRead = 0
                while totalRead < chunkBytes {
                    let n = Darwin.read(rfd, base.advanced(by: totalRead), chunkBytes - totalRead)
                    if n <= 0 {
                        readFailed = true
                        break
                    }
                    totalRead += n
                }
                if readFailed { break }
            }
        }
        let readElapsed = max(0.001, CFAbsoluteTimeGetCurrent() - readStart)
        close(rfd)

        if readFailed {
            return (nil, "Pengujian baca SSD gagal sebelum selesai.")
        }

        let writeMBps = actualTotalMB / writeElapsed
        let readMBps = actualTotalMB / readElapsed

        let result = evaluateResult(
            writeMBps: writeMBps,
            readMBps: readMBps,
            sampleSizeMB: Int(actualTotalMB),
            freeDiskPercent: freeDiskPercent
        )
        return (result, nil)
    }
}
