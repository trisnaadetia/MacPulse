import SwiftUI
import AppKit

enum MacPulseTheme {
    enum Radius {
        static let card: CGFloat = 12
        static let control: CGFloat = 8
        static let badge: CGFloat = 6
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        dynamic(light: light, lightAlpha: 1.0, dark: dark, darkAlpha: 1.0)
    }

    private static func dynamic(light: UInt32, lightAlpha: CGFloat, dark: UInt32, darkAlpha: CGFloat) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            let hex = (match == .darkAqua) ? dark : light
            let alpha = (match == .darkAqua) ? darkAlpha : lightAlpha
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
        })
    }

    static let canvas = dynamic(light: 0xF6F7F9, dark: 0x111317)
    static let sidebar = dynamic(light: 0xEFEFF3, dark: 0x16191E)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1B1F26)
    static let popoverCard = dynamic(light: 0xFFFFFF, lightAlpha: 0.84, dark: 0x1E222A, darkAlpha: 0.82)
    static let controlFill = dynamic(light: 0x0F172A, lightAlpha: 0.055, dark: 0xFFFFFF, darkAlpha: 0.075)
    static let gaugeTrack = dynamic(light: 0x0F172A, lightAlpha: 0.08, dark: 0xFFFFFF, darkAlpha: 0.10)
    static let border = dynamic(light: 0x0F172A, lightAlpha: 0.085, dark: 0xFFFFFF, darkAlpha: 0.095)
    static let cardShadow = dynamic(light: 0x0F172A, lightAlpha: 0.05, dark: 0x000000, darkAlpha: 0.24)

    static let textPrimary = dynamic(light: 0x111827, dark: 0xF3F4F6)
    static let textSecondary = dynamic(light: 0x4B5563, dark: 0x9CA3AF)

    static let accent = dynamic(light: 0x1D4ED8, dark: 0x60A5FA)
    static let accentSolidFill = Color(red: 0.114, green: 0.306, blue: 0.847) // #1D4ED8
    static let accentSoftFill = dynamic(light: 0xEBF2FE, dark: 0x1E2B45)
    static let accentOnSoft = dynamic(light: 0x1E40AF, dark: 0x93C5FD)

    static let healthy = dynamic(light: 0x047857, dark: 0x34D399)
    static let healthySoftFill = dynamic(light: 0xECFDF5, dark: 0x132B23)

    static let warning = dynamic(light: 0xB45309, dark: 0xFBBF24)
    static let warningOnSoft = dynamic(light: 0x9A3412, dark: 0xFBBF24)
    static let warningSoftFill = dynamic(light: 0xFFF7E6, dark: 0x2C2212)

    static let critical = dynamic(light: 0xB91C1C, dark: 0xF87171)
    static let criticalSolidFill = Color(red: 0.725, green: 0.110, blue: 0.110) // #B91C1C
    static let criticalSoftFill = dynamic(light: 0xFEF2F2, dark: 0x33191D)

    static let accentStroke = dynamic(light: 0x2563EB, dark: 0x60A5FA)
    static let healthyStroke = dynamic(light: 0x059669, dark: 0x34D399)
    static let warningStroke = dynamic(light: 0xD97706, dark: 0xFBBF24)
    static let criticalStroke = dynamic(light: 0xDC2626, dark: 0xF87171)

    static let neutralSlate = dynamic(light: 0x64748B, dark: 0x7C889A)
    static let secondarySeries = dynamic(light: 0x475569, dark: 0x94A3B8)
    static let codeBlockFill = Color(red: 0.10, green: 0.11, blue: 0.14)
    static let codeBlockText = Color(red: 0.88, green: 0.92, blue: 0.97)
}

struct MacPulseBrandMark: View {
    var size: CGFloat = 32

    var body: some View {
        let radius = size * 0.27
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(MacPulseTheme.accentSolidFill)
                .frame(width: size, height: size)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                .frame(width: size, height: size)
            Image(systemName: "macbook")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundColor(.white)
        }
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

struct MPCardModifier: ViewModifier {
    var padding: CGFloat
    var cornerRadius: CGFloat
    var isPopoverSurface: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isPopoverSurface ? MacPulseTheme.popoverCard : MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 0.8)
            )
            .shadow(
                color: MacPulseTheme.cardShadow,
                radius: isPopoverSurface ? 4 : 7,
                x: 0,
                y: isPopoverSurface ? 1 : 2
            )
    }
}

