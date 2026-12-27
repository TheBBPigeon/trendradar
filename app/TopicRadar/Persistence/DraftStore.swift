import Foundation

enum DraftStore {
    private static var directory: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return base.appendingPathComponent("TopicRadar", isDirectory: true)
    }

    private static var fileURL: URL? {
        directory?.appendingPathComponent("drafts.json")
    }

    static func removeAllForDevelopment() {
        guard let fileURL else { return }
        try? FileManager.default.removeItem(at: fileURL)
    }

    static func load() -> [Draft] {
        guard let fileURL, FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            let data = try Data(contentsOf: fileURL)
            return try JSONDecoder.topicRadar().decode([Draft].self, from: data)
        } catch {
            return []
        }
    }

    @discardableResult
    static func save(_ drafts: [Draft]) -> Bool {
        guard let directory, let fileURL else { return false }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder.topicRadar().encode(drafts)
            try data.write(to: fileURL, options: [.atomic])
            return true
        } catch {
            return false
        }
    }
}
