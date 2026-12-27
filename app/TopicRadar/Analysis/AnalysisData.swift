import Foundation

struct RankPoint: Identifiable, Hashable {
    let id: String
    let date: Date
    let rank: Int?
}

struct VideoInsight: Identifiable, Hashable {
    let item: VideoItem
    let history: [RankPoint]
    let previousRank: Int?
    let rankDelta: Int?
    let isNew: Bool
    let onListCount: Int
    let peakRank: Int
    let score: VideoScoreBreakdown

    var id: String { item.bvid }
    var isRising: Bool { (rankDelta ?? 0) > 0 }
    var isFalling: Bool { (rankDelta ?? 0) < 0 }
}

/// One selectable day of the hot list. Trend fields are relative to the
/// immediately preceding snapshot, while `history` always covers every
/// loaded snapshot.
struct SnapshotBoard: Identifiable {
    let snapshot: Snapshot
    let previous: Snapshot?
    let trendComparable: Bool
    let videos: [VideoInsight]

    var id: String { snapshot.snapshotID }
    var newCount: Int { videos.filter(\.isNew).count }
    var risingCount: Int { videos.filter(\.isRising).count }
}

struct TagStat: Identifiable, Hashable {
    let key: String
    let displayName: String
    let count: Int
    let bestRank: Int
    /// TagScore v0: average of the top 3 eligible VideoScore values.
    let total: Double?
    let coverage: Double
    /// Current-state heat (five current components, renormalized to 100).
    let heat: Double?
    /// Mean trend evidence of the top-3 current-heat videos.
    let rise: Double?
    let eligibleCount: Int
    let memberIDs: [String]
    let topIDs: [String]

    var id: String { key }
}

struct AnalysisData {
    let bundle: SeedBundle
    let snapshots: [Snapshot]
    let boards: [SnapshotBoard]
    let latestBoard: SnapshotBoard
    let latest: Snapshot
    let previous: Snapshot?
    let videos: [VideoInsight]
    /// Latest-snapshot lookup used by current-sample statistics.
    let videoByID: [String: VideoInsight]
    /// Every video ever recorded, keyed by bvid. Each value uses the video's
    /// last observed snapshot for its item data and retains its full history.
    let allVideoByID: [String: VideoInsight]
    let tagStats: [TagStat]
    let tagByKey: [String: TagStat]
    let trendComparable: Bool

    var newCount: Int { videos.filter(\.isNew).count }
    var risingCount: Int { videos.filter(\.isRising).count }
    var snapshotCount: Int { snapshots.count }
    var sourceName: String { bundle.source.name }