extension View {
    func mpCard(padding: CGFloat = 12, cornerRadius: CGFloat = MacPulseTheme.Radius.card) -> some View {
        modifier(MPCardModifier(padding: padding, cornerRadius: cornerRadius, isPopoverSurface: false))
    }

    func mpPopoverCard(padding: CGFloat = 11, cornerRadius: CGFloat = MacPulseTheme.Radius.card) -> some View {
        modifier(MPCardModifier(padding: padding, cornerRadius: cornerRadius, isPopoverSurface: true))
    }
}

struct InteractiveTileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct CircularMetricGauge: View {
    var size: CGFloat = 86
    var lineWidth: CGFloat = 7
    let progress: Double
    var secondaryRatio: Double = 0
    let accentColor: Color
    let centerText: String
    let subtitle: String
    var centerFontSize: CGFloat = 20

    var body: some View {
        let clampedMain = min(1.0, max(0.0, progress))
        let clampedSecondary = min(clampedMain, max(0.0, secondaryRatio))
        let primaryArc = max(0.0, clampedMain - clampedSecondary)

        ZStack {
            Circle()
                .stroke(MacPulseTheme.gaugeTrack, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            if clampedSecondary > 0.005 {
                Circle()
                    .trim(from: primaryArc, to: clampedMain)
                    .stroke(
                        MacPulseTheme.warningStroke.opacity(0.7),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
                    )
                    .rotationEffect(.degrees(-90))
            }

            if primaryArc > 0.005 {
                Circle()
                    .trim(from: 0, to: primaryArc)
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 1) {
                Text(centerText)
                    .font(.system(size: centerFontSize, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundColor(MacPulseTheme.textPrimary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: max(9, centerFontSize * 0.44), weight: .semibold))
                        .tracking(0.4)
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct CategoryStorageBar: View {
    let snapshot: DiskSnapshot
    let folders: [FolderItem]

    private struct Segment: Identifiable {
        let id: String
        let label: String
        let bytes: Int64
        let color: Color
    }

    private var segments: [Segment] {
        let usedNonPurgeable = max(Int64(0), snapshot.usedBytes - snapshot.purgeableBytes)
        var categorySums: [FolderCategory: Int64] = [:]
        for item in folders {
            categorySums[item.category, default: 0] += item.sizeBytes
        }

        let orderedCats: [FolderCategory] = [.developer, .appData, .cache, .userFiles, .system]
        var catSegments: [Segment] = []
        var scannedTotal: Int64 = 0

        for cat in orderedCats {
            let val = categorySums[cat] ?? 0
            if val > 0 {
                let capped = min(val, max(Int64(0), usedNonPurgeable - scannedTotal))
                if capped > 0 {
                    catSegments.append(Segment(id: cat.rawValue, label: cat.displayName, bytes: capped, color: cat.tintColor))
                    scannedTotal += capped
                }
            }
        }
        catSegments.sort { $0.bytes > $1.bytes }

        var list = catSegments
        let otherBytes = max(Int64(0), usedNonPurgeable - scannedTotal)
        if otherBytes > 0 {
            list.append(Segment(
                id: "other",
                label: "Lainnya",
                bytes: otherBytes,
                color: MacPulseTheme.neutralSlate
            ))
        }

        if snapshot.purgeableBytes > 0 {
            list.append(Segment(
                id: "purgeable",
                label: "Purgeable",
                bytes: snapshot.purgeableBytes,
                color: MacPulseTheme.warningStroke
            ))
        }

        return list
    }

    var body: some View {
        let total = max(1.0, Double(snapshot.totalBytes))
        let activeSegments = segments

        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let totalWidth = max(1, geo.size.width)
                let visibleCount = activeSegments.count + (snapshot.rawFreeBytes > 0 ? 1 : 0)
                let gapTotal = CGFloat(max(0, visibleCount - 1)) * 1.5
                let usableWidth = max(10, totalWidth - gapTotal)

                HStack(spacing: 1.5) {
                    ForEach(activeSegments) { seg in
                        let w = max(3, usableWidth * CGFloat(Double(seg.bytes) / total))
                        Rectangle()
                            .fill(seg.color)
                            .frame(width: w)
                    }
                    if snapshot.rawFreeBytes > 0 {
                        Rectangle()
                            .fill(MacPulseTheme.gaugeTrack)
                            .frame(maxWidth: .infinity)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .frame(height: 8)

            let legendSegments = Array(activeSegments.prefix(6))
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), alignment: .leading),
                    GridItem(.flexible(), alignment: .leading)
                ],
                alignment: .leading,
                spacing: 5
            ) {
                ForEach(legendSegments) { seg in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(seg.color)
                            .frame(width: 7, height: 7)
                        Text(seg.label)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(ByteFormatting.format(seg.bytes))
                            .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                    .padding(.trailing, 8)
                }
            }
        }
    }
}

struct MemoryBreakdownBar: View {
    let snapshot: MemorySnapshot

    private struct MemSegment: Identifiable {
        let id: String
        let label: String
        let bytes: Int64
        let color: Color
    }

    var body: some View {
        let total = max(1.0, Double(snapshot.totalBytes))
        let segments: [MemSegment] = [
            MemSegment(id: "active", label: "Aplikasi", bytes: snapshot.activeBytes, color: MacPulseTheme.accentStroke),
            MemSegment(id: "wired", label: "Wired OS", bytes: snapshot.wiredBytes, color: MacPulseTheme.warningStroke),
            MemSegment(id: "compressed", label: "Kompresi", bytes: snapshot.compressedBytes, color: MacPulseTheme.secondarySeries),
            MemSegment(id: "cached", label: "Cache File", bytes: min(snapshot.cachedFilesBytes, snapshot.freeBytes), color: MacPulseTheme.healthyStroke)
        ].filter { $0.bytes > 0 }

        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let totalWidth = max(1, geo.size.width)
                let gapTotal = CGFloat(segments.count) * 1.5
                let usableWidth = max(10, totalWidth - gapTotal)

                HStack(spacing: 1.5) {
                    ForEach(segments) { seg in
                        let w = max(3, usableWidth * CGFloat(Double(seg.bytes) / total))
                        Rectangle()
                            .fill(seg.color)
                            .frame(width: w)
                    }
                    Rectangle()
                        .fill(MacPulseTheme.gaugeTrack)
                        .frame(maxWidth: .infinity)
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .frame(height: 8)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), alignment: .leading),
                    GridItem(.flexible(), alignment: .leading)
                ],
                alignment: .leading,
                spacing: 4
            ) {
                ForEach(segments) { seg in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(seg.color)
                            .frame(width: 7, height: 7)
                        Text(seg.label)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text(ByteFormatting.format(seg.bytes))
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }
            }
        }
    }
}

