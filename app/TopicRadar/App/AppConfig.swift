import Foundation

/// Where the app gets its data.
///
/// The app loads the verified static package from the TopicRadar data
/// endpoint by default. The bundled seed of real Bilibili snapshots remains
/// available both as an offline fallback and for deterministic UI tests.
enum AppRoute: Equatable {
    case localSeed
    case remote(baseURL: URL)
}

enum AppConfig {
    static let defaultRemoteBaseURL = URL(string: "https://tjutrendradar.space")!

    /// Launch environment overrides:
    /// - `TOPICRADAR_FORCE_LOCAL_SEED=1` forces the bundled offline seed.
    /// - `TOPICRADAR_REMOTE_BASE_URL=https://...` points at a fixture or staging host.
    static let route: AppRoute = resolve(environment: ProcessInfo.processInfo.environment)

    static func resolve(environment: [String: String]) -> AppRoute {
        if environment["TOPICRADAR_FORCE_LOCAL_SEED"] == "1" {
            return .localSeed
        }
        if let raw = environment["TOPICRADAR_REMOTE_BASE_URL"],
           !raw.isEmpty,
           let url = URL(string: raw) {
            return .remote(baseURL: url)
        }
        return .remote(baseURL: defaultRemoteBaseURL)
    }

    static let defaultDomainTerms = ["AI", "学习", "大学生"]

    static var routeLabel: String {
        switch route {
        case .localSeed:
            return "本地种子"
        case .remote:
            return "远程静态包"
        }
    }
}
