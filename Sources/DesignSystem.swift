import SwiftUI
import AppKit

enum MacPulseTheme {
    enum Radius {
        static let card: CGFloat = 18
        static let control: CGFloat = 11
        static let badge: CGFloat = 7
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

    static let canvas = dynamic(light: 0xECF0F8, dark: 0x070A12)
    static let sidebar = dynamic(light: 0xFFFFFF, lightAlpha: 0.78, dark: 0x111625, darkAlpha: 0.78)
    static let card = dynamic(light: 0xFFFFFF, lightAlpha: 0.82, dark: 0x131826, darkAlpha: 0.76)
    static let popoverCard = dynamic(light: 0xFFFFFF, lightAlpha: 0.84, dark: 0x141A29, darkAlpha: 0.82)
    static let controlFill = dynamic(light: 0x1E293B, lightAlpha: 0.055, dark: 0xFFFFFF, darkAlpha: 0.08)
    static let gaugeTrack = dynamic(light: 0x1E293B, lightAlpha: 0.09, dark: 0xFFFFFF, darkAlpha: 0.12)
    static let border = dynamic(light: 0x0F172A, lightAlpha: 0.085, dark: 0xFFFFFF, darkAlpha: 0.11)
    static let specularTopBorder = dynamic(light: 0xFFFFFF, lightAlpha: 0.95, dark: 0xFFFFFF, darkAlpha: 0.22)
    static let cardShadow = dynamic(light: 0x1E293B, lightAlpha: 0.08, dark: 0x000000, darkAlpha: 0.45)

    static let auroraPrimary = dynamic(light: 0x6366F1, lightAlpha: 0.16, dark: 0x6366F1, darkAlpha: 0.26)
    static let auroraSecondary = dynamic(light: 0x06B6D4, lightAlpha: 0.15, dark: 0x06B6D4, darkAlpha: 0.22)
    static let auroraWarm = dynamic(light: 0xF43F5E, lightAlpha: 0.11, dark: 0xF43F5E, darkAlpha: 0.18)

    static let textPrimary = dynamic(light: 0x0F172A, dark: 0xF8FAFC)
    static let textSecondary = dynamic(light: 0x475569, dark: 0x94A3B8)

