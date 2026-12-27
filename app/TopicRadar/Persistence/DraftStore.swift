import Foundation

struct DraftLoadOutcome {
    let drafts: [Draft]
    let issue: String?
}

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

    static func load() -> DraftLoadOutcome {
        guard let fileURL, FileManager.default.fileExists(atPath: fileURL.path) else {
            return DraftLoadOutcome(drafts: [], issue: nil)
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let drafts = try JSONDecoder.topicRadar().decode([Draft].self, from: data)
            return DraftLoadOutcome(drafts: drafts, issue: nil)
        } catch {
            let backupName = quarantineCorruptFile(fileURL)
            let backupNote = backupName.map { "原文件已保留为 \($0)。" } ?? "但无法保留损坏文件。"
            return DraftLoadOutcome(
                drafts: [],
                issue: "草稿文件无法读取，\(backupNote)请检查备份后再继续编辑。"
            )
        }
    }

    private static func quarantineCorruptFile(_ fileURL: URL) -> String? {
        let backup = fileURL
            .deletingLastPathComponent()
            .appendingPathComponent("drafts.corrupt-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(6)).json")
        do {
            try FileManager.default.moveItem(at: fileURL, to: backup)
            return backup.lastPathComponent
        } catch {
            return nil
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
