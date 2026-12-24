import AppKit
import CoreGraphics
import Foundation

enum MenuBarStatusRenderer {
    static let barHeight: CGFloat = 22.0
    private static let iconBox: CGFloat = 18.0
    private static let leadingPad: CGFloat = 2.0
    private static let trailingPad: CGFloat = 2.0

    static func isDarkAppearance(_ appearance: NSAppearance) -> Bool {
        let match = appearance.bestMatch(from: [.darkAqua, .vibrantDark, .aqua, .vibrantLight])
        return match == .darkAqua || match == .vibrantDark
    }

    private static func primaryColor(isDark: Bool) -> NSColor {
        isDark
            ? NSColor(calibratedWhite: 0.96, alpha: 0.95)
            : NSColor(calibratedWhite: 0.10, alpha: 0.92)
    }

    private static func semanticDotColor(
        overallHealth: HealthLevel,
        isAwakeActive: Bool,
        isFocusRunning: Bool,
        isDark: Bool
    ) -> NSColor {
        switch overallHealth {
        case .critical:
            return isDark
                ? NSColor(calibratedRed: 1.0, green: 0.30, blue: 0.34, alpha: 1.0)
                : NSColor(calibratedRed: 0.86, green: 0.14, blue: 0.18, alpha: 1.0)
        case .warning:
            return isDark
                ? NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.16, alpha: 1.0)
                : NSColor(calibratedRed: 0.84, green: 0.44, blue: 0.02, alpha: 1.0)
        case .healthy:
            if isFocusRunning || isAwakeActive {
                return isDark
                    ? NSColor(calibratedRed: 0.28, green: 0.78, blue: 1.0, alpha: 1.0)
                    : NSColor(calibratedRed: 0.05, green: 0.46, blue: 0.90, alpha: 1.0)
            }
            return isDark
                ? NSColor(calibratedRed: 0.22, green: 0.88, blue: 0.68, alpha: 0.95)
                : NSColor(calibratedRed: 0.05, green: 0.62, blue: 0.44, alpha: 1.0)
        }
    }

    private static func valueColor(for item: MenuBarMetricItem, isDark: Bool) -> NSColor {
        if item.isAccent {
            return isDark
                ? NSColor(calibratedRed: 0.42, green: 0.84, blue: 1.0, alpha: 1.0)
                : NSColor(calibratedRed: 0.05, green: 0.42, blue: 0.86, alpha: 1.0)
        }
        switch item.level {
        case .critical:
            return isDark
                ? NSColor(calibratedRed: 1.0, green: 0.38, blue: 0.40, alpha: 1.0)
                : NSColor(calibratedRed: 0.82, green: 0.12, blue: 0.16, alpha: 1.0)
        case .warning:
            return isDark
                ? NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.24, alpha: 1.0)
                : NSColor(calibratedRed: 0.78, green: 0.40, blue: 0.02, alpha: 1.0)
        case .healthy:
            return primaryColor(isDark: isDark)
        }
    }

    private static func degToRad(_ deg: CGFloat) -> CGFloat {
        deg * .pi / 180.0
    }

    private static func measureWidth(
        for style: MenuBarLayoutStyle,
        items: [MenuBarMetricItem],
        hasSparkline: Bool
    ) -> (totalWidth: CGFloat, colWidths: [CGFloat]) {
        if style == .iconOnly || (items.isEmpty && !hasSparkline) {
            return (22.0, [])
        }
        let sparkExtra: CGFloat = hasSparkline ? 36.0 : 0.0

        switch style {
        case .stacked:
            let labelFont = NSFont.systemFont(ofSize: 6.8, weight: .bold)
            let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 10.2, weight: .semibold)
            let labelAttrs: [NSAttributedString.Key: Any] = [.font: labelFont, .kern: 0.25]
            let valueAttrs: [NSAttributedString.Key: Any] = [.font: valueFont]

            var colWidths: [CGFloat] = []
            for item in items {
                let lw = (item.label as NSString).size(withAttributes: labelAttrs).width
                let vw = (item.value as NSString).size(withAttributes: valueAttrs).width
                colWidths.append(ceil(max(lw, vw, 22.0)))
            }
            let iconToColsGap: CGFloat = 6.0
            let colGap: CGFloat = 11.0 // room for 1px hairline divider centered between columns
            let colsTotal = colWidths.reduce(0, +) + CGFloat(max(0, colWidths.count - 1)) * colGap
            let total = leadingPad + iconBox + (items.isEmpty ? 0 : iconToColsGap + colsTotal) + sparkExtra + trailingPad
            return (ceil(total), colWidths)

        case .inline:
            let labelFont = NSFont.systemFont(ofSize: 8.8, weight: .semibold)
            let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 11.2, weight: .semibold)
            let sepFont = NSFont.systemFont(ofSize: 10.0, weight: .bold)
            let labelAttrs: [NSAttributedString.Key: Any] = [.font: labelFont, .kern: 0.2]
            let valueAttrs: [NSAttributedString.Key: Any] = [.font: valueFont]
            let sepAttrs: [NSAttributedString.Key: Any] = [.font: sepFont]
            let dotWidth = ("·" as NSString).size(withAttributes: sepAttrs).width

            var total: CGFloat = leadingPad + iconBox + (items.isEmpty ? 0 : 5.0)
            var widths: [CGFloat] = []
            for (idx, item) in items.enumerated() {
                let lw = (item.label as NSString).size(withAttributes: labelAttrs).width
                let vw = (item.value as NSString).size(withAttributes: valueAttrs).width
                let segW = lw + 2.5 + vw
                widths.append(segW)
                total += segW
                if idx < items.count - 1 {
                    total += 5.0 + dotWidth + 5.0
                }
            }
            total += sparkExtra + trailingPad
            return (ceil(total), widths)

        case .iconOnly:
            return (22.0, [])
        }
    }

    private static func drawMiniSparkline(
        in rect: NSRect,
        values: [Double],
        primary: NSColor,
        accent: NSColor,
        isDark: Bool
    ) {
        guard let ctx = NSGraphicsContext.current?.cgContext, values.count >= 2 else { return }
        ctx.saveGState()
        let bgPath = CGPath(roundedRect: rect, cornerWidth: 3.0, cornerHeight: 3.0, transform: nil)
        ctx.addPath(bgPath)
        ctx.setFillColor(primary.withAlphaComponent(isDark ? 0.08 : 0.06).cgColor)
        ctx.fillPath()
        ctx.addPath(bgPath)
        ctx.setStrokeColor(primary.withAlphaComponent(isDark ? 0.16 : 0.14).cgColor)
        ctx.setLineWidth(0.6)
        ctx.strokePath()

        ctx.addPath(bgPath)
        ctx.clip()

        let recent = Array(values.suffix(16))
        let maxVal = max(100.0, recent.max() ?? 100.0)
        let padX: CGFloat = 1.5
        let padY: CGFloat = 1.5
        let innerW = rect.width - padX * 2
        let innerH = rect.height - padY * 2

        let linePath = CGMutablePath()
        let fillPath = CGMutablePath()
        for (idx, raw) in recent.enumerated() {
            let norm = max(0.0, min(1.0, raw / maxVal))
            let x = rect.minX + padX + (CGFloat(idx) / CGFloat(max(1, recent.count - 1))) * innerW
            let y = rect.minY + padY + CGFloat(norm) * innerH
            if idx == 0 {
                linePath.move(to: CGPoint(x: x, y: y))
                fillPath.move(to: CGPoint(x: x, y: rect.minY))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            } else {
                linePath.addLine(to: CGPoint(x: x, y: y))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
            if idx == recent.count - 1 {
                fillPath.addLine(to: CGPoint(x: x, y: rect.minY))
                fillPath.closeSubpath()
            }
        }

        ctx.addPath(fillPath)
        ctx.setFillColor(accent.withAlphaComponent(isDark ? 0.30 : 0.24).cgColor)
        ctx.fillPath()

        ctx.addPath(linePath)
        ctx.setStrokeColor(accent.cgColor)
        ctx.setLineWidth(1.2)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.restoreGState()
    }

    private static func drawPulseDialIcon(
        in rect: NSRect,
        primary: NSColor,
        dotColor: NSColor
    ) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        let center = CGPoint(x: rect.midX, y: rect.midY + 0.3)
        let dialR: CGFloat = 7.1
        let startDeg: CGFloat = 210.0
        let totalSweep: CGFloat = 240.0
        let endDeg = startDeg - totalSweep // -30
        let activeEndDeg = startDeg - totalSweep * 0.78 // 22.8

        // Subtle recessed track for full 240-deg sweep
        let trackPath = CGMutablePath()
        trackPath.addArc(center: center, radius: dialR, startAngle: degToRad(startDeg), endAngle: degToRad(endDeg), clockwise: true)
        ctx.addPath(trackPath)
        ctx.setStrokeColor(primary.withAlphaComponent(0.24).cgColor)
        ctx.setLineWidth(1.65)
        ctx.setLineCap(.round)
        ctx.strokePath()

        // Active 78% dial arc
        let arcPath = CGMutablePath()
        arcPath.addArc(center: center, radius: dialR, startAngle: degToRad(startDeg), endAngle: degToRad(activeEndDeg), clockwise: true)
        ctx.addPath(arcPath)
        ctx.setStrokeColor(primary.withAlphaComponent(0.95).cgColor)
        ctx.setLineWidth(1.75)
        ctx.setLineCap(.round)
        ctx.strokePath()

        // Crisp central ECG waveform
        let pulseW: CGFloat = 9.0
        let pulseAmp: CGFloat = 4.2
        let ox = center.x - pulseW * 0.5
        let my = center.y + 0.1
        let pts: [(CGFloat, CGFloat)] = [
            (0.00, 0.00),
            (0.18, 0.00),
            (0.30, -0.22),
            (0.44, 0.78),
            (0.58, -0.58),
            (0.71, 0.30),
            (0.82, 0.00),
            (1.00, 0.00)
        ]
        let pulsePath = CGMutablePath()
        for (idx, pt) in pts.enumerated() {
            let p = CGPoint(x: ox + pulseW * pt.0, y: my + pulseAmp * pt.1)
            if idx == 0 {
                pulsePath.move(to: p)
            } else {
                pulsePath.addLine(to: p)
            }
        }
        ctx.addPath(pulsePath)
        ctx.setStrokeColor(primary.cgColor)
        ctx.setLineWidth(1.38)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Semantic status dot tucked into bottom-right gap of dial
        let dotR: CGFloat = 2.35
        let dotCenter = CGPoint(x: center.x + 5.1, y: center.y - 4.7)
        let dotRect = CGRect(x: dotCenter.x - dotR, y: dotCenter.y - dotR, width: dotR * 2, height: dotR * 2)
        ctx.setFillColor(dotColor.cgColor)
        ctx.fillEllipse(in: dotRect)

        ctx.restoreGState()
    }

    static func makeStatusImage(
        items: [MenuBarMetricItem],
        overallHealth: HealthLevel,
        isAwakeActive: Bool,
        isFocusRunning: Bool,
        style: MenuBarLayoutStyle,
        forcedDarkAppearance: Bool? = nil,
        sparklineValues: [Double] = [],
        sparklineColor: NSColor? = nil
    ) -> NSImage {
        let hasSparkline = (style != .iconOnly && sparklineValues.count >= 2)
        let effectiveStyle: MenuBarLayoutStyle = (items.isEmpty && !hasSparkline && style != .iconOnly) ? .iconOnly : style
        let layout = measureWidth(for: effectiveStyle, items: items, hasSparkline: hasSparkline)
        let totalSize = NSSize(width: layout.totalWidth, height: barHeight)

        let image = NSImage(size: totalSize, flipped: false) { bounds in
            let isDark = forcedDarkAppearance ?? isDarkAppearance(NSAppearance.currentDrawing())
            let primary = primaryColor(isDark: isDark)
            let muted = primary.withAlphaComponent(isDark ? 0.56 : 0.58)
            let dotColor = semanticDotColor(
                overallHealth: overallHealth,
                isAwakeActive: isAwakeActive,
                isFocusRunning: isFocusRunning,
                isDark: isDark
            )

            let iconY = (bounds.height - iconBox) * 0.5
            let iconX: CGFloat = (effectiveStyle == .iconOnly)
                ? (bounds.width - iconBox) * 0.5
                : leadingPad
            drawPulseDialIcon(
                in: NSRect(x: iconX, y: iconY, width: iconBox, height: iconBox),
                primary: primary,
                dotColor: dotColor
            )

            guard effectiveStyle != .iconOnly else { return true }

            if !items.isEmpty {
                switch effectiveStyle {
                case .stacked:
                    let labelFont = NSFont.systemFont(ofSize: 6.8, weight: .bold)
                    let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 10.2, weight: .semibold)
                    let labelAttrs: [NSAttributedString.Key: Any] = [
                        .font: labelFont,
                        .foregroundColor: muted,
                        .kern: 0.25
                    ]

                    let colGap: CGFloat = 11.0
                    var cursorX: CGFloat = leadingPad + iconBox + 6.0

                    for (idx, item) in items.enumerated() {
                        let colW = layout.colWidths[idx]
                        let labelStr = item.label as NSString
                        let labelSize = labelStr.size(withAttributes: labelAttrs)
                        let lx = cursorX + (colW - labelSize.width) * 0.5
                        labelStr.draw(at: NSPoint(x: lx, y: 12.1), withAttributes: labelAttrs)

                        let valAttrs: [NSAttributedString.Key: Any] = [
                            .font: valueFont,
                            .foregroundColor: valueColor(for: item, isDark: isDark)
                        ]
                        let valStr = item.value as NSString
                        let valSize = valStr.size(withAttributes: valAttrs)
                        let vx = cursorX + (colW - valSize.width) * 0.5
                        valStr.draw(at: NSPoint(x: vx, y: 1.5), withAttributes: valAttrs)

                        cursorX += colW
                        if idx < items.count - 1 {
                            let divX = cursorX + colGap * 0.5
                            let divPath = NSBezierPath()
                            divPath.move(to: NSPoint(x: divX, y: 4.5))
                            divPath.line(to: NSPoint(x: divX, y: 17.5))
                            divPath.lineWidth = 0.75
                            primary.withAlphaComponent(isDark ? 0.16 : 0.15).setStroke()
                            divPath.stroke()
                            cursorX += colGap
                        }
                    }

                case .inline:
                    let labelFont = NSFont.systemFont(ofSize: 8.8, weight: .semibold)
                    let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 11.2, weight: .semibold)
                    let sepFont = NSFont.systemFont(ofSize: 10.0, weight: .bold)
                    let labelAttrs: [NSAttributedString.Key: Any] = [
                        .font: labelFont,
                        .foregroundColor: muted,
                        .kern: 0.2
                    ]
                    let sepAttrs: [NSAttributedString.Key: Any] = [
                        .font: sepFont,
                        .foregroundColor: primary.withAlphaComponent(0.32)
                    ]
                    let dotStr = "·" as NSString
                    let dotSize = dotStr.size(withAttributes: sepAttrs)

                    var cursorX: CGFloat = leadingPad + iconBox + 5.0
                    for (idx, item) in items.enumerated() {
                        let labelStr = item.label as NSString
                        let labelSize = labelStr.size(withAttributes: labelAttrs)
                        let ly = (bounds.height - labelSize.height) * 0.5 - 0.1
                        labelStr.draw(at: NSPoint(x: cursorX, y: ly), withAttributes: labelAttrs)
                        cursorX += labelSize.width + 2.5

                        let valAttrs: [NSAttributedString.Key: Any] = [
                            .font: valueFont,
                            .foregroundColor: valueColor(for: item, isDark: isDark)
                        ]
                        let valStr = item.value as NSString
                        let valSize = valStr.size(withAttributes: valAttrs)
                        let vy = (bounds.height - valSize.height) * 0.5 + 0.1
                        valStr.draw(at: NSPoint(x: cursorX, y: vy), withAttributes: valAttrs)
                        cursorX += valSize.width

                        if idx < items.count - 1 {
                            cursorX += 5.0
                            let sy = (bounds.height - dotSize.height) * 0.5
                            dotStr.draw(at: NSPoint(x: cursorX, y: sy), withAttributes: sepAttrs)
                            cursorX += dotSize.width + 5.0
                        }
                    }

                case .iconOnly:
                    break
                }
            }

            if hasSparkline {
                let sparkW: CGFloat = 26.0
                let sparkH: CGFloat = 14.0
                let sparkX = bounds.width - trailingPad - sparkW
                let sparkY = (bounds.height - sparkH) * 0.5
                if !items.isEmpty {
                    let divX = sparkX - 5.0
                    let divPath = NSBezierPath()
                    divPath.move(to: NSPoint(x: divX, y: 4.5))
                    divPath.line(to: NSPoint(x: divX, y: 17.5))
                    divPath.lineWidth = 0.75
                    primary.withAlphaComponent(isDark ? 0.16 : 0.15).setStroke()
                    divPath.stroke()
                }
                let defaultAccent = isDark
                    ? NSColor(calibratedRed: 0.32, green: 0.85, blue: 1.0, alpha: 0.98)
                    : NSColor(calibratedRed: 0.16, green: 0.38, blue: 0.90, alpha: 0.95)
                drawMiniSparkline(
                    in: NSRect(x: sparkX, y: sparkY, width: sparkW, height: sparkH),
                    values: sparklineValues,
                    primary: primary,
                    accent: sparklineColor ?? defaultAccent,
                    isDark: isDark
                )
            }

            return true
        }

        image.isTemplate = false
        return image
    }

    static func renderPreviewStripPNG(
        items: [MenuBarMetricItem],
        overallHealth: HealthLevel,
        isAwakeActive: Bool,
        isFocusRunning: Bool,
        dark: Bool,
        to url: URL
    ) {
        let scale: CGFloat = 2.0
        let width: CGFloat = 520
        let height: CGFloat = 196
        let pxW = Int(width * scale)
        let pxH = Int(height * scale)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pxW,
            pixelsHigh: pxH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return
        }
        rep.size = NSSize(width: width, height: height)

        NSGraphicsContext.saveGraphicsState()
        guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return
        }
        NSGraphicsContext.current = nsCtx

        // Backdrop canvas
        let canvasColor = dark
            ? NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.15, alpha: 1.0)
            : NSColor(calibratedRed: 0.90, green: 0.92, blue: 0.96, alpha: 1.0)
        canvasColor.setFill()
        NSBezierPath.fill(NSRect(x: 0, y: 0, width: width, height: height))

        let rows: [(title: String, style: MenuBarLayoutStyle)] = [
            ("BERTUMPUK (DEFAULT)", .stacked),
            ("SEBARIS", .inline),
            ("IKON SAJA", .iconOnly)
        ]

        let barFill = dark
            ? NSColor(calibratedRed: 0.15, green: 0.17, blue: 0.23, alpha: 0.95)
            : NSColor(calibratedWhite: 0.98, alpha: 0.95)
        let barBorder = dark
            ? NSColor(calibratedWhite: 1.0, alpha: 0.14)
            : NSColor(calibratedWhite: 0.0, alpha: 0.12)
        let titleColor = dark
            ? NSColor(calibratedWhite: 0.72, alpha: 0.9)
            : NSColor(calibratedWhite: 0.30, alpha: 0.9)

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .bold),
            .foregroundColor: titleColor,
            .kern: 0.6
        ]

        let rowTops: [CGFloat] = [142, 82, 22]
        for (idx, row) in rows.enumerated() {
            let y = rowTops[idx]
            (row.title as NSString).draw(at: NSPoint(x: 24, y: y + 32), withAttributes: titleAttrs)

            let barRect = NSRect(x: 24, y: y, width: width - 48, height: 28)
            let barPath = NSBezierPath(roundedRect: barRect, xRadius: 8, yRadius: 8)
            barFill.setFill()
            barPath.fill()
            barBorder.setStroke()
            barPath.lineWidth = 1.0
            barPath.stroke()

            let fakeClockAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: primaryColor(isDark: dark).withAlphaComponent(0.72)
            ]
            let clock = "Sel 15.10" as NSString
            let cSize = clock.size(withAttributes: fakeClockAttrs)
            clock.draw(at: NSPoint(x: barRect.maxX - cSize.width - 12, y: barRect.midY - cSize.height * 0.5), withAttributes: fakeClockAttrs)

            let sampleSpark: [Double] = row.style == .iconOnly
                ? []
                : [18, 26, 22, 34, 48, 39, 52, 64, 58, 42, 47, 61, 74, 56, 44, 38]
            let statusImg = makeStatusImage(
                items: row.style == .iconOnly ? [] : items,
                overallHealth: overallHealth,
                isAwakeActive: isAwakeActive,
                isFocusRunning: isFocusRunning,
                style: row.style,
                forcedDarkAppearance: dark,
                sparklineValues: sampleSpark
            )
            let drawRect = NSRect(
                x: barRect.maxX - cSize.width - 28 - statusImg.size.width,
                y: barRect.midY - statusImg.size.height * 0.5,
                width: statusImg.size.width,
                height: statusImg.size.height
            )
            statusImg.draw(in: drawRect)
        }

        NSGraphicsContext.restoreGraphicsState()

        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }
}