    static let accent = dynamic(light: 0x4F46E5, dark: 0x67E8F9)
    static let accentSolidFill = Color(red: 0.31, green: 0.28, blue: 0.90)
    static let accentGradient = LinearGradient(
        colors: [
            Color(red: 0.38, green: 0.34, blue: 0.96),
            Color(red: 0.06, green: 0.68, blue: 0.92)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let accentSoftFill = dynamic(light: 0xEAEBFF, dark: 0x1B2042)
    static let accentOnSoft = dynamic(light: 0x3730A3, dark: 0xA5B4FC)

    static let healthy = dynamic(light: 0x047857, dark: 0x34D399)
    static let healthySoftFill = dynamic(light: 0xECFDF5, dark: 0x0F2922)

    static let warning = dynamic(light: 0xB45309, dark: 0xFBBF24)
    static let warningOnSoft = dynamic(light: 0x9A3412, dark: 0xFCD34D)
    static let warningSoftFill = dynamic(light: 0xFFF7E6, dark: 0x2B2010)

    static let critical = dynamic(light: 0xB91C1C, dark: 0xFB7185)
    static let criticalSolidFill = Color(red: 0.80, green: 0.14, blue: 0.24)
    static let criticalSoftFill = dynamic(light: 0xFEF2F2, dark: 0x33151E)

    static let accentStroke = dynamic(light: 0x4F46E5, dark: 0x67E8F9)
    static let healthyStroke = dynamic(light: 0x059669, dark: 0x34D399)
    static let warningStroke = dynamic(light: 0xD97706, dark: 0xFBBF24)
    static let criticalStroke = dynamic(light: 0xE11D48, dark: 0xFB7185)

    static let neutralSlate = dynamic(light: 0x64748B, dark: 0x64748B)
    static let secondarySeries = dynamic(light: 0x0891B2, dark: 0xA78BFA)
    static let codeBlockFill = Color(red: 0.06, green: 0.08, blue: 0.13)
    static let codeBlockText = Color(red: 0.88, green: 0.92, blue: 0.99)

    static var specularBorderGradient: LinearGradient {
        LinearGradient(
            colors: [specularTopBorder, border],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func tabColor(for tab: DesktopTab) -> Color {
        switch tab {
        case .overview: return dynamic(light: 0x4F46E5, dark: 0x818CF8)
        case .storage: return dynamic(light: 0x0284C7, dark: 0x38BDF8)
        case .telemetry: return dynamic(light: 0x0D9488, dark: 0x2DD4BF)
        case .battery: return dynamic(light: 0x059669, dark: 0x34D399)
        case .cleaner: return dynamic(light: 0x7C3AED, dark: 0xC084FC)
        case .developer: return dynamic(light: 0xD97706, dark: 0xFBBF24)
        case .focus: return dynamic(light: 0x2563EB, dark: 0x60A5FA)
        case .startupAgents: return dynamic(light: 0x475569, dark: 0x94A3B8)
        case .privacy: return dynamic(light: 0xE11D48, dark: 0xFB7185)
        case .settings: return dynamic(light: 0x475569, dark: 0x94A3B8)
        }
    }
}

struct AmbientAuroraBackdrop: View {
    let healthLevel: HealthLevel

    private var healthGlow: Color {
        switch healthLevel {
        case .healthy: return MacPulseTheme.healthyStroke.opacity(0.20)
        case .warning: return MacPulseTheme.warningStroke.opacity(0.18)
        case .critical: return MacPulseTheme.auroraWarm
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)
            ZStack {
                MacPulseTheme.canvas

                RadialGradient(
                    colors: [healthGlow, Color.clear],
                    center: UnitPoint(x: 0.16, y: 0.12),
                    startRadius: 10,
                    endRadius: max(w, h) * 0.58
                )

                RadialGradient(
                    colors: [MacPulseTheme.auroraPrimary, Color.clear],
                    center: UnitPoint(x: 0.86, y: 0.14),
                    startRadius: 10,
                    endRadius: max(w, h) * 0.56
                )

                RadialGradient(
                    colors: [MacPulseTheme.auroraSecondary, Color.clear],
                    center: UnitPoint(x: 0.72, y: 0.88),
                    startRadius: 10,
                    endRadius: max(w, h) * 0.55
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct ArcScoreGauge: View {
    var size: CGFloat = 132
    var lineWidth: CGFloat = 11
    let progress: Double
    let accentColor: Color
    let secondaryColor: Color
    let centerText: String
    let subtitle: String
    var centerFontSize: CGFloat = 34

    var body: some View {
        let clamped = min(1.0, max(0.02, progress))
        let arcFraction: Double = 240.0 / 360.0
        let activeEnd = arcFraction * clamped

        ZStack {
            Circle()
                .trim(from: 0, to: arcFraction)
                .stroke(
                    MacPulseTheme.gaugeTrack,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(150))

            Circle()
                .inset(by: lineWidth * 1.15)
                .trim(from: 0, to: arcFraction)
                .stroke(
                    MacPulseTheme.border.opacity(0.9),
                    style: StrokeStyle(lineWidth: 1.2, dash: [1.5, 5.5])
                )
                .rotationEffect(.degrees(150))

            Circle()
                .trim(from: 0, to: activeEnd)
                .stroke(
                    LinearGradient(
                        colors: [accentColor, secondaryColor],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(150))
                .shadow(color: accentColor.opacity(0.42), radius: 8, x: 0, y: 0)

            VStack(spacing: 2) {
                Text(centerText)
                    .font(.system(size: centerFontSize, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(MacPulseTheme.textPrimary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: max(8.5, centerFontSize * 0.28), weight: .bold))
                        .tracking(0.8)
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
            }
            .offset(y: size * 0.03)
        }
        .frame(width: size, height: size)
    }
}

struct MacPulseBrandMark: View {
    var size: CGFloat = 32

    var body: some View {
        let radius = size * 0.25
        let dialSize = size * 0.64
        let arcLine = max(1.6, size * 0.088)
        let pulseW = size * 0.38
        let pulseAmp = size * 0.17
        let pulseLine = max(1.1, size * 0.048)

        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.106, green: 0.129, blue: 0.188),
                            Color(red: 0.035, green: 0.043, blue: 0.071)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size, height: size)

            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.133, green: 0.827, blue: 0.933).opacity(0.28),
                            Color.clear
                        ],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: size * 0.78
                    )
                )
                .frame(width: size, height: size)

            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.545, green: 0.361, blue: 0.965).opacity(0.26),
                            Color.clear
                        ],
                        center: .bottomTrailing,
                        startRadius: 0,
                        endRadius: size * 0.76
                    )
                )
                .frame(width: size, height: size)

            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.36),
                            Color.white.opacity(0.10),
                            Color(red: 0.659, green: 0.333, blue: 0.969).opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(0.75, size * 0.025)
                )
                .frame(width: size, height: size)

