import Foundation
import Observation

enum AppTab: Hashable {
    case feed
    case stats
    case drafts
}

typealias DatasetLoader = (AppRoute) async throws -> LoadedDataset

@MainActor
@Observable
final class AppModel {
    var selectedTab: AppTab = .feed

    var analysis: AnalysisData?
    var sourceBundle: SeedBundle?
    var isLoading = true
    var isRefreshing = false
    var loadError: String?
    var dataWarning: String?
    var isRemote = false
    var lastSuccessfulLoad: Date?

    var domainTerms: [String] = []
    var drafts: [Draft] = []
    var draftStorageError: String?

    @ObservationIgnored private var didBoot = false
    private let domainTermsKey = "topicradar.domainTerms.v1"
    @ObservationIgnored private let loadDataset: DatasetLoader

    init(loadDataset: @escaping DatasetLoader = { try await DataService.load(route: $0) }) {
        self.loadDataset = loadDataset
        if ProcessInfo.processInfo.arguments.contains("-uiTestingReset") {
            DraftStore.removeAllForDevelopment()
            UserDefaults.standard.removeObject(forKey: "topicradar.domainTerms.v1")
        }
        if let saved = UserDefaults.standard.stringArray(forKey: domainTermsKey), !saved.isEmpty {
            self.domainTerms = saved
        } else {
            self.domainTerms = AppConfig.defaultDomainTerms
        }
        let loadedDrafts = DraftStore.load()
        self.drafts = loadedDrafts.drafts
        self.draftStorageError = loadedDrafts.issue
    }

    func bootstrap() async {
        guard !didBoot else { return }
        didBoot = true
        await reload(showLoading: true)
    }

    func refresh() async {
        guard !isRefreshing else { return }
        await reload(showLoading: false)
    }

    func retryInitialLoad() async {
        await reload(showLoading: true)
    }

    private func reload(showLoading: Bool) async {
        isRefreshing = true
        if showLoading { isLoading = true }

        defer {
            isRefreshing = false
            isLoading = false
        }

        do {
            let loaded = try await loadDataset(AppConfig.route)
            let newAnalysis = AnalysisData(bundle: loaded.bundle)
            analysis = newAnalysis
            sourceBundle = loaded.bundle
            isRemote = loaded.isRemote
            dataWarning = loaded.warning
            loadError = nil
            lastSuccessfulLoad = Date()
        } catch {
            if analysis == nil {
                loadError = error.localizedDescription
                dataWarning = nil
            } else {
                dataWarning = "刷新失败：\(error.localizedDescription)"
            }
        }
    }

    // MARK: - User fields

    func setDomainTerms(_ terms: [String]) {
        var seen = Set<String>()
        var cleaned: [String] = []
        for raw in terms {
            let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = TagNormalizer.canonicalKey(term)
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            cleaned.append(term)
            if cleaned.count == 5 { break }
        }
        domainTerms = cleaned
        UserDefaults.standard.set(cleaned, forKey: domainTermsKey)
    }

    func isRelated(_ video: VideoInsight) -> Bool {
        guard let analysis else { return false }
        return analysis.isRelated(video, to: domainTerms)
    }

    private var relatedTagPool: [TagStat] {
        guard let analysis else { return [] }
        let pool = analysis.tagStats.filter { $0.count >= 2 }
        let keys = domainTerms.map { TagNormalizer.canonicalKey($0) }.filter { !$0.isEmpty }
        let related = pool.filter { tag in
            keys.contains { tag.key.contains($0) || $0.contains(tag.key) }
        }
        if related.count >= 6 {
            return related.sorted { $0.count > $1.count }
        }
        return pool.sorted { $0.count > $1.count }.prefix(80).map { $0 }
    }

    /// Fixed set of suggestions for the editor. Prefers tags related to the
    /// user's fields; falls back to the most common current tags.
    func suggestedTagNames(limit: Int = 8) -> [String] {
        Array(relatedTagPool.prefix(limit)).map(\.displayName)
    }

    /// Draws one tag from the current, sample-backed pool that is not already
    /// selected. Returns nil when every candidate is in `selected`.
    func drawNewTagName(excluding selected: [String]) -> String? {
        let excludedKeys = Set(selected.map(TagNormalizer.canonicalKey))
        return relatedTagPool
            .filter { !excludedKeys.contains($0.key) }
            .randomElement()?
            .displayName
    }

