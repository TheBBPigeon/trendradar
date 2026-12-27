import Foundation

// MARK: - Seed bundle (offline dev data, same shape as a future remote bundle)

struct SeedBundle: Decodable {
    let schemaVersion: Int
    let rulesVersion: String
    let generatedAt: Date
    let intervalMinutes: Int
    let source: SeedSource
    let snapshots: [Snapshot]
    let hotwords: [Hotword]
}

struct SeedSource: Decodable, Hashable {
    let name: String
    let repository: String
    let license: String
    let note: String
}

struct Snapshot: Decodable, Identifiable, Hashable {
    let snapshotID: String
    let capturedAt: Date
    let items: [VideoItem]

    var id: String { snapshotID }
}

struct VideoItem: Codable, Hashable, Identifiable {
    let bvid: String
    let rank: Int
    let title: String
    let author: String
    let category: String
    let subcategory: String
    let url: String
    let coverURL: String
    let durationSeconds: Int
    let publishedAt: Date?
    let tags: [String]
    let stats: VideoStats

    var id: String { bvid }
}

struct VideoStats: Codable, Hashable {
    let views: Int
    let likes: Int
    let coins: Int
    let favorites: Int
    let shares: Int
    let replies: Int
    let danmakus: Int
}

/// The checked-in snapshot has no hotword board. Keeping this model in the
/// bundle schema means the future server can fill it without a schema change.
struct Hotword: Codable, Hashable, Identifiable {
    let keyword: String
    let rank: Int
    let heatScore: Double
    let capturedAt: Date

    var id: String { keyword }
}

// MARK: - Local drafts + score history

struct Draft: Codable, Hashable, Identifiable {
    let id: UUID
    var title: String
    var tags: [String]
    let createdAt: Date
    var updatedAt: Date
    var inspirationBVID: String?
    var scoreRecords: [DraftScoreRecord]

    var latestScore: DraftScoreRecord? { scoreRecords.last }
}

struct DraftScoreRecord: Codable, Hashable, Identifiable {
    let id: UUID
    let createdAt: Date
    let title: String
    let tags: [String]
    let snapshotID: String
    let snapshotAt: Date
    let rulesVersion: String
    let total: Double?
    let coverage: Double
    let lines: [DraftScoreLine]
    let notes: [String]
    let matchedTags: [String]
    let titleSignals: [String]
}

struct DraftScoreLine: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    let weight: Double
    let value: Double?
    let earned: Double?
    let detail: String
}

// MARK: - Remote manifest (used after the Windows/Pages route is wired)

struct RemoteManifest: Decodable {
    let schemaVersion: Int
    let version: String
    let generatedAt: Date
    let dataAt: Date
    let bundle: String
    let bundleSHA256: String
    let bundleBytes: Int
}

// MARK: - Decoding

extension JSONDecoder {
    static func topicRadar() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

extension JSONEncoder {
    static func topicRadar() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
