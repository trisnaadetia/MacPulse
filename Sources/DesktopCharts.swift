import SwiftUI

struct MultiSeriesLiveChart: View {
    let title: String
    let primaryPoints: [TelemetryPoint]
    let primaryLabel: String
    let primaryColor: Color
    var secondaryPoints: [TelemetryPoint] = []
    var secondaryLabel: String = ""
    var secondaryColor: Color = MacPulseTheme.secondarySeries
    var fixedMinY: Double? = 0
    var fixedMaxY: Double? = nil
    var valueFormatter: (Double) -> String
    var chartHeight: CGFloat = 148

    var body: some View {
        let allValues = primaryPoints.map(\.value) + secondaryPoints.map(\.value)
        let rawMin = fixedMinY ?? (allValues.min() ?? 0.0)
        let rawMax = fixedMaxY ?? max(1.0, (allValues.max() ?? 1.0) * 1.15)
        let minY = rawMin
        let maxY = max(minY + 1.0, rawMax)
        let midY = (minY + maxY) / 2.0
        let spanY = max(0.001, maxY - minY)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Spacer(minLength: 4)
                legendTag(
                    label: primaryLabel,
                    value: primaryPoints.last.map { valueFormatter($0.value) } ?? "-",
                    color: primaryColor
                )
                if !secondaryLabel.isEmpty {
                    legendTag(
                        label: secondaryLabel,
                        value: secondaryPoints.last.map { valueFormatter($0.value) } ?? "-",
                        color: secondaryColor
                    )
                }
            }

            if primaryPoints.count < 2 {
                VStack(spacing: 4) {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundColor(MacPulseTheme.textSecondary)
                    Text("Mengumpulkan sampel real-time...")
                        .font(.caption)
                        .foregroundColor(MacPulseTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: chartHeight)
            } else {
                Canvas { context, size in
                    let rightPad: CGFloat = 52
                    let plotW = max(20, size.width - rightPad)
                    let topPad: CGFloat = 8
                    let bottomPad: CGFloat = 6
                    let plotH = max(20, size.height - topPad - bottomPad)

                    func yPos(for v: Double) -> CGFloat {
                        let clamped = min(maxY, max(minY, v))
                        let norm = (clamped - minY) / spanY
                        return topPad + plotH - (CGFloat(norm) * plotH)
                    }

                    for val in [maxY, midY, minY] {
                        let gy = yPos(for: val)
                        var gridPath = Path()
                        gridPath.move(to: CGPoint(x: 0, y: gy))
                        gridPath.addLine(to: CGPoint(x: plotW, y: gy))
                        context.stroke(
                            gridPath,
                            with: .color(MacPulseTheme.border),
                            style: StrokeStyle(lineWidth: 0.75, dash: [2, 3])
                        )
                        let lbl = Text(valueFormatter(val))
                            .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textSecondary)
                        context.draw(lbl, at: CGPoint(x: plotW + 6, y: gy), anchor: .leading)
                    }

                    func drawSeries(_ ptsData: [TelemetryPoint], color: Color, lineWidth: CGFloat, fillArea: Bool) {
                        guard ptsData.count >= 2 else { return }
                        let pts: [CGPoint] = ptsData.enumerated().map { idx, item in
                            let x = (CGFloat(idx) / CGFloat(ptsData.count - 1)) * plotW
                            return CGPoint(x: x, y: yPos(for: item.value))
                        }

                        var linePath = Path()
                        var areaPath = Path()
                        linePath.move(to: pts[0])
                        areaPath.move(to: CGPoint(x: pts[0].x, y: topPad + plotH))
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
                            areaPath.addLine(to: CGPoint(x: last.x, y: topPad + plotH))
                            areaPath.closeSubpath()
                        }

                        if fillArea {
                            context.fill(
                                areaPath,
                                with: .linearGradient(
                                    Gradient(colors: [color.opacity(0.24), color.opacity(0.01)]),
                                    startPoint: CGPoint(x: 0, y: topPad),
                                    endPoint: CGPoint(x: 0, y: topPad + plotH)
                                )
                            )
                        }
                        context.stroke(
                            linePath,
                            with: .color(color),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                        )
                        if let lastPt = pts.last {
                            let halo = CGRect(x: lastPt.x - 5.5, y: lastPt.y - 5.5, width: 11, height: 11)
                            context.fill(Path(ellipseIn: halo), with: .color(color.opacity(0.26)))
                            let dot = CGRect(x: lastPt.x - 2.8, y: lastPt.y - 2.8, width: 5.6, height: 5.6)
                            context.fill(Path(ellipseIn: dot), with: .color(color))
                            let core = CGRect(x: lastPt.x - 1.3, y: lastPt.y - 1.3, width: 2.6, height: 2.6)
                            context.fill(Path(ellipseIn: core), with: .color(.white.opacity(0.9)))
                        }
                    }

                    drawSeries(primaryPoints, color: primaryColor, lineWidth: 2.0, fillArea: true)
                    if !secondaryPoints.isEmpty {
                        drawSeries(secondaryPoints, color: secondaryColor, lineWidth: 1.6, fillArea: false)
                    }
                }
                .frame(height: chartHeight)
            }
        }
        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func legendTag(label: String, value: String, color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 6.5, height: 6.5)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
            Text(value)
                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }
}