    /// Resolve a hand-typed tag to the canonical display spelling when it
    /// exists; otherwise keep the user's spelling (marked as no sample later).
    func canonicalDisplayTag(_ raw: String) -> String {
        let display = TagNormalizer.displayName(raw)
        let key = TagNormalizer.canonicalKey(display)
        return analysis?.tagByKey[key]?.displayName ?? display
    }

    // MARK: - Drafts

    func draft(with id: UUID) -> Draft? {
        drafts.first(where: { $0.id == id })
    }

    /// Saves an editable draft and appends the immediate system score record.
    /// Existing score records are never overwritten.
    @discardableResult
    func saveDraft(
        id: UUID?,
        title: String,
        tags: [String],
        inspirationBVID: String? = nil
    ) -> Draft? {
        guard let analysis else { return nil }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTags = TagNormalizer.deduplicated(tags)
        guard !cleanTitle.isEmpty, !cleanTags.isEmpty else { return nil }

        let previousDrafts = drafts
        let now = Date()
        let record = analysis.evaluateDraft(title: cleanTitle, tags: cleanTags, now: now)

        if let id, let index = drafts.firstIndex(where: { $0.id == id }) {
            drafts[index].title = cleanTitle
            drafts[index].tags = cleanTags
            drafts[index].updatedAt = now
            if let inspirationBVID { drafts[index].inspirationBVID = inspirationBVID }
            drafts[index].scoreRecords.append(record)
        } else {
            let draft = Draft(
                id: UUID(),
                title: cleanTitle,
                tags: cleanTags,
                createdAt: now,
                updatedAt: now,
                inspirationBVID: inspirationBVID,
                scoreRecords: [record]
            )
            drafts.append(draft)
        }

        drafts.sort { $0.updatedAt > $1.updatedAt }
        guard DraftStore.save(drafts) else {
            drafts = previousDrafts
            draftStorageError = "草稿未能写入本机存储，请检查设备空间后重试。"
            return nil
        }
        return drafts.first(where: { $0.scoreRecords.last?.id == record.id })
    }

    /// Re-evaluates a saved draft with the latest loaded snapshot and appends
    /// a new history record. A missing snapshot is never fabricated.
    @discardableResult
    func rescoreDraft(_ id: UUID) -> Draft? {
        guard let analysis, let index = drafts.firstIndex(where: { $0.id == id }) else { return nil }
        let previousDrafts = drafts
        let now = Date()
        let record = analysis.evaluateDraft(
            title: drafts[index].title,
            tags: drafts[index].tags,
            now: now
        )
        drafts[index].scoreRecords.append(record)
        drafts[index].updatedAt = now
        drafts.sort { $0.updatedAt > $1.updatedAt }
        guard DraftStore.save(drafts) else {
            drafts = previousDrafts
            draftStorageError = "复评结果未能写入本机存储，请检查设备空间后重试。"
            return nil
        }
        return drafts.first(where: { $0.id == id })
    }

    func deleteDraft(_ id: UUID) {
        let previousDrafts = drafts
        drafts.removeAll { $0.id == id }
        if !DraftStore.save(drafts) {
            drafts = previousDrafts
            draftStorageError = "草稿未能从本机存储中删除，请检查设备空间后重试。"
        }
    }

    // MARK: - Derived UI helpers

    var routeDescription: String {
        if isRemote { return "远程静态包 · HTTP(S)" }
        if sourceBundle != nil { return "本地种子 · GitHub 数据" }
        return AppConfig.routeLabel
    }

    var latestDataAge: TimeInterval? {
        guard let date = analysis?.latest.capturedAt else { return nil }
        return max(0, Date().timeIntervalSince(date))
    }

    var isDataOlderThanExpected: Bool {
        guard let age = latestDataAge, let bundle = sourceBundle else { return false }
        return age > TimeInterval(bundle.intervalMinutes * 2 * 60)
    }

    var isDataVeryOld: Bool {
        (latestDataAge ?? 0) > 24 * 60 * 60
    }

    func dismissWarning() {
        dataWarning = nil
    }
}
