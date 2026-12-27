import Foundation

enum TopicRadarDataError: LocalizedError {
    case missingSeed
    case unreadableSeed(String)
    case badResponse(String)
    case httpStatus(String, Int)
    case invalidRemoteManifest
    case invalidSeed(String)
    case unsupportedSchema(Int)
    case insecureRemoteURL
    case untrustedRemoteURL
    case responseTooLarge(String, Int)
    case bundleIntegrityMismatch

    var errorDescription: String? {
        switch self {
        case .missingSeed:
            return "找不到内置的 seed_bundle.json"
        case .unreadableSeed(let message):
            return "无法读取种子数据：\(message)"
        case .badResponse(let message):
            return "网络响应异常：\(message)"
        case .httpStatus(let label, let status):
            return "\(label) HTTP \(status)"
        case .invalidRemoteManifest:
            return "远程 manifest 格式不正确"
        case .invalidSeed(let message):
            return "数据包格式不正确：\(message)"
        case .unsupportedSchema(let version):
            return "不支持的数据版本（schemaVersion \(version)）"
        case .insecureRemoteURL:
            return "远程地址必须使用 HTTPS；HTTP 只允许本机回环测试地址"
        case .untrustedRemoteURL:
            return "远程请求跳出了允许的数据源范围"
        case .responseTooLarge(let label, let limit):
            return "\(label) 超过大小限制（\(limit) 字节）"
        case .bundleIntegrityMismatch:
            return "数据包大小或 SHA-256 校验失败"
        }
    }
}

struct LoadedDataset {
    let bundle: SeedBundle
    let isRemote: Bool
    let warning: String?
}

enum SeedLoader {
    static let maxSnapshots = 64
    static let maxItemsPerSnapshot = 1_000
    static let maxTagsPerItem = 64
    static let maxHotwords = 256
    static let maxIntervalMinutes = 7 * 24 * 60
    static let maxMetricValue = 1_000_000_000_000
    static let maxDurationSeconds = 7 * 24 * 60 * 60

    private static let earliestDate = Date(timeIntervalSince1970: 946_684_800)   // 2000-01-01
    private static let latestDate = Date(timeIntervalSince1970: 4_102_444_800) // 2100-01-01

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
        guard !bundle.rulesVersion.isEmpty, bundle.rulesVersion.count <= 64 else {
            throw invalid("rulesVersion 为空或过长")
        }
        guard (1...maxIntervalMinutes).contains(bundle.intervalMinutes) else {
            throw invalid("intervalMinutes 超出有效范围")
        }
        guard isValidDate(bundle.generatedAt) else {
            throw invalid("generatedAt 超出有效范围")
        }
        try validate(source: bundle.source)

        guard (1...maxSnapshots).contains(bundle.snapshots.count) else {
            throw invalid("快照数量超出有效范围")
        }

