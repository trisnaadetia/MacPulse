import Foundation

struct UpdateCheckerService {
    static let repoSlug = "trisnaadetia/MacPulse"

    static func compareVersions(_ a: String, _ b: String) -> ComparisonResult {
        func parts(_ raw: String) -> [Int] {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let stripped = trimmed.hasPrefix("v") || trimmed.hasPrefix("V")
                ? String(trimmed.dropFirst())
                : trimmed
            let core = stripped.split(separator: "-").first.map(String.init) ?? stripped
            return core.split(separator: ".").map { Int($0) ?? 0 }
        }

        let pa = parts(a)
        let pb = parts(b)
        let count = max(pa.count, pb.count)
        for idx in 0..<count {
            let va = idx < pa.count ? pa[idx] : 0
            let vb = idx < pb.count ? pb[idx] : 0
            if va < vb { return .orderedAscending }
            if va > vb { return .orderedDescending }
        }
        return .orderedSame
    }

    static func parseGitHubReleaseJSON(_ data: Data, currentVersion: String) -> UpdateCheckResult {
        let now = Date()
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String else {
            return UpdateCheckResult(
                checkedAt: now,
                currentVersion: currentVersion,
                latestVersion: nil,
                hasUpdate: false,
                releaseURL: "https://github.com/\(repoSlug)/releases",
                releaseNotes: nil,
                statusMessage: "Belum ada rilis resmi terpublikasi di GitHub."
            )
        }

        let cleanLatest = tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
        let htmlURL = (obj["html_url"] as? String) ?? "https://github.com/\(repoSlug)/releases"
        let notes = (obj["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cmp = compareVersions(currentVersion, cleanLatest)
        let hasUpdate = (cmp == .orderedAscending)

        let msg = hasUpdate
            ? "Pembaruan tersedia: v\(cleanLatest) (saat ini v\(currentVersion))."
            : "MacPulse sudah versi terbaru (v\(currentVersion))."

        return UpdateCheckResult(
            checkedAt: now,
            currentVersion: currentVersion,
            latestVersion: cleanLatest,
            hasUpdate: hasUpdate,
            releaseURL: htmlURL,
            releaseNotes: notes,
            statusMessage: msg
        )
    }

    static func checkLatestRelease(currentVersion: String, completion: @escaping (UpdateCheckResult) -> Void) {
        guard let url = URL(string: "https://api.github.com/repos/\(repoSlug)/releases/latest") else {
            DispatchQueue.main.async {
                completion(
                    UpdateCheckResult(
                        checkedAt: Date(),
                        currentVersion: currentVersion,
                        latestVersion: nil,
                        hasUpdate: false,
                        releaseURL: "https://github.com/\(repoSlug)/releases",
                        releaseNotes: nil,
                        statusMessage: "URL pemeriksaan rilis tidak valid."
                    )
                )
            }
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 8.0)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("MacPulse/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { data, response, error in
            let result: UpdateCheckResult
            if let error {
                result = UpdateCheckResult(
                    checkedAt: Date(),
                    currentVersion: currentVersion,
                    latestVersion: nil,
                    hasUpdate: false,
                    releaseURL: "https://github.com/\(repoSlug)/releases",
                    releaseNotes: nil,
                    statusMessage: "Tidak dapat menghubungi GitHub: \(error.localizedDescription)"
                )
            } else if let http = response as? HTTPURLResponse, http.statusCode == 404 {
                result = UpdateCheckResult(
                    checkedAt: Date(),
                    currentVersion: currentVersion,
                    latestVersion: nil,
                    hasUpdate: false,
                    releaseURL: "https://github.com/\(repoSlug)/releases",
                    releaseNotes: nil,
                    statusMessage: "Belum ada GitHub Release. Gunakan tag v5.0.0 untuk memicu rilis otomatis."
                )
            } else if let data {
                result = parseGitHubReleaseJSON(data, currentVersion: currentVersion)
            } else {
                result = UpdateCheckResult(
                    checkedAt: Date(),
                    currentVersion: currentVersion,
                    latestVersion: nil,
                    hasUpdate: false,
                    releaseURL: "https://github.com/\(repoSlug)/releases",
                    releaseNotes: nil,
                    statusMessage: "Respon kosong dari server GitHub."
                )
            }
            DispatchQueue.main.async {
                completion(result)
            }
        }.resume()
    }
}
