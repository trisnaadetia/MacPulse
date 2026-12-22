import Foundation
import ImageIO
import CoreGraphics
import AppKit

struct PhotoAnalyzerService {
    private static let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "webp", "tiff", "bmp"]

    static func computeDHash(from cgImage: CGImage) -> UInt64 {
        let width = 9
        let height = 8
        var pixels = [UInt8](repeating: 0, count: width * height)
        guard let cs = CGColorSpace(name: CGColorSpace.linearGray),
              let ctx = CGContext(
                  data: &pixels,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.none.rawValue
              ) else {
            return 0
        }
        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var hash: UInt64 = 0
        var bit = 0
        for row in 0..<height {
            let rowOffset = row * width
            for col in 0..<(width - 1) {
                if pixels[rowOffset + col] > pixels[rowOffset + col + 1] {
                    hash |= (UInt64(1) << UInt64(bit))
                }
                bit += 1
            }
        }
        return hash
    }

    static func hammingDistance(_ a: UInt64, _ b: UInt64) -> Int {
        (a ^ b).nonzeroBitCount
    }

    static func computeSharpnessAndLuminance(from cgImage: CGImage) -> (sharpness: Double, meanLuminance: Double) {
        let width = 96
        let height = 96
        var pixels = [UInt8](repeating: 0, count: width * height)
        guard let cs = CGColorSpace(name: CGColorSpace.linearGray),
              let ctx = CGContext(
                  data: &pixels,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.none.rawValue
              ) else {
            return (0, 128)
        }
        ctx.interpolationQuality = .medium
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var lumSum: Double = 0
        for p in pixels {
            lumSum += Double(p)
        }
        let meanLum = lumSum / Double(pixels.count)

        var lapSum: Double = 0
        var lapSqSum: Double = 0
        var lapCount: Double = 0

        for y in 1..<(height - 1) {
            let row = y * width
            for x in 1..<(width - 1) {
                let idx = row + x
                let center = Int(pixels[idx])
                let lap = (4 * center) - Int(pixels[idx - 1]) - Int(pixels[idx + 1]) - Int(pixels[idx - width]) - Int(pixels[idx + width])
                let dLap = Double(lap)
                lapSum += dLap
                lapSqSum += dLap * dLap
                lapCount += 1.0
            }
        }

        let meanLap = lapCount > 0 ? (lapSum / lapCount) : 0
        let variance = lapCount > 0 ? max(0.0, (lapSqSum / lapCount) - (meanLap * meanLap)) : 0
        return (variance, meanLum)
    }

    static func scanPhotos(
        roots: [String]? = nil,
        timeBudget: TimeInterval = 7.0,
        maxPhotos: Int = 220
    ) -> (similarGroups: [SimilarPhotoGroup], qualityIssues: [AnalyzedPhotoItem], scannedCount: Int) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let targetRoots = roots ?? [
            "\(home)/Pictures",
            "\(home)/Desktop",
            "\(home)/Downloads"
        ]

        let deadline = Date().addingTimeInterval(timeBudget)
        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .contentModificationDateKey
        ]

        var analyzed: [AnalyzedPhotoItem] = []

        for rootPath in targetRoots {
            if Date() > deadline || analyzed.count >= maxPhotos { break }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: rootPath, isDirectory: &isDir), isDir.boolValue, fm.isReadableFile(atPath: rootPath) else {
                continue
            }

            guard let enumerator = fm.enumerator(
                at: URL(fileURLWithPath: rootPath, isDirectory: true),
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles],
                errorHandler: { _, _ in true }
            ) else { continue }

            while let url = enumerator.nextObject() as? URL {
                if Date() > deadline || analyzed.count >= maxPhotos { break }
                var skip = false
                autoreleasepool {
                    let lowerName = url.lastPathComponent.lowercased()
                    if lowerName.hasSuffix(".photoslibrary") || lowerName == ".trash" || lowerName == "node_modules" || lowerName == ".git" || url.pathExtension.lowercased() == "app" {
                        enumerator.skipDescendants()
                        skip = true
                        return
                    }
                    let ext = url.pathExtension.lowercased()
                    guard supportedExtensions.contains(ext) else { return }
                    guard let vals = try? url.resourceValues(forKeys: Set(keys)), vals.isSymbolicLink != true, vals.isRegularFile == true else { return }
                    let sizeBytes = Int64(vals.fileSize ?? vals.totalFileAllocatedSize ?? 0)
                    guard sizeBytes >= 20_000 else { return }

                    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return }
                    let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
                    let pxW = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0
                    let pxH = (props?[kCGImagePropertyPixelHeight] as? Int) ?? 0

                    let thumbOpts: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceThumbnailMaxPixelSize: 128,
                        kCGImageSourceCreateThumbnailWithTransform: true
                    ]
                    guard let thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts as CFDictionary) else { return }

                    let dHash = computeDHash(from: thumb)
                    let quality = computeSharpnessAndLuminance(from: thumb)

                    let issue: PhotoIssueKind?
                    if quality.meanLuminance < 32.0 {
                        issue = .tooDark
                    } else if quality.meanLuminance > 234.0 {
                        issue = .overexposed
                    } else if quality.sharpness < 26.0 {
                        issue = .blurry
                    } else {
                        issue = nil
                    }

                    analyzed.append(
                        AnalyzedPhotoItem(
                            name: url.lastPathComponent,
                            path: url.path,
                            sizeBytes: sizeBytes,
                            pixelWidth: pxW,
                            pixelHeight: pxH,
                            modifiedAt: vals.contentModificationDate,
                            dHash: dHash,
                            sharpnessScore: quality.sharpness,
                            meanLuminance: quality.meanLuminance,
                            issueKind: issue,
                            canMoveToTrash: StorageExplorerService.isSafeToTrash(path: url.path)
                        )
                    )
                }
                if skip { continue }
            }
        }

        // Greedy perceptual clustering using dHash Hamming distance <= 8
        var visited = Set<Int>()
        var similarGroups: [SimilarPhotoGroup] = []

        for i in 0..<analyzed.count {
            if visited.contains(i) { continue }
            var clusterIndices = [i]
            visited.insert(i)
            let anchorHash = analyzed[i].dHash

            for j in (i + 1)..<analyzed.count {
                if visited.contains(j) { continue }
                if hammingDistance(anchorHash, analyzed[j].dHash) <= 8 {
                    clusterIndices.append(j)
                    visited.insert(j)
                }
            }

            if clusterIndices.count >= 2 {
                let members = clusterIndices.map { analyzed[$0] }.sorted { a, b in
                    if abs(a.sharpnessScore - b.sharpnessScore) > 4.0 {
                        return a.sharpnessScore > b.sharpnessScore
                    }
                    return a.sizeBytes > b.sizeBytes
                }
                similarGroups.append(
                    SimilarPhotoGroup(
                        id: "sim-\(i)-\(members[0].dHash)",
                        photos: members
                    )
                )
            }
        }

        similarGroups.sort { $0.reclaimableBytes > $1.reclaimableBytes }
        let issues = analyzed
            .filter { $0.issueKind != nil }
            .sorted { $0.sharpnessScore < $1.sharpnessScore }

        return (Array(similarGroups.prefix(40)), Array(issues.prefix(60)), analyzed.count)
    }

    static func loadPreviewThumbnail(path: String, maxPixelSize: Int = 140) -> NSImage? {
        let url = URL(fileURLWithPath: path)
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return NSImage(cgImage: cgImg, size: NSSize(width: cgImg.width, height: cgImg.height))
    }
}