        var snapshotIDs = Set<String>()
        for snapshot in bundle.snapshots {
            guard isValidToken(snapshot.snapshotID, maxLength: 128),
                  snapshotIDs.insert(snapshot.snapshotID).inserted else {
                throw invalid("snapshotID 为空、过长或重复")
            }
            guard isValidDate(snapshot.capturedAt) else {
                throw invalid("capturedAt 超出有效范围")
            }
            guard (1...maxItemsPerSnapshot).contains(snapshot.items.count) else {
                throw invalid("单份快照的条目数量超出有效范围")
            }

            var bvids = Set<String>()
            var ranks = Set<Int>()
            for item in snapshot.items {
                guard isValidToken(item.bvid, maxLength: 64),
                      bvids.insert(item.bvid).inserted else {
                    throw invalid("bvid 为空、过长或在同一快照内重复")
                }
                guard (1...snapshot.items.count).contains(item.rank),
                      ranks.insert(item.rank).inserted else {
                    throw invalid("排名必须唯一且落在 1...条目数 内")
                }
                guard !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      item.title.count <= 512 else {
                    throw invalid("标题为空或过长")
                }
                guard item.author.count <= 128, item.category.count <= 64, item.subcategory.count <= 64 else {
                    throw invalid("作者或分区文本过长")
                }
                guard RadarURLPolicy.videoURL(item.url) != nil else {
                    throw invalid("视频链接不是允许的 B 站 HTTPS 地址")
                }
                guard item.coverURL.isEmpty || RadarURLPolicy.coverURL(item.coverURL) != nil else {
                    throw invalid("封面链接不是允许的 HTTPS 地址")
                }
                guard item.tags.count <= maxTagsPerItem,
                      item.tags.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 64 }) else {
                    throw invalid("标签数量或长度超出有效范围")
                }
                guard (0...maxDurationSeconds).contains(item.durationSeconds) else {
                    throw invalid("时长超出有效范围")
                }
                if let publishedAt = item.publishedAt, !isValidDate(publishedAt) {
                    throw invalid("publishedAt 超出有效范围")
                }
                let metrics = [
                    item.stats.views, item.stats.likes, item.stats.coins, item.stats.favorites,
                    item.stats.shares, item.stats.replies, item.stats.danmakus,
                ]
                guard metrics.allSatisfy({ (0...maxMetricValue).contains($0) }) else {
                    throw invalid("互动数据为负或过大")
                }
            }
        }

        guard bundle.hotwords.count <= maxHotwords else {
            throw invalid("热搜词数量超出有效范围")
        }
        var hotwordRanks = Set<Int>()
        for hotword in bundle.hotwords {
            guard !hotword.keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  hotword.keyword.count <= 128 else {
                throw invalid("热搜词为空或过长")
            }
            guard hotword.rank >= 1, hotword.rank <= bundle.hotwords.count,
                  hotwordRanks.insert(hotword.rank).inserted else {
                throw invalid("热搜词排名无效或重复")
            }
            guard hotword.heatScore.isFinite, hotword.heatScore >= 0, hotword.heatScore <= Double(maxMetricValue),
                  isValidDate(hotword.capturedAt) else {
                throw invalid("热搜词热度或时间无效")
            }
        }
    }

    private static func validate(source: SeedSource) throws {
        guard !source.name.isEmpty, source.name.count <= 128,
              !source.license.isEmpty, source.license.count <= 256,
              source.note.count <= 1_000,
              source.repository.count <= 2_048,
              RadarURLPolicy.repositoryURL(source.repository) != nil else {
            throw invalid("source 字段无效")
        }
    }

    private static func isValidToken(_ value: String, maxLength: Int) -> Bool {
        guard !value.isEmpty, value.count <= maxLength,
              value == value.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return false
        }
        return !value.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }

    private static func isValidDate(_ date: Date) -> Bool {
        (earliestDate...latestDate).contains(date)
    }

    private static func invalid(_ reason: String) -> TopicRadarDataError {
        .invalidSeed(reason)
    }
}

