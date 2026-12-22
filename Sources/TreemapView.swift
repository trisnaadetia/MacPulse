import SwiftUI

struct TreemapTile: Identifiable, Equatable {
    var id: String { entry.path }
    let entry: ExplorerEntry
    let rect: CGRect
    let toneIndex: Int
}

struct StorageTreemapView: View {
    let entries: [ExplorerEntry]
    let selectedEntry: ExplorerEntry?
    let onSelectEntry: (ExplorerEntry) -> Void
    let onOpenFolder: (ExplorerEntry) -> Void
    let onRevealInFinder: (ExplorerEntry) -> Void
    let onRequestTrash: (ExplorerEntry) -> Void

    static func layoutTiles(entries: [ExplorerEntry], in size: CGSize) -> [TreemapTile] {
        guard size.width > 4, size.height > 4 else { return [] }
        let usable = Array(entries.filter { $0.sizeBytes > 0 }.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(24))
        guard !usable.isEmpty else { return [] }

        var output: [TreemapTile] = []

        func split(_ slice: [(offset: Int, entry: ExplorerEntry)], rect: CGRect) {
            guard !slice.isEmpty, rect.width > 1, rect.height > 1 else { return }
            if slice.count == 1 {
                let item = slice[0]
                output.append(TreemapTile(entry: item.entry, rect: rect, toneIndex: item.offset % 5))
                return
            }

            let totalBytes = slice.reduce(0.0) { $0 + Double(max(1, $1.entry.sizeBytes)) }
            guard totalBytes > 0 else { return }

            let halfTarget = totalBytes * 0.5
            var acc: Double = 0
            var splitIdx = 1
            for i in 0..<(slice.count - 1) {
                acc += Double(max(1, slice[i].entry.sizeBytes))
                splitIdx = i + 1
                if acc >= halfTarget { break }
            }

            let leftSlice = Array(slice[0..<splitIdx])
            let rightSlice = Array(slice[splitIdx..<slice.count])
            let ratio = min(0.95, max(0.05, acc / totalBytes))

            if rect.width >= rect.height {
                let leftW = rect.width * CGFloat(ratio)
                let leftRect = CGRect(x: rect.minX, y: rect.minY, width: leftW, height: rect.height)
                let rightRect = CGRect(x: rect.minX + leftW, y: rect.minY, width: max(0, rect.width - leftW), height: rect.height)
                split(leftSlice, rect: leftRect)
                split(rightSlice, rect: rightRect)
            } else {
                let topH = rect.height * CGFloat(ratio)
                let topRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: topH)
                let bottomRect = CGRect(x: rect.minX, y: rect.minY + topH, width: rect.width, height: max(0, rect.height - topH))
                split(leftSlice, rect: topRect)
                split(rightSlice, rect: bottomRect)
            }
        }

        let indexed = usable.enumerated().map { (offset: $0.offset, entry: $0.element) }
        split(indexed, rect: CGRect(origin: .zero, size: size))
        return output
    }

    var body: some View {
        let activeEntry = selectedEntry ?? entries.first

        VStack(spacing: 10) {
            GeometryReader { geo in
                let tiles = Self.layoutTiles(entries: entries, in: geo.size)
                ZStack(alignment: .topLeading) {
                    ForEach(tiles) { tile in
                        tileView(tile: tile, isSelected: activeEntry?.path == tile.entry.path)
                    }
                }
            }
            .frame(minHeight: 330, maxHeight: .infinity)
            .mpCard(padding: 8, cornerRadius: MacPulseTheme.Radius.card)

            if let active = activeEntry {
                HStack(spacing: 10) {
                    Image(systemName: active.isDirectory ? "folder.fill" : "doc.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(active.isDirectory ? MacPulseTheme.accentStroke : MacPulseTheme.neutralSlate)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(active.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                            .lineLimit(1)
                        Text(active.path)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(MacPulseTheme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(ByteFormatting.format(active.sizeBytes))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(MacPulseTheme.textPrimary)

                    if active.isDirectory {
                        Button("Masuk") {
                            onOpenFolder(active)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(MacPulseTheme.accentSolidFill)
                        .controlSize(.small)
                    }

                    Button("Finder") {
                        onRevealInFinder(active)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    if active.canMoveToTrash {
                        Button {
                            onRequestTrash(active)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(MacPulseTheme.critical)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityLabel("Pindahkan \(active.name) ke Trash")
                    }
                }
                .mpCard(padding: 10, cornerRadius: MacPulseTheme.Radius.card)
            }
        }
    }

    private func tileView(tile: TreemapTile, isSelected: Bool) -> some View {
        let insetRect = tile.rect.insetBy(dx: 1.5, dy: 1.5)
        let w = max(4, insetRect.width)
        let h = max(4, insetRect.height)
        let showTitle = w >= 68 && h >= 34
        let showSize = w >= 68 && h >= 52
        let style = tileStyle(toneIndex: tile.toneIndex)

        return Button {
            onSelectEntry(tile.entry)
            if tile.entry.isDirectory {
                onOpenFolder(tile.entry)
            } else {
                onRevealInFinder(tile.entry)
            }
        } label: {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(style.fill)
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .strokeBorder(
                        isSelected ? MacPulseTheme.accent : style.border,
                        lineWidth: isSelected ? 1.5 : 0.8
                    )

                if showTitle {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: tile.entry.isDirectory ? "folder.fill" : "doc.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(style.iconColor)
                            Text(tile.entry.name)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                                .lineLimit(1)
                        }
                        if showSize {
                            Text(ByteFormatting.format(tile.entry.sizeBytes))
                                .font(.system(size: 10.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundColor(MacPulseTheme.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .padding(7)
                }
            }
            .frame(width: w, height: h)
        }
        .buttonStyle(.plain)
        .position(x: insetRect.midX, y: insetRect.midY)
        .help("\(tile.entry.name) (\(ByteFormatting.format(tile.entry.sizeBytes)))")
        .accessibilityLabel("\(tile.entry.name), \(ByteFormatting.format(tile.entry.sizeBytes))")
    }

    private func tileStyle(toneIndex: Int) -> (fill: Color, border: Color, iconColor: Color) {
        switch toneIndex {
        case 0:
            return (MacPulseTheme.accentSoftFill, MacPulseTheme.accent.opacity(0.28), MacPulseTheme.accentOnSoft)
        case 1:
            return (MacPulseTheme.healthySoftFill, MacPulseTheme.healthy.opacity(0.28), MacPulseTheme.healthy)
        case 2:
            return (MacPulseTheme.warningSoftFill, MacPulseTheme.warning.opacity(0.28), MacPulseTheme.warningOnSoft)
        case 3:
            return (MacPulseTheme.controlFill, MacPulseTheme.border, MacPulseTheme.textSecondary)
        default:
            return (MacPulseTheme.card, MacPulseTheme.border, MacPulseTheme.accentStroke)
        }
    }
}