struct TelemetryLineChart: View {
    let entries: [HistoryEntry]
    let warningThreshold: Double
    let accentColor: Color

    var body: some View {
        if entries.count < 2 {
            VStack(spacing: 5) {
                Image(systemName: "waveform.path.ecg")
                    .font(.title3)
                    .foregroundColor(MacPulseTheme.textSecondary)
                if let single = entries.first {
                    Text(String(format: "Titik awal tercatat: %.1f%% terpakai", single.usedPercent))
                        .font(.caption.weight(.medium))
                        .foregroundColor(MacPulseTheme.textPrimary)
                } else {
                    Text("Menunggu sampel riwayat...")
                        .font(.caption.weight(.medium))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                Text("Grafik tergambar otomatis seiring sampel dicatat tiap 5 menit atau perubahan >= 50 MB.")
                    .font(.caption2)
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .frame(maxWidth: .infinity, minHeight: 124)
        } else {
            let values = entries.map { $0.usedPercent }
            let rawMin = min(values.min() ?? 0, warningThreshold)
            let rawMax = max(values.max() ?? 100, warningThreshold)
            let minY = max(0.0, floor(rawMin - 3.0))
            let maxY = min(100.0, ceil(rawMax + 2.0))
            let midY = (minY + maxY) / 2.0
            let spanY = max(1.0, maxY - minY)

            VStack(spacing: 4) {
                ZStack(alignment: .topLeading) {
                    Canvas { context, size in
                        let rightLabelPadding: CGFloat = 34
                        let plotWidth = max(20, size.width - rightLabelPadding)
                        let topPad: CGFloat = 8
                        let bottomPad: CGFloat = 6
                        let plotHeight = max(20, size.height - topPad - bottomPad)

                        func yPos(for value: Double) -> CGFloat {
                            let norm = (value - minY) / spanY
                            return topPad + plotHeight - (CGFloat(norm) * plotHeight)
                        }

                        func point(at index: Int) -> CGPoint {
                            let x = entries.count > 1
                                ? (CGFloat(index) / CGFloat(entries.count - 1)) * plotWidth
                                : plotWidth / 2.0
                            return CGPoint(x: x, y: yPos(for: entries[index].usedPercent))
                        }

                        for gridVal in [maxY, midY, minY] {
                            let gy = yPos(for: gridVal)
                            var gridPath = Path()
                            gridPath.move(to: CGPoint(x: 0, y: gy))
                            gridPath.addLine(to: CGPoint(x: plotWidth, y: gy))
                            context.stroke(
                                gridPath,
                                with: .color(MacPulseTheme.border),
                                style: StrokeStyle(lineWidth: 0.75)
                            )

                            let labelText = Text(String(format: "%.0f%%", gridVal))
                                .font(.system(size: 9, weight: .medium).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textSecondary)
                            context.draw(
                                labelText,
                                at: CGPoint(x: plotWidth + 5, y: gy),
                                anchor: .leading
                            )
                        }

                        let threshY = yPos(for: warningThreshold)
                        var threshPath = Path()
                        threshPath.move(to: CGPoint(x: 0, y: threshY))
                        threshPath.addLine(to: CGPoint(x: plotWidth, y: threshY))
                        context.stroke(
                            threshPath,
                            with: .color(MacPulseTheme.warning.opacity(0.85)),
                            style: StrokeStyle(lineWidth: 1.1, dash: [4, 3])
                        )

                        let pts = (0..<entries.count).map { point(at: $0) }
                        var linePath = Path()
                        var areaPath = Path()

                        if let first = pts.first {
                            linePath.move(to: first)
                            areaPath.move(to: CGPoint(x: first.x, y: topPad + plotHeight))
                            areaPath.addLine(to: first)

                            for i in 1..<pts.count {
                                let prev = pts[i - 1]
                                let curr = pts[i]
                                let midX = (prev.x + curr.x) / 2.0
                                let c1 = CGPoint(x: midX, y: prev.y)
                                let c2 = CGPoint(x: midX, y: curr.y)
                                linePath.addCurve(to: curr, control1: c1, control2: c2)
                                areaPath.addCurve(to: curr, control1: c1, control2: c2)
                            }

                            if let last = pts.last {
                                areaPath.addLine(to: CGPoint(x: last.x, y: topPad + plotHeight))
                                areaPath.closeSubpath()
                            }
                        }

                        context.fill(
                            areaPath,
                            with: .linearGradient(
                                Gradient(colors: [accentColor.opacity(0.22), accentColor.opacity(0.02)]),
                                startPoint: CGPoint(x: 0, y: topPad),
                                endPoint: CGPoint(x: 0, y: topPad + plotHeight)
                            )
                        )
                        context.stroke(
                            linePath,
                            with: .color(accentColor),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                        )

                        if let lastPt = pts.last {
                            let halo = CGRect(x: lastPt.x - 5.5, y: lastPt.y - 5.5, width: 11, height: 11)
                            context.fill(Path(ellipseIn: halo), with: .color(accentColor.opacity(0.24)))
                            let dot = CGRect(x: lastPt.x - 3, y: lastPt.y - 3, width: 6, height: 6)
                            context.fill(Path(ellipseIn: dot), with: .color(accentColor))
                        }
                    }
                    .frame(height: 124)

                    Text("Batas \(Int(warningThreshold))%")
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                .fill(MacPulseTheme.warningSoftFill)
                        )
                        .foregroundColor(MacPulseTheme.warning)
                        .padding(.top, 2)
                }

                HStack {
                    Text(entries.first?.timestamp.formatted(date: .omitted, time: .shortened) ?? "")
                        .font(.system(size: 9.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                    Spacer()
                    let minObs = values.min() ?? 0
                    let maxObs = values.max() ?? 0
                    Text(String(format: "Min %.1f%% · Maks %.1f%%", minObs, maxObs))
                        .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textSecondary)
                    Spacer()
                    Text(entries.last?.timestamp.formatted(date: .omitted, time: .shortened) ?? "")
                        .font(.system(size: 9.5))
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
            }
        }
    }
}
