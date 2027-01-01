import Foundation

/// OTA 升级接口：从 GitHub Releases 检查新版 IPA
@MainActor
final class UpdateChecker: ObservableObject {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String, notes: String, downloadURL: URL)
        case failed(String)
    }

    @Published var state: State = .idle

    private let latestReleaseURL = URL(string: "https://api.github.com/repos/wypxhcxy/bellset-timer/releases/latest")!
    private let lastCheckKey = "bellset.lastUpdateCheck"

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var currentBuild: Int {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0") ?? 0
    }

    var updateAvailable: (version: String, downloadURL: URL)? {
        if case let .available(version, _, url) = state {
            return (version, url)
        }
        return nil
    }

    /// 打开 App 时自动检查（每天最多一次，失败不打扰）
    func autoCheckIfNeeded() {
        let last = UserDefaults.standard.double(forKey: lastCheckKey)
        if Date().timeIntervalSince1970 - last < 86400 { return }
        Task { await check(manual: false) }
    }

    func check(manual: Bool) async {
        if case .checking = state { return }
        state = .checking
        do {
            var request = URLRequest(url: latestReleaseURL)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("BellSet-iOS", forHTTPHeaderField: "User-Agent")
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let release = try JSONDecoder().decode(Release.self, from: data)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastCheckKey)

            let remoteBuild = Self.buildNumber(fromTag: release.tagName)
            let ipaAsset = release.assets.first { $0.name.hasSuffix(".ipa") }
            if remoteBuild > currentBuild, let asset = ipaAsset,
               let url = URL(string: asset.browserDownloadURL) {
                let version = release.name ?? release.tagName
                state = .available(version: version, notes: release.body ?? "", downloadURL: url)
            } else {
                state = .upToDate
            }
        } catch {
            state = manual ? .failed("检查失败，网络可能不通，稍后再试。") : .idle
        }
    }

    /// tag 形如 v1.1-4，取最后的数字作为构建号
    static func buildNumber(fromTag tag: String) -> Int {
        guard let last = tag.split(separator: "-").last else { return 0 }
        return Int(last) ?? 0
    }

    private struct Release: Decodable {
        var tagName: String
        var name: String?
        var body: String?
        var assets: [Asset]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case name, body, assets
        }
    }

    private struct Asset: Decodable {
        var name: String
        var browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }
}