            Circle()
                .trim(from: 0, to: 240.0 / 360.0)
                .stroke(
                    Color.white.opacity(0.14),
                    style: StrokeStyle(lineWidth: arcLine, lineCap: .round)
                )
                .rotationEffect(.degrees(150))
                .frame(width: dialSize, height: dialSize)
                .offset(y: size * 0.015)

            Circle()
                .trim(from: 0, to: (240.0 / 360.0) * 0.78)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.176, green: 0.831, blue: 0.749),
                            Color(red: 0.133, green: 0.827, blue: 0.933),
                            Color(red: 0.231, green: 0.510, blue: 0.965),
                            Color(red: 0.659, green: 0.333, blue: 0.969)
                        ]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(210)
                    ),
                    style: StrokeStyle(lineWidth: arcLine, lineCap: .round)
                )
                .rotationEffect(.degrees(150))
                .frame(width: dialSize, height: dialSize)
                .offset(y: size * 0.015)
                .shadow(color: Color(red: 0.133, green: 0.827, blue: 0.933).opacity(0.55), radius: max(1.5, size * 0.06))

            Path { path in
                let midY = size * 0.5
                let startX = (size - pulseW) * 0.5
                let pts: [(CGFloat, CGFloat)] = [
                    (0.00, 0.00),
                    (0.20, 0.00),
                    (0.29, 0.18),
                    (0.42, -0.76),
                    (0.55, 0.58),
                    (0.67, -0.34),
                    (0.76, 0.00),
                    (1.00, 0.00)
                ]
                for (idx, pt) in pts.enumerated() {
                    let point = CGPoint(x: startX + pulseW * pt.0, y: midY + pulseAmp * pt.1)
                    if idx == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
            }
            .stroke(
                LinearGradient(
                    colors: [
                        Color(red: 0.404, green: 0.910, blue: 0.976),
                        Color.white,
                        Color(red: 0.867, green: 0.839, blue: 0.996)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: pulseLine, lineCap: .round, lineJoin: .round)
            )
            .frame(width: size, height: size)
            .shadow(color: Color(red: 0.133, green: 0.827, blue: 0.933).opacity(0.75), radius: max(1.0, size * 0.045))
        }
        .shadow(color: Color.black.opacity(0.26), radius: max(2.5, size * 0.12), y: max(1, size * 0.05))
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
    var heroTint: Color? = nil

    func body(content: Content) -> some View {
        let surface = isPopoverSurface ? MacPulseTheme.popoverCard : MacPulseTheme.card
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(surface)
                    if let tint = heroTint {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [tint.opacity(0.14), tint.opacity(0.03), Color.clear],
                                    center: .topLeading,
                                    startRadius: 4,
                                    endRadius: 320
                                )
                            )
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(MacPulseTheme.specularBorderGradient, lineWidth: 0.85)
            )
            .shadow(
                color: MacPulseTheme.cardShadow,
                radius: isPopoverSurface ? 4 : (heroTint != nil ? 10 : 6),
                x: 0,
                y: isPopoverSurface ? 1 : (heroTint != nil ? 4 : 2)
            )
    }
}

extension View {
    func mpCard(padding: CGFloat = 12, cornerRadius: CGFloat = MacPulseTheme.Radius.card) -> some View {
        modifier(MPCardModifier(padding: padding, cornerRadius: cornerRadius, isPopoverSurface: false))
    }

