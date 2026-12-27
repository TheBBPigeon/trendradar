import Foundation

/// Where the app gets its data.
///
/// While developing we use the real Bilibili snapshots that were pulled from
/// GitHub and bundled as `seed_bundle.json`.
///
/// When the Windows collector + static host is ready, change `route` to
/// `.remote(baseURL: URL(string: "https://<project>.pages.dev")!)`.
enum AppRoute: Equatable {
    case localSeed
    case remote(baseURL: URL)
}

enum AppConfig {
    /// To be switched when the data host is ready. A launch environment
    /// variable is also supported for testing without editing source:
    /// `TOPICRADAR_REMOTE_BASE_URL=https://...` on the Scheme.
    static let route: AppRoute = {
        if let raw = ProcessInfo.processInfo.environment["TOPICRADAR_REMOTE_BASE_URL"],
           !raw.isEmpty,
           let url = URL(string: raw) {
            return .remote(baseURL: url)
        }
        return .localSeed
    }()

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