/// Future route: Windows collector → static hosting.
///
/// `manifest.json` (schema 2):
///   { "schemaVersion": 2, "version": "<sha256>", "generatedAt": "...",
///     "dataAt": "...", "bundle": "v/<sha256>/seed_bundle.json",
///     "bundleSHA256": "<sha256>", "bundleBytes": 3291727 }
actor RemoteDataLoader {
    static let maxManifestBytes = 256 * 1024
    static let maxBundleBytes = 16 * 1024 * 1024
    static let defaultFetchAttempts = 3

    private let configuration: URLSessionConfiguration
    private let timeout: TimeInterval
    private let maxFetchAttempts: Int
    private let retryDelay: TimeInterval

    init(
        configuration: URLSessionConfiguration = .ephemeral,
        timeout: TimeInterval = 20,
        maxFetchAttempts: Int = RemoteDataLoader.defaultFetchAttempts,
        retryDelay: TimeInterval = 0.35
    ) {
        self.configuration = configuration
        self.timeout = timeout
        self.maxFetchAttempts = max(1, maxFetchAttempts)
        self.retryDelay = max(0, retryDelay)
    }

    func load(baseURL: URL) async throws -> SeedBundle {
        guard let scope = RemoteURLScope(baseURL: baseURL) else {
            throw TopicRadarDataError.insecureRemoteURL
        }

        let manifestURL = baseURL.appendingPathComponent("manifest.json")
        let manifestData = try await fetch(
            manifestURL,
            scope: scope,
            label: "manifest.json",
            limit: Self.maxManifestBytes
        )

        let manifest: RemoteManifest
        do {
            manifest = try JSONDecoder.topicRadar().decode(RemoteManifest.self, from: manifestData)
        } catch {
            throw TopicRadarDataError.invalidRemoteManifest
        }
        guard manifest.schemaVersion == 2 else {
            throw TopicRadarDataError.unsupportedSchema(manifest.schemaVersion)
        }

        let checksum = manifest.bundleSHA256.lowercased()
        let expectedBundlePath = "v/\(checksum)/seed_bundle.json"
        guard manifest.bundleSHA256 == checksum,
              checksum.count == 64,
              checksum.allSatisfy({ $0.isHexDigit }),
              manifest.version == checksum,
              (1...Self.maxBundleBytes).contains(manifest.bundleBytes),
              manifest.bundle == expectedBundlePath else {
            throw TopicRadarDataError.invalidRemoteManifest
        }

        let bundleURL = baseURL
            .appendingPathComponent("v", isDirectory: true)
            .appendingPathComponent(checksum, isDirectory: true)
            .appendingPathComponent("seed_bundle.json")
        guard scope.contains(bundleURL) else {
            throw TopicRadarDataError.invalidRemoteManifest
        }

        let bundleData = try await fetch(
            bundleURL,
            scope: scope,
            label: "seed_bundle.json",
            limit: Self.maxBundleBytes
        )
        guard bundleData.count == manifest.bundleBytes,
              RemoteIntegrity.sha256Hex(bundleData) == checksum else {
            throw TopicRadarDataError.bundleIntegrityMismatch
        }

        let bundle: SeedBundle
        do {
            bundle = try JSONDecoder.topicRadar().decode(SeedBundle.self, from: bundleData)
            try SeedLoader.validate(bundle)
        } catch let error as TopicRadarDataError {
            throw error
        } catch {
            throw TopicRadarDataError.invalidSeed(error.localizedDescription)
        }

        guard let latest = bundle.snapshots.max(by: { $0.capturedAt < $1.capturedAt }),
              latest.capturedAt == manifest.dataAt else {
            throw TopicRadarDataError.invalidRemoteManifest
        }
        return bundle
    }

    private func fetch(
        _ url: URL,
        scope: RemoteURLScope,
        label: String,
        limit: Int
    ) async throws -> Data {
        var attempt = 0
        while true {
            attempt += 1
            do {
                let client = BoundedHTTPClient(
                    scope: scope,
                    limit: limit,
                    label: label,
                    configuration: configuration,
                    timeout: timeout
                )
                let (data, response) = try await client.fetch(url)
                try Self.validateHTTP(response, label: label)
                return data
            } catch {
                guard attempt < maxFetchAttempts,
                      !Task.isCancelled,
                      Self.isTransient(error) else {
                    throw error
                }
                let delay = retryDelay * Double(attempt)
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }
    }

    /// Retries only failures that can reasonably recover without changing the
    /// request: fast connection/DNS errors and transient HTTP statuses. Schema,
    /// integrity, size, redirect and timeout failures still go straight back
    /// to the caller so a broken package or stalled host cannot extend the
    /// fallback wait.
    static func isTransient(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost,
                 .networkConnectionLost, .notConnectedToInternet,
                 .resourceUnavailable, .secureConnectionFailed,
                 .internationalRoamingOff, .callIsActive, .dataNotAllowed:
                return true
            default:
                return false
            }
        }
        if let dataError = error as? TopicRadarDataError,
           case .httpStatus(_, let status) = dataError {
            return status == 408 || status == 429 || (500..<600).contains(status)
        }
        return false
    }

    private static func validateHTTP(_ response: URLResponse, label: String) throws {
        guard let http = response as? HTTPURLResponse else {
            throw TopicRadarDataError.badResponse("\(label) 不是 HTTP 响应")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw TopicRadarDataError.httpStatus(label, http.statusCode)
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