    func mpHeroCard(tint: Color, padding: CGFloat = 16, cornerRadius: CGFloat = MacPulseTheme.Radius.card) -> some View {
        modifier(MPCardModifier(padding: padding, cornerRadius: cornerRadius, isPopoverSurface: false, heroTint: tint))
    }

    func mpPopoverCard(padding: CGFloat = 11, cornerRadius: CGFloat = MacPulseTheme.Radius.card) -> some View {
        modifier(MPCardModifier(padding: padding, cornerRadius: cornerRadius, isPopoverSurface: true))
    }
}

struct InlineSparkline: View {
    let points: [TelemetryPoint]
    let color: Color
    var width: CGFloat? = nil
    var height: CGFloat = 22

    var body: some View {
        Canvas { context, size in
            let padY: CGFloat = 3
            let plotH = max(4, size.height - padY * 2)
            let rightPad: CGFloat = 3
            let plotW = max(8, size.width - rightPad)

            guard points.count >= 2 else {
                var base = Path()
                base.move(to: CGPoint(x: 0, y: size.height / 2))
                base.addLine(to: CGPoint(x: plotW, y: size.height / 2))
                context.stroke(base, with: .color(color.opacity(0.35)), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                return
            }

            let values = Array(points.suffix(18)).map(\.value)
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let span = max(0.001, maxV - minV)

            let pts: [CGPoint] = values.enumerated().map { idx, val in
                let x = (CGFloat(idx) / CGFloat(max(1, values.count - 1))) * plotW
                let norm = (val - minV) / span
                let y = padY + plotH - CGFloat(norm) * plotH
                return CGPoint(x: x, y: y)
            }

            var linePath = Path()
            var areaPath = Path()
            linePath.move(to: pts[0])
            areaPath.move(to: CGPoint(x: pts[0].x, y: size.height))
            areaPath.addLine(to: pts[0])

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
                areaPath.addLine(to: CGPoint(x: last.x, y: size.height))
                areaPath.closeSubpath()
            }

            context.fill(
                areaPath,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.28), color.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: padY),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            context.stroke(
                linePath,
                with: .color(color),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )

            if let lastPt = pts.last {
                let halo = CGRect(x: lastPt.x - 3.6, y: lastPt.y - 3.6, width: 7.2, height: 7.2)
                context.fill(Path(ellipseIn: halo), with: .color(color.opacity(0.26)))
                let dot = CGRect(x: lastPt.x - 1.9, y: lastPt.y - 1.9, width: 3.8, height: 3.8)
                context.fill(Path(ellipseIn: dot), with: .color(color))
            }
        }
        .frame(maxWidth: width ?? .infinity, minHeight: height, maxHeight: height)
        .frame(width: width)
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

            Circle()
                .inset(by: lineWidth * 0.92)
                .stroke(
                    MacPulseTheme.border.opacity(0.85),
                    style: StrokeStyle(lineWidth: 1, dash: [1.5, 4.5])
                )

            if clampedSecondary > 0.005 {
                Circle()
                    .trim(from: primaryArc, to: clampedMain)
                    .stroke(
                        MacPulseTheme.warningStroke.opacity(0.75),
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
                    .shadow(color: accentColor.opacity(0.32), radius: 5, x: 0, y: 0)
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
                                Gradient(colors: [accentColor.opacity(0.28), accentColor.opacity(0.01)]),
                                startPoint: CGPoint(x: 0, y: topPad),
                                endPoint: CGPoint(x: 0, y: topPad + plotHeight)
                            )
                        )
                        context.stroke(
                            linePath,
                            with: .color(accentColor),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                        )

                        if let lastPt = pts.last {
                            let halo = CGRect(x: lastPt.x - 6, y: lastPt.y - 6, width: 12, height: 12)
                            context.fill(Path(ellipseIn: halo), with: .color(accentColor.opacity(0.26)))
                            let dot = CGRect(x: lastPt.x - 3.2, y: lastPt.y - 3.2, width: 6.4, height: 6.4)
                            context.fill(Path(ellipseIn: dot), with: .color(accentColor))
                            let core = CGRect(x: lastPt.x - 1.5, y: lastPt.y - 1.5, width: 3.0, height: 3.0)
                            context.fill(Path(ellipseIn: core), with: .color(.white.opacity(0.9)))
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
