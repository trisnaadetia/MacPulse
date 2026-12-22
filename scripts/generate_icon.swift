import AppKit
import CoreGraphics
import Foundation

func renderMacPulseIcon(pixelSize: Int) -> CGImage? {
    let s = CGFloat(pixelSize)
    guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
              data: nil,
              width: pixelSize,
              height: pixelSize,
              bitsPerComponent: 8,
              bytesPerRow: 0,
              space: cs,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else {
        return nil
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = s * 0.088
    let tileRect = CGRect(x: inset, y: inset, width: s - (inset * 2), height: s - (inset * 2))
    let cornerRadius = tileRect.width * 0.225
    let squirclePath = CGPath(roundedRect: tileRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle dark drop shadow behind squircle for Finder/Dock separation
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.04, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.28))
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Optical vertical Cobalt gradient (#2563EB top -> #1D4ED8 bottom)
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()
    let gradColors = [
        CGColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0), // bottom #1D4ED8
        CGColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1.0)  // top #2563EB
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: gradColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: tileRect.midX, y: tileRect.minY),
            end: CGPoint(x: tileRect.midX, y: tileRect.maxY),
            options: []
        )
    }
    ctx.restoreGState()

    // Hairline specular inner rim
    let rimInset = s * 0.008
    let rimRect = tileRect.insetBy(dx: rimInset, dy: rimInset)
    let rimPath = CGPath(roundedRect: rimRect, cornerWidth: max(2, cornerRadius - rimInset), cornerHeight: max(2, cornerRadius - rimInset), transform: nil)
    ctx.saveGState()
    ctx.addPath(rimPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.24))
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // Centered crisp MacBook vector glyph with interior ECG telemetry pulse
    let screenW = tileRect.width * 0.56
    let screenH = tileRect.height * 0.37
    let screenX = tileRect.midX - screenW / 2.0
    let screenY = tileRect.midY - screenH * 0.32
    let screenRect = CGRect(x: screenX, y: screenY, width: screenW, height: screenH)
    let screenCorner = max(1.5, s * 0.032)

    ctx.saveGState()
    let strokeW = max(1.2, s * 0.036)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let screenPath = CGPath(roundedRect: screenRect, cornerWidth: screenCorner, cornerHeight: screenCorner, transform: nil)
    ctx.addPath(screenPath)
    ctx.fillPath()
    ctx.addPath(screenPath)
    ctx.strokePath()

    // MacBook base lip below screen
    let baseW = tileRect.width * 0.68
    let baseH = max(1.5, s * 0.038)
    let baseX = tileRect.midX - baseW / 2.0
    let baseY = screenY - baseH * 1.45
    let basePath = CGPath(roundedRect: CGRect(x: baseX, y: baseY, width: baseW, height: baseH), cornerWidth: baseH / 2.0, cornerHeight: baseH / 2.0, transform: nil)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
    ctx.addPath(basePath)
    ctx.fillPath()

    // Interior telemetry ECG pulse line across the MacBook display
    let padX = screenW * 0.14
    let pulseStartX = screenX + padX
    let pulseEndX = screenX + screenW - padX
    let pulseSpan = pulseEndX - pulseStartX
    let midY = screenRect.midY

    let pulsePath = CGMutablePath()
    pulsePath.move(to: CGPoint(x: pulseStartX, y: midY))
    pulsePath.addLine(to: CGPoint(x: pulseStartX + pulseSpan * 0.28, y: midY))
    pulsePath.addLine(to: CGPoint(x: pulseStartX + pulseSpan * 0.40, y: midY + screenH * 0.24))
    pulsePath.addLine(to: CGPoint(x: pulseStartX + pulseSpan * 0.52, y: midY - screenH * 0.24))
    pulsePath.addLine(to: CGPoint(x: pulseStartX + pulseSpan * 0.64, y: midY + screenH * 0.14))
    pulsePath.addLine(to: CGPoint(x: pulseStartX + pulseSpan * 0.74, y: midY))
    pulsePath.addLine(to: CGPoint(x: pulseEndX, y: midY))

    ctx.addPath(pulsePath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.98))
    ctx.setLineWidth(max(1.0, s * 0.030))
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()
}

let scriptDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let projectDir = scriptDir.deletingLastPathComponent()
let resourcesDir = projectDir.appendingPathComponent("Resources", isDirectory: true)
let iconsetDir = URL(fileURLWithPath: "/tmp/MacPulse-AppIcon-\(UUID().uuidString).iconset", isDirectory: true)
let outputICNS = resourcesDir.appendingPathComponent("AppIcon.icns")

let fm = FileManager.default
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try fm.createDirectory(at: resourcesDir, withIntermediateDirectories: true)

let slots: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for slot in slots {
    guard let img = renderMacPulseIcon(pixelSize: slot.pixels) else {
        fputs("Failed to render \(slot.name)\n", stderr)
        exit(1)
    }
    let rep = NSBitmapImageRep(cgImage: img)
    rep.size = NSSize(width: slot.pixels, height: slot.pixels)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode \(slot.name)\n", stderr)
        exit(1)
    }
    try pngData.write(to: iconsetDir.appendingPathComponent(slot.name))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]
try proc.run()
proc.waitUntilExit()

try? fm.removeItem(at: iconsetDir)

if proc.terminationStatus != 0 {
    fputs("iconutil failed with exit status \(proc.terminationStatus)\n", stderr)
    exit(proc.terminationStatus)
}

print("Generated \(outputICNS.path)")
