import Foundation
import WidgetKit

final class WidgetSnapshotStore {
    let baseDirectory: URL
    let jsonURL: URL

    init(baseDirectory: URL? = nil) {
        if let custom = baseDirectory {
            self.baseDirectory = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("MacPulse", isDirectory: true)
        }
        self.jsonURL = self.baseDirectory.appendingPathComponent("widget_snapshot.json")
        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
    }

    func saveAndReload(_ payload: MacPulseWidgetPayload, reloadTimelines: Bool = true) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(payload) {
            try? data.write(to: jsonURL, options: .atomic)
        }
        if reloadTimelines && Bundle.main.bundleIdentifier != nil {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func loadPayload() -> MacPulseWidgetPayload? {
        guard let data = try? Data(contentsOf: jsonURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(MacPulseWidgetPayload.self, from: data)
    }
}
