import Foundation

enum TopicRadarDataError: LocalizedError {
    case missingSeed
    case unreadableSeed(String)
    case badResponse(String)
    case invalidRemoteManifest
    case invalidSeed(String)
    case unsupportedSchema(Int)

    var errorDescription: String? {
        switch self {
        case .missingSeed:
            return "找不到内置的 seed_bundle.json"
        case .unreadableSeed(let message):
            return "无法读取种子数据：\(message)"
        case .badResponse(let message):
            return "网络响应异常：\(message)"
        case .invalidRemoteManifest:
            return "远程 manifest 格式不正确"
        case .invalidSeed(let message):
            return "数据包格式不正确：\(message)"
        case .unsupportedSchema(let version):
            return "不支持的数据版本（schemaVersion \(version)）"
        }
    }
}

struct LoadedDataset {
    let bundle: SeedBundle
    let isRemote: Bool
    let warning: String?
}

enum SeedLoader {
    static func loadBundled() throws -> SeedBundle {
        guard let url = Bundle.main.url(forResource: "seed_bundle", withExtension: "json") else {
            throw TopicRadarDataError.missingSeed
        }
        do {
            let data = try Data(contentsOf: url)
            let bundle = try JSONDecoder.topicRadar().decode(SeedBundle.self, from: data)
            try validate(bundle)
            return bundle
        } catch let error as TopicRadarDataError {
            throw error
        } catch {
            throw TopicRadarDataError.unreadableSeed(error.localizedDescription)
        }
    }

    static func validate(_ bundle: SeedBundle) throws {
        guard bundle.schemaVersion == 1 else {
            throw TopicRadarDataError.unsupportedSchema(bundle.schemaVersion)
        }
        guard !bundle.snapshots.isEmpty else {
            throw TopicRadarDataError.invalidSeed("没有快照")
        }
        guard bundle.snapshots.allSatisfy({ !$0.items.isEmpty }) else {
            throw TopicRadarDataError.invalidSeed("存在空快照")
        }
        guard bundle.snapshots.contains(where: { ($0.items.first?.rank ?? 999) == 1 }) else {
            throw TopicRadarDataError.invalidSeed("快照缺少排名 1")
        }
    }
}

/// Future route: Windows collector → Cloudflare Pages.
///
/// Expected static layout:
///   <baseURL>/manifest.json
///   <baseURL>/v/<version>/seed_bundle.json
///
/// `manifest.json`:
///   { "schemaVersion": 1, "version": "...", "generatedAt": "...",
///     "dataAt": "...", "bundle": "v/.../seed_bundle.json" }
actor RemoteDataLoader {
    private let session: URLSession
    private let timeout: TimeInterval

    init(session: URLSession = .shared, timeout: TimeInterval = 20) {
        self.session = session
        self.timeout = timeout
    }

    func load(baseURL: URL) async throws -> SeedBundle {
        let manifestURL = baseURL.appendingPathComponent("manifest.json")

        var request = URLRequest(url: manifestURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = timeout
        let (manifestData, manifestResponse) = try await session.data(for: request)
        try Self.validateHTTP(manifestResponse, label: "manifest.json")

        let manifest: RemoteManifest
        do {
            manifest = try JSONDecoder.topicRadar().decode(RemoteManifest.self, from: manifestData)
        } catch {
            throw TopicRadarDataError.invalidRemoteManifest
        }
        guard manifest.schemaVersion == 1 else {
            throw TopicRadarDataError.unsupportedSchema(manifest.schemaVersion)
        }

        guard let bundleURL = URL(string: manifest.bundle, relativeTo: baseURL.appendingPathComponent(""))?.absoluteURL,
              bundleURL.host == baseURL.host,
              bundleURL.scheme == baseURL.scheme else {
            throw TopicRadarDataError.invalidRemoteManifest
        }

        var bundleRequest = URLRequest(url: bundleURL)
        bundleRequest.cachePolicy = .reloadIgnoringLocalCacheData
        bundleRequest.timeoutInterval = timeout
        let (bundleData, bundleResponse) = try await session.data(for: bundleRequest)
        try Self.validateHTTP(bundleResponse, label: "seed_bundle.json")

        let bundle: SeedBundle
        do {
            bundle = try JSONDecoder.topicRadar().decode(SeedBundle.self, from: bundleData)
            try SeedLoader.validate(bundle)
        } catch let error as TopicRadarDataError {
            throw error
        } catch {
            throw TopicRadarDataError.invalidSeed(error.localizedDescription)
        }
        return bundle
    }

    private static func validateHTTP(_ response: URLResponse, label: String) throws {
        guard let http = response as? HTTPURLResponse else {
            throw TopicRadarDataError.badResponse("\(label) 不是 HTTP 响应")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw TopicRadarDataError.badResponse("\(label) HTTP \(http.statusCode)")
        }
    }
}

enum DataService {
    static func load(route: AppRoute) async throws -> LoadedDataset {
        switch route {
        case .localSeed:
            let bundle = try await Task.detached(priority: .userInitiated) {
                try SeedLoader.loadBundled()
            }.value
            return LoadedDataset(bundle: bundle, isRemote: false, warning: nil)

        case .remote(let baseURL):
            do {
                let bundle = try await RemoteDataLoader().load(baseURL: baseURL)
                return LoadedDataset(bundle: bundle, isRemote: true, warning: nil)
            } catch {
                if let fallback = try? SeedLoader.loadBundled() {
                    let warning = "远程数据不可达，已回退到本地种子：\(error.localizedDescription)"
                    return LoadedDataset(bundle: fallback, isRemote: false, warning: warning)
                }
                throw error
            }
        }
    }
}
