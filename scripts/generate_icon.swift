import AppKit
import CoreGraphics
import Foundation

private struct RGBA {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    let a: CGFloat
}

private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * t
}

private func auroraColor(_ rawT: CGFloat, alpha: CGFloat = 1.0) -> CGColor {
    let t = max(0.0, min(1.0, rawT))
    // 0.00: #2DD4BF (mint-cyan)
    // 0.35: #22D3EE (cyan)
    // 0.68: #3B82F6 (electric azure)
    // 1.00: #A855F7 (vivid violet)
    let stops: [(t: CGFloat, c: RGBA)] = [
        (0.00, RGBA(r: 0.176, g: 0.831, b: 0.749, a: alpha)),
        (0.35, RGBA(r: 0.133, g: 0.827, b: 0.933, a: alpha)),
        (0.68, RGBA(r: 0.231, g: 0.510, b: 0.965, a: alpha)),
        (1.00, RGBA(r: 0.659, g: 0.333, b: 0.969, a: alpha))
    ]

    for i in 0..<(stops.count - 1) {
        let s0 = stops[i]
        let s1 = stops[i + 1]
        if t <= s1.t {
            let localT = (t - s0.t) / max(0.0001, s1.t - s0.t)
            return CGColor(
                red: lerp(s0.c.r, s1.c.r, localT),
                green: lerp(s0.c.g, s1.c.g, localT),
                blue: lerp(s0.c.b, s1.c.b, localT),
                alpha: alpha
            )
        }
    }
    let last = stops[stops.count - 1].c
    return CGColor(red: last.r, green: last.g, blue: last.b, alpha: alpha)
}

private func degToRad(_ deg: CGFloat) -> CGFloat {
    deg * .pi / 180.0
}

private func pointOnCircle(center: CGPoint, radius: CGFloat, deg: CGFloat) -> CGPoint {
    let rad = degToRad(deg)
    return CGPoint(x: center.x + cos(rad) * radius, y: center.y + sin(rad) * radius)
}

