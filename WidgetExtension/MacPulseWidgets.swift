import SwiftUI
import WidgetKit

private struct WidgetPayload: Codable {
    let updatedAt: Date
    let healthScore: Int
    let healthLabel: String
    let healthLevelRaw: String
    let ssdFreeText: String
    let ssdUsedPercent: Double
    let ramUsedPercent: Double
    let cpuPercent: Double
    let tempCelsius: Double?
    let batteryPercent: Int?
    let batteryCharging: Bool
    let isAwakeActive: Bool

    static let sample = WidgetPayload(
        updatedAt: Date(),
        healthScore: 86,
        healthLabel: "Sehat",
        healthLevelRaw: "healthy",
        ssdFreeText: "28.5G",
        ssdUsedPercent: 88.0,
        ramUsedPercent: 61.0,
        cpuPercent: 18.0,
        tempCelsius: 52.0,
        batteryPercent: 82,
        batteryCharging: true,
        isAwakeActive: false
    )

    static func loadFromDisk() -> WidgetPayload {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        let url = appSupport.appendingPathComponent("MacPulse/widget_snapshot.json")
        guard let data = try? Data(contentsOf: url) else {
            return .sample
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(WidgetPayload.self, from: data)) ?? .sample
    }
}

private struct MacPulseWidgetEntry: TimelineEntry {
    let date: Date
    let payload: WidgetPayload
}

private struct MacPulseTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> MacPulseWidgetEntry {
        MacPulseWidgetEntry(date: Date(), payload: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (MacPulseWidgetEntry) -> Void) {
        completion(MacPulseWidgetEntry(date: Date(), payload: .loadFromDisk()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MacPulseWidgetEntry>) -> Void) {
        let entry = MacPulseWidgetEntry(date: Date(), payload: .loadFromDisk())
        let nextRefresh = Date().addingTimeInterval(5 * 60)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

private struct WidgetArcGauge: View {
    let progress: Double
    let score: Int
    let accent: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 240.0 / 360.0)
                .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round))
                .rotationEffect(.degrees(150))

            Circle()
                .trim(from: 0, to: max(0.03, min(1.0, progress)) * (240.0 / 360.0))
                .stroke(
                    LinearGradient(
                        colors: [Color(red: 0.13, green: 0.83, blue: 0.93), accent],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    ),
                    style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round)
                )
                .rotationEffect(.degrees(150))

            VStack(spacing: 0) {
                Text("\(score)")
                    .font(.system(size: size * 0.30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(.white)
                Text("SKOR")
                    .font(.system(size: max(7, size * 0.11), weight: .bold))
                    .foregroundColor(Color.white.opacity(0.60))
            }
            .offset(y: size * 0.04)
        }
        .frame(width: size, height: size)
    }
}

private struct MacPulseWidgetView: View {
    let entry: MacPulseWidgetEntry
    @Environment(\.widgetFamily) private var family

    private var accentColor: Color {
        switch entry.payload.healthLevelRaw {
        case "critical": return Color(red: 1.0, green: 0.32, blue: 0.38)
        case "warning": return Color(red: 1.0, green: 0.72, blue: 0.22)
        default: return Color(red: 0.22, green: 0.88, blue: 0.68)
        }
    }

    var body: some View {
        Group {
            if family == .systemSmall {
                smallLayout
            } else {
                mediumLayout
            }
        }
        .widgetURL(URL(string: "macpulse://overview"))
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.043, green: 0.059, blue: 0.102),
                        Color(red: 0.078, green: 0.106, blue: 0.176)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [accentColor.opacity(0.18), .clear],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 140
                )
            }
        }
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("MacPulse")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                if let temp = entry.payload.tempCelsius {
                    Text(String(format: "%.0f°", temp))
                        .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                        .foregroundColor(Color(red: 0.40, green: 0.91, blue: 0.98))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                }
            }

            HStack {
                Spacer(minLength: 0)
                WidgetArcGauge(
                    progress: Double(entry.payload.healthScore) / 100.0,
                    score: entry.payload.healthScore,
                    accent: accentColor,
                    size: 68
                )
                Spacer(minLength: 0)
            }

            HStack(spacing: 6) {
                miniPill(label: "SSD", value: entry.payload.ssdFreeText)
                miniPill(label: "RAM", value: String(format: "%.0f%%", entry.payload.ramUsedPercent))
            }
        }
        .padding(12)
    }

    private var mediumLayout: some View {
        HStack(spacing: 14) {
            VStack(spacing: 5) {
                WidgetArcGauge(
                    progress: Double(entry.payload.healthScore) / 100.0,
                    score: entry.payload.healthScore,
                    accent: accentColor,
                    size: 78
                )
                Text(entry.payload.healthLabel)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(accentColor)
                    .lineLimit(1)
            }
            .frame(width: 98)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("MacPulse")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    if entry.payload.isAwakeActive {
                        Text("AWAKE")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(Color(red: 0.40, green: 0.91, blue: 0.98))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }
                    Spacer()
                    Text(entry.payload.updatedAt.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundColor(Color.white.opacity(0.55))
                }

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)],
                    spacing: 7
                ) {
                    mediumTile(title: "SSD Bebas", value: entry.payload.ssdFreeText, accent: Color(red: 0.35, green: 0.78, blue: 1.0))
                    mediumTile(title: "RAM Terpakai", value: String(format: "%.0f%%", entry.payload.ramUsedPercent), accent: Color(red: 0.22, green: 0.88, blue: 0.68))
                    mediumTile(
                        title: "CPU · Suhu",
                        value: entry.payload.tempCelsius.map { String(format: "%.0f%% · %.0f°", entry.payload.cpuPercent, $0) }
                            ?? String(format: "%.0f%%", entry.payload.cpuPercent),
                        accent: Color(red: 0.72, green: 0.56, blue: 1.0)
                    )
                    mediumTile(
                        title: entry.payload.batteryCharging ? "Baterai (Cas)" : "Baterai",
                        value: entry.payload.batteryPercent.map { "\($0)%" } ?? "AC",
                        accent: Color(red: 1.0, green: 0.76, blue: 0.28)
                    )
                }
            }
        }
        .padding(14)
    }

    private func miniPill(label: String, value: String) -> some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: 7.5, weight: .bold))
                .foregroundColor(Color.white.opacity(0.55))
            Text(value)
                .font(.system(size: 10.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(0.08)))
    }

    private func mediumTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(Color.white.opacity(0.60))
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(accent)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.08)))
    }
}

struct MacPulseHealthWidget: Widget {
    let kind = "com.bitcorp.MacPulse.HealthWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MacPulseTimelineProvider()) { entry in
            MacPulseWidgetView(entry: entry)
        }
        .configurationDisplayName("MacPulse Kesehatan Mac")
        .description("Pantau skor kesehatan, SSD bebas, RAM, CPU, suhu, dan baterai langsung di desktop.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct MacPulseWidgetBundle: WidgetBundle {
    var body: some Widget {
        MacPulseHealthWidget()
    }
}