    init(bundle: SeedBundle) {
        self.bundle = bundle
        let sortedSnapshots = bundle.snapshots.sorted { $0.capturedAt < $1.capturedAt }
        self.snapshots = sortedSnapshots

        let rankBySnapshot: [[String: Int]] = sortedSnapshots.map { snapshot in
            let count = max(snapshot.items.count, 1)
            return Dictionary(
                snapshot.items.map { ($0.bvid, Scoring.boundedRank($0.rank, count: count)) },
                uniquingKeysWith: { first, _ in first }
            )
        }

        var builtBoards: [SnapshotBoard] = []
        for (index, snapshot) in sortedSnapshots.enumerated() {
            let previousSnapshot = index > 0 ? sortedSnapshots[index - 1] : nil
            let comparable = AnalysisData.isTrendComparable(
                current: snapshot,
                previous: previousSnapshot,
                intervalMinutes: bundle.intervalMinutes
            )
            let previousRanks = index > 0 ? rankBySnapshot[index - 1] : [:]
            let scoreMap = Scoring.compute(
                current: snapshot,
                previous: previousSnapshot,
                intervalMinutes: bundle.intervalMinutes
            )

            // Validation rejects duplicate bvids. Keep the analysis defensive
            // too, so a caller that bypasses SeedLoader cannot trap.
            let itemsByID = Dictionary(
                snapshot.items.map { ($0.bvid, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            let sortedItems = itemsByID.values.sorted {
                $0.rank == $1.rank ? $0.bvid < $1.bvid : $0.rank < $1.rank
            }
            let insights: [VideoInsight] = sortedItems.map { item in
                let boundedRank = Scoring.boundedRank(item.rank, count: snapshot.items.count)
                let history = zip(sortedSnapshots, rankBySnapshot).map { historySnapshot, ranks in
                    RankPoint(
                        id: historySnapshot.snapshotID,
                        date: historySnapshot.capturedAt,
                        rank: ranks[item.bvid]
                    )
                }
                let previousRank = comparable ? previousRanks[item.bvid] : nil
                let observedRanks = history.compactMap(\.rank)
                return VideoInsight(
                    item: item,
                    history: history,
                    previousRank: previousRank,
                    rankDelta: previousRank.map { $0 - boundedRank },
                    isNew: comparable && previousRank == nil,
                    onListCount: observedRanks.count,
                    peakRank: observedRanks.min() ?? item.rank,
                    score: scoreMap[item.bvid] ?? VideoScoreBreakdown(
                        rankPct: nil, viewPct: nil, likePct: nil, favoritePct: nil,
                        coinPct: nil, trendPct: nil, coverage: 0, total: nil, currentState: nil
                    )
                )
            }
            builtBoards.append(
                SnapshotBoard(
                    snapshot: snapshot,
                    previous: previousSnapshot,
                    trendComparable: comparable,
                    videos: insights
                )
            )
        }

        let fallbackSnapshot = sortedSnapshots.last ?? Snapshot(
            snapshotID: "empty",
            capturedAt: Date(timeIntervalSince1970: 0),
            items: []
        )
        let latestBoard = builtBoards.last ?? SnapshotBoard(
            snapshot: fallbackSnapshot,
            previous: nil,
            trendComparable: false,
            videos: []
        )
        self.boards = builtBoards
        self.latestBoard = latestBoard
        self.latest = latestBoard.snapshot
        self.previous = latestBoard.previous
        self.trendComparable = latestBoard.trendComparable
        self.videos = latestBoard.videos
        self.videoByID = Dictionary(
            latestBoard.videos.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        // Later boards overwrite earlier ones, leaving each bvid with the item
        // from its last appearance and the history from the first initialization.
        var allVideos: [String: VideoInsight] = [:]
        for board in builtBoards {
            for video in board.videos {
                allVideos[video.id] = video
            }
        }
        self.allVideoByID = allVideos

        self.tagStats = AnalysisData.buildTagStats(videos: latestBoard.videos)
        self.tagByKey = Dictionary(self.tagStats.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private static func isTrendComparable(
        current: Snapshot,
        previous: Snapshot?,
        intervalMinutes: Int
    ) -> Bool {
        guard let previous else { return false }
        let gap = current.capturedAt.timeIntervalSince(previous.capturedAt)
        let allowed = TimeInterval(Scoring.boundedInterval(intervalMinutes)) * 2 * 60
        return gap > 0 && gap <= allowed + 60
    }

    // MARK: - Lookup / filters

    /// Returns the requested historical board, or the latest board when the
    /// identifier is nil or no longer present after a refresh.
    func board(for snapshotID: String?) -> SnapshotBoard {
        guard let snapshotID,
              let board = boards.first(where: { $0.id == snapshotID }) else {
            return latestBoard
        }
        return board
    }

    func insight(for bvid: String) -> VideoInsight? {
        allVideoByID[bvid]
    }

    func isRelated(_ video: VideoInsight, to terms: [String]) -> Bool {
        let normalizedTerms = terms.map { TagNormalizer.canonicalKey($0) }.filter { !$0.isEmpty }
        guard !normalizedTerms.isEmpty else { return false }
        let haystack = (
            video.item.title + " " +
            video.item.author + " " +
            video.item.category + " " +
            video.item.tags.joined(separator: " ")
        )
        .precomposedStringWithCompatibilityMapping
        .folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN"))
        .lowercased()
        .components(separatedBy: .whitespacesAndNewlines)
        .joined()
        return normalizedTerms.contains { haystack.contains($0) }
    }

    func topKeywords(for video: VideoInsight, limit: Int = 6) -> [KeywordScore] {
        TitleAnalyzer.keywords(for: video.item.title, corpusTitles: latest.items.map(\.title), limit: limit)
    }

    // MARK: - Tag aggregation

    private struct TagGroup {
        var displayCounts: [String: Int] = [:]
        var members: [VideoInsight] = []
    }

    private static func buildTagStats(videos: [VideoInsight]) -> [TagStat] {
        var groups: [String: TagGroup] = [:]

        for video in videos {
            // One video's duplicate spellings should count only once for a tag.
            var seenKeys = Set<String>()
            for rawTag in video.item.tags {
                let display = TagNormalizer.displayName(rawTag)
                let key = TagNormalizer.canonicalKey(display)
                guard !key.isEmpty, !seenKeys.contains(key) else { continue }
                seenKeys.insert(key)
                var group = groups[key] ?? TagGroup()
                group.displayCounts[display, default: 0] += 1
                group.members.append(video)
                groups[key] = group
            }
        }

        return groups.map { key, group in
            let bestDisplay = group.displayCounts.sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                if lhs.key.count != rhs.key.count { return lhs.key.count < rhs.key.count }
                return lhs.key < rhs.key
            }.first?.key ?? key

            let byRank = group.members.sorted { lhs, rhs in
                lhs.item.rank < rhs.item.rank
            }
            let bestRank = byRank.first?.item.rank ?? Int.max

            // TagScore eligibility: coverage >= 80% comes from Scoring.total != nil.
            let eligible = group.members
                .filter { $0.score.total != nil }
                .sorted { ($0.score.total ?? -1) > ($1.score.total ?? -1) }
            let topScored = Array(eligible.prefix(3))
            let total = topScored.isEmpty
                ? nil
                : topScored.compactMap(\.score.total).reduce(0, +) / Double(topScored.count)
            let coverage = topScored.isEmpty
                ? 0
                : topScored.map(\.score.coverage).reduce(0, +) / Double(topScored.count)

            // Current-state heat for the draft score: top 3 by currentState.
            let byCurrent = group.members
                .sorted { ($0.score.currentState ?? -1) > ($1.score.currentState ?? -1) }
            let topCurrent = Array(byCurrent.prefix(3))
            let heat = topCurrent.isEmpty
                ? nil
                : topCurrent.compactMap(\.score.currentState).reduce(0, +) / Double(topCurrent.count)

            let riseValues = topCurrent.compactMap(\.score.trendPct)
            let rise: Double? = riseValues.isEmpty
                ? nil
                : riseValues.reduce(0, +) / Double(riseValues.count)

            return TagStat(
                key: key,
                displayName: bestDisplay,
                count: group.members.count,
                bestRank: bestRank,
                total: total,
                coverage: coverage,
                heat: heat,
                rise: rise,
                eligibleCount: eligible.count,
                memberIDs: byRank.map(\.id),
                topIDs: topScored.map(\.id)
            )
        }
        .sorted { lhs, rhs in
            switch (lhs.total, rhs.total) {
            case let (l?, r?): return l > r
            case (.some, .none): return true
            case (.none, .some): return false
            default:
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.displayName < rhs.displayName
            }
        }
    }

    // MARK: - Draft score

    static let draftHeatWeight = 30.0
    static let draftRiseWeight = 25.0
    static let draftMatchWeight = 25.0
    static let draftStyleWeight = 20.0

    func evaluateDraft(title: String, tags: [String], now: Date = Date()) -> DraftScoreRecord {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTags = TagNormalizer.deduplicated(tags)
        let tagStatsFound = cleanTags.map { tagByKey[TagNormalizer.canonicalKey($0)] }
        let allTagsFound = !cleanTags.isEmpty && tagStatsFound.allSatisfy { $0 != nil }

        var notes: [String] = []
        if cleanTitle.isEmpty { notes.append("标题为空，无法做写法自检") }
        if cleanTags.isEmpty { notes.append("至少添加 1 个标签") }

        for (tag, stat) in zip(cleanTags, tagStatsFound) where stat == nil {
            notes.append("标签「\(tag)」在当前快照没有样本")
        }

        let heatValues = allTagsFound ? tagStatsFound.compactMap { $0?.heat } : []
        let heat: Double? = allTagsFound && heatValues.count == cleanTags.count
            ? heatValues.reduce(0, +) / Double(heatValues.count)
            : nil
        if allTagsFound && heat == nil { notes.append("标签当前状态数据不足") }

        let riseValues = allTagsFound ? tagStatsFound.compactMap { $0?.rise } : []
        let rise: Double? = allTagsFound && riseValues.count == cleanTags.count
            ? riseValues.reduce(0, +) / Double(riseValues.count)
            : nil
        if allTagsFound && rise == nil { notes.append("至少一个标签缺少可比的上升趋势样本") }

        let match = TitleAnalyzer.match(title: cleanTitle, tags: cleanTags)
        let matchValue: Double? = cleanTags.isEmpty ? nil : (match.score ?? 0)

        // Normalize the 0...20 writing checklist to 0...100, so every line is
        // on the same 0...100 scale before its weight is applied.
        let styleValue: Double? = cleanTitle.isEmpty ? nil : TitleAnalyzer.styleScore(for: cleanTitle) / 20 * 100
        let signals = TitleAnalyzer.signals(for: cleanTitle)

        let lines: [DraftScoreLine] = [
            DraftScoreLine(
                id: "heat", name: "标签热度",
                weight: Self.draftHeatWeight, value: heat,
                earned: heat.map { $0 * Self.draftHeatWeight / 100 },
                detail: allTagsFound && heat != nil
                    ? "所选 \(cleanTags.count) 个标签的 Top 3 当前状态均值"
                    : "需要所有标签都有当前样本"
            ),
            DraftScoreLine(
                id: "rise", name: "标签上升",
                weight: Self.draftRiseWeight, value: rise,
                earned: rise.map { $0 * Self.draftRiseWeight / 100 },
                detail: allTagsFound && rise != nil
                    ? "关联视频相对上一份快照的趋势均值"
                    : "需要所有标签都有可比的上一份快照"
            ),
            DraftScoreLine(
                id: "match", name: "标题–标签匹配",
                weight: Self.draftMatchWeight, value: matchValue,
                earned: matchValue.map { $0 * Self.draftMatchWeight / 100 },
                detail: match.matched.isEmpty
                    ? "标题里还没有命中标签词"
                    : "命中：\(match.matched.joined(separator: "、"))"
            ),
            DraftScoreLine(
                id: "style", name: "标题写法",
                weight: Self.draftStyleWeight, value: styleValue,
                earned: styleValue.map { $0 * Self.draftStyleWeight / 100 },
                detail: signals.isEmpty
                    ? "未检测到明显的写法信号"
                    : signals.joined(separator: " · ")
            ),
        ]

        let coverage = lines.reduce(0.0) { partial, line in
            partial + (line.value == nil ? 0 : line.weight / 100)
        }

        let allFourPresent = lines.allSatisfy { $0.value != nil }
        let rawTotal: Double? = allFourPresent
            ? lines.reduce(0.0) { $0 + ($1.earned ?? 0) }
            : nil

        if rawTotal == nil && !notes.contains(where: { $0.contains("不出总分") }) {
            notes.append("四项中仍有缺失样本，系统不出总分")
        }

        return DraftScoreRecord(
            id: UUID(),
            createdAt: now,
            title: cleanTitle,
            tags: cleanTags,
            snapshotID: latest.snapshotID,
            snapshotAt: latest.capturedAt,
            rulesVersion: bundle.rulesVersion,
            total: rawTotal,
            coverage: coverage,
            lines: lines,
            notes: notes,
            matchedTags: match.matched,
            titleSignals: signals
        )
    }
}