private func drawRadialGlow(
    ctx: CGContext,
    cs: CGColorSpace,
    center: CGPoint,
    radius: CGFloat,
    color: CGColor,
    zeroColor: CGColor
) {
    let colors = [color, zeroColor] as CFArray
    guard let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 1.0]) else { return }
    ctx.drawRadialGradient(
        grad,
        startCenter: center,
        startRadius: 0,
        endCenter: center,
        endRadius: radius,
        options: [.drawsAfterEndLocation]
    )
}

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
    ctx.interpolationQuality = .high

    // 1. macOS Squircle Tile & Contact Shadow
    let inset = s * 0.095
    let tileRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let tileW = tileRect.width
    let tileH = tileRect.height
    let cornerRadius = tileW * 0.225
    let squirclePath = CGPath(roundedRect: tileRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.022),
        blur: s * 0.045,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.36)
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(red: 0.027, green: 0.035, blue: 0.059, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // 2. Obsidian Carbon Glass Chassis (clipped to squircle)
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    // Rich vertical obsidian gradient: #07090F (bottom) -> #0E121B (mid) -> #1A1F2E (top)
    let bgColors = [
        CGColor(red: 0.027, green: 0.035, blue: 0.059, alpha: 1.0),
        CGColor(red: 0.055, green: 0.071, blue: 0.106, alpha: 1.0),
        CGColor(red: 0.102, green: 0.122, blue: 0.180, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: tileRect.midX, y: tileRect.minY),
            end: CGPoint(x: tileRect.midX, y: tileRect.maxY),
            options: []
        )
    }

    // Internal aurora radial glows
    drawRadialGlow(
        ctx: ctx,
        cs: cs,
        center: CGPoint(x: tileRect.minX + tileW * 0.24, y: tileRect.maxY - tileH * 0.20),
        radius: tileW * 0.62,
        color: CGColor(red: 0.133, green: 0.827, blue: 0.933, alpha: 0.22),
        zeroColor: CGColor(red: 0.133, green: 0.827, blue: 0.933, alpha: 0.0)
    )
    drawRadialGlow(
        ctx: ctx,
        cs: cs,
        center: CGPoint(x: tileRect.midX, y: tileRect.midY + tileH * 0.16),
        radius: tileW * 0.56,
        color: CGColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 0.15),
        zeroColor: CGColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 0.0)
    )
    drawRadialGlow(
        ctx: ctx,
        cs: cs,
        center: CGPoint(x: tileRect.maxX - tileW * 0.20, y: tileRect.minY + tileH * 0.22),
        radius: tileW * 0.60,
        color: CGColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 0.22),
        zeroColor: CGColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 0.0)
    )

    // Subtle curved glass top sheen
    drawRadialGlow(
        ctx: ctx,
        cs: cs,
        center: CGPoint(x: tileRect.midX, y: tileRect.maxY + tileH * 0.12),
        radius: tileW * 0.68,
        color: CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.13),
        zeroColor: CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
    )

    // 3. Recessed Precision Telemetry Dial Well
    let dialCenter = CGPoint(x: tileRect.midX, y: tileRect.midY - tileH * 0.02)
    let wellR = tileW * 0.385
    let wellRect = CGRect(x: dialCenter.x - wellR, y: dialCenter.y - wellR, width: wellR * 2, height: wellR * 2)
    let wellPath = CGPath(ellipseIn: wellRect, transform: nil)

    ctx.saveGState()
    ctx.addPath(wellPath)
    ctx.clip()
    let wellColors = [
        CGColor(red: 0.024, green: 0.031, blue: 0.055, alpha: 0.96),
        CGColor(red: 0.043, green: 0.055, blue: 0.090, alpha: 0.92),
        CGColor(red: 0.067, green: 0.086, blue: 0.141, alpha: 0.85)
    ] as CFArray
    if let wellGrad = CGGradient(colorsSpace: cs, colors: wellColors, locations: [0.0, 0.72, 1.0]) {
        ctx.drawRadialGradient(
            wellGrad,
            startCenter: dialCenter,
            startRadius: 0,
            endCenter: dialCenter,
            endRadius: wellR,
            options: []
        )
    }
    ctx.restoreGState()

    if pixelSize >= 64 {
        ctx.saveGState()
        ctx.addPath(wellPath)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.09))
        ctx.setLineWidth(max(1.0, s * 0.0045))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // 4. 240-Degree Aurora Performance Arc
    let dialR = tileW * 0.305
    let arcW = pixelSize <= 32 ? tileW * 0.115 : tileW * 0.088
    let startDeg: CGFloat = 210.0 // 7 o'clock
    let totalSweepDeg: CGFloat = 240.0 // over 12 o'clock to 5 o'clock (-30 deg)
    let activeFraction: CGFloat = 0.78
    let activeSweepDeg = totalSweepDeg * activeFraction
    let endDeg = startDeg - totalSweepDeg // -30.0
    let activeEndDeg = startDeg - activeSweepDeg // 22.8

    // 24 precision micro-ticks inside track (pixelSize >= 64)
    if pixelSize >= 64 {
        ctx.saveGState()
        ctx.setLineCap(.round)
        let tickOuter = dialR - arcW * 0.72
        for i in 0...24 {
            let isMajor = (i % 6 == 0)
            let t = CGFloat(i) / 24.0
            let deg = startDeg - totalSweepDeg * t
            let tickLen = isMajor ? tileW * 0.032 : tileW * 0.018
            let p0 = pointOnCircle(center: dialCenter, radius: tickOuter - tickLen, deg: deg)
            let p1 = pointOnCircle(center: dialCenter, radius: tickOuter, deg: deg)
            ctx.beginPath()
            ctx.move(to: p0)
            ctx.addLine(to: p1)
            ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: isMajor ? 0.28 : 0.12))
            ctx.setLineWidth(max(1.0, s * (isMajor ? 0.007 : 0.0042)))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    // Recessed inactive track
    let trackPath = CGMutablePath()
    trackPath.addArc(center: dialCenter, radius: dialR, startAngle: degToRad(startDeg), endAngle: degToRad(endDeg), clockwise: true)
    ctx.saveGState()
    ctx.addPath(trackPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.09))
    ctx.setLineWidth(arcW)
    ctx.setLineCap(.round)
    ctx.strokePath()
    ctx.restoreGState()

    let segments = 96

    // Glow pass inside transparency layer
    ctx.saveGState()
    ctx.setShadow(
        offset: .zero,
        blur: s * 0.042,
        color: CGColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 0.55)
    )
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.setLineCap(.round)
    ctx.setLineWidth(arcW * 1.15)
    for i in 0..<segments {
        let t0 = CGFloat(i) / CGFloat(segments)
        let t1 = CGFloat(i + 1) / CGFloat(segments)
        let a0 = startDeg - activeSweepDeg * t0
        let a1 = startDeg - activeSweepDeg * max(0.0, t1 + 0.004)
        let clampedA1 = max(activeEndDeg, a1)
        let seg = CGMutablePath()
        seg.addArc(center: dialCenter, radius: dialR, startAngle: degToRad(a0), endAngle: degToRad(clampedA1), clockwise: true)
        ctx.addPath(seg)
        ctx.setStrokeColor(auroraColor((t0 + t1) * 0.5, alpha: 0.65))
        ctx.strokePath()
    }
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // Core luminous arc pass
    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineWidth(arcW)
    for i in 0..<segments {
        let t0 = CGFloat(i) / CGFloat(segments)
        let t1 = CGFloat(i + 1) / CGFloat(segments)
        let a0 = startDeg - activeSweepDeg * t0
        let a1 = startDeg - activeSweepDeg * max(0.0, t1 + 0.004)
        let clampedA1 = max(activeEndDeg, a1)
        let seg = CGMutablePath()
        seg.addArc(center: dialCenter, radius: dialR, startAngle: degToRad(a0), endAngle: degToRad(clampedA1), clockwise: true)
        ctx.addPath(seg)
        ctx.setStrokeColor(auroraColor((t0 + t1) * 0.5, alpha: 1.0))
        ctx.strokePath()
    }
    ctx.restoreGState()

    // Liquid-glass specular ridge on active arc (pixelSize >= 64)
    if pixelSize >= 64 {
        let ridgePath = CGMutablePath()
        ridgePath.addArc(
            center: dialCenter,
            radius: dialR + arcW * 0.16,
            startAngle: degToRad(startDeg - 2.0),
            endAngle: degToRad(activeEndDeg + 3.0),
            clockwise: true
        )
        ctx.saveGState()
        ctx.addPath(ridgePath)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.24))
        ctx.setLineWidth(max(1.0, arcW * 0.16))
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // Leading tip specular orb
    let tipPoint = pointOnCircle(center: dialCenter, radius: dialR, deg: activeEndDeg)
    let haloR = arcW * 0.62
    drawRadialGlow(
        ctx: ctx,
        cs: cs,
        center: tipPoint,
        radius: haloR,
        color: CGColor(red: 0.90, green: 0.80, blue: 1.0, alpha: 0.42),
        zeroColor: CGColor(red: 0.659, green: 0.333, blue: 0.969, alpha: 0.0)
    )
    let coreR = arcW * 0.34
    let coreRect = CGRect(x: tipPoint.x - coreR, y: tipPoint.y - coreR, width: coreR * 2, height: coreR * 2)
    ctx.saveGState()
    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.96))
    ctx.fillEllipse(in: coreRect)
    ctx.restoreGState()

    // 5. Central Luminous Pulse Waveform (ECG Telemetry Spark)
    let pulseW = dialR * 1.16
    let amp = dialR * 0.52
    let pulseOriginX = dialCenter.x - pulseW / 2.0
    let pulseMidY = dialCenter.y + tileH * 0.005

    let waypoints: [(CGFloat, CGFloat)] = [
        (0.00, 0.00),
        (0.20, 0.00),
        (0.29, -0.18),
        (0.42, 0.76),
        (0.55, -0.58),
        (0.67, 0.34),
        (0.76, 0.00),
        (1.00, 0.00)
    ]

    let pulsePath = CGMutablePath()
    for (idx, wp) in waypoints.enumerated() {
        let pt = CGPoint(x: pulseOriginX + pulseW * wp.0, y: pulseMidY + amp * wp.1)
        if idx == 0 {
            pulsePath.move(to: pt)
        } else {
            pulsePath.addLine(to: pt)
        }
    }

    let pulseLineW = pixelSize <= 32 ? max(1.6, s * 0.062) : max(2.0, s * 0.036)

    // Bloom pass
    ctx.saveGState()
    ctx.setShadow(
        offset: .zero,
        blur: s * 0.030,
        color: CGColor(red: 0.133, green: 0.827, blue: 0.933, alpha: 0.80)
    )
    ctx.addPath(pulsePath)
    ctx.setStrokeColor(CGColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 0.72))
    ctx.setLineWidth(pulseLineW * 1.12)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // Crisp gradient foreground pass (extended past round end-caps so no color seams appear)
    ctx.saveGState()
    ctx.addPath(pulsePath)
    ctx.setLineWidth(pulseLineW)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let pulseColors = [
        CGColor(red: 0.404, green: 0.910, blue: 0.976, alpha: 1.0), // #67E8F9
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),       // #FFFFFF
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),       // #FFFFFF
        CGColor(red: 0.867, green: 0.839, blue: 0.996, alpha: 1.0)  // #DDD6FE
    ] as CFArray
    if let pulseGrad = CGGradient(colorsSpace: cs, colors: pulseColors, locations: [0.0, 0.34, 0.66, 1.0]) {
        ctx.drawLinearGradient(
            pulseGrad,
            start: CGPoint(x: pulseOriginX - pulseLineW, y: pulseMidY),
            end: CGPoint(x: pulseOriginX + pulseW + pulseLineW, y: pulseMidY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // Inner bevel shadow ring just inside the squircle edge
    let innerBevelInset = s * 0.013
    let innerBevelRect = tileRect.insetBy(dx: innerBevelInset, dy: innerBevelInset)
    let innerBevelPath = CGPath(roundedRect: innerBevelRect, cornerWidth: max(2, cornerRadius - innerBevelInset), cornerHeight: max(2, cornerRadius - innerBevelInset), transform: nil)
    ctx.saveGState()
    ctx.addPath(innerBevelPath)
    ctx.setStrokeColor(CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.45))
    ctx.setLineWidth(max(0.8, s * 0.006))
    ctx.strokePath()
    ctx.restoreGState()

    // Machined diagonal specular outer rim
    let rimInset = s * 0.006
    let rimRect = tileRect.insetBy(dx: rimInset, dy: rimInset)
    let rimPath = CGPath(roundedRect: rimRect, cornerWidth: max(2, cornerRadius - rimInset), cornerHeight: max(2, cornerRadius - rimInset), transform: nil)
    ctx.saveGState()
    ctx.addPath(rimPath)
    ctx.setLineWidth(max(1.0, s * 0.011))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let rimColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.36),
        CGColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 0.14),
        CGColor(red: 0.659, green: 0.333, blue: 0.969, alpha: 0.22)
    ] as CFArray
    if let rimGrad = CGGradient(colorsSpace: cs, colors: rimColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            rimGrad,
            start: CGPoint(x: tileRect.minX, y: tileRect.maxY),
            end: CGPoint(x: tileRect.maxX, y: tileRect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    ctx.restoreGState() // end squircle clip

    return ctx.makeImage()
}

private func writePNG(_ image: CGImage, pixelSize: Int, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "MacPulseIconGen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    try pngData.write(to: url)
}

let scriptDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let projectDir = scriptDir.deletingLastPathComponent()
let resourcesDir = projectDir.appendingPathComponent("Resources", isDirectory: true)
let iconsetDir = URL(fileURLWithPath: "/tmp/MacPulse-AppIcon-\(UUID().uuidString).iconset", isDirectory: true)
let outputICNS = resourcesDir.appendingPathComponent("AppIcon.icns")

let fm = FileManager.default
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try fm.createDirectory(at: resourcesDir, withIntermediateDirectories: true)

var previewDir: URL? = nil
if let idx = CommandLine.arguments.firstIndex(of: "--export-preview"), idx + 1 < CommandLine.arguments.count {
    let dir = URL(fileURLWithPath: CommandLine.arguments[idx + 1], isDirectory: true)
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    previewDir = dir
}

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
    try writePNG(img, pixelSize: slot.pixels, to: iconsetDir.appendingPathComponent(slot.name))

    if let previewDir {
        if slot.name == "icon_512x512@2x.png" {
            try writePNG(img, pixelSize: 1024, to: previewDir.appendingPathComponent("appicon_1024.png"))
        } else if slot.name == "icon_32x32@2x.png" {
            try writePNG(img, pixelSize: 64, to: previewDir.appendingPathComponent("appicon_64.png"))
        }
    }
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
if let previewDir {
    print("Exported previews to \(previewDir.path)")
}
