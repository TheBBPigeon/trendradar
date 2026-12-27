import Foundation

struct VideoScoreBreakdown: Hashable {
    let rankPct: Double?
    let viewPct: Double?
    let likePct: Double?
    let favoritePct: Double?
    let coinPct: Double?
    let trendPct: Double?

    /// Fraction of the 100 points that have real evidence.
    let coverage: Double
    /// Composite score (0...100) when coverage >= 80%, otherwise nil.
    let total: Double?
    /// The five "current state" components renormalized to 100.
    /// This is independent from the previous-snapshot trend component.
    let currentState: Double?
}

enum Scoring {
    static let rankWeight = 25.0
    static let viewWeight = 15.0
    static let likeWeight = 10.0
    static let favoriteWeight = 10.0
    static let coinWeight = 10.0
    static let trendWeight = 30.0
    static let minimumCoverage = 0.8

    static let currentStateWeight = rankWeight + viewWeight + likeWeight + favoriteWeight + coinWeight

    static func compute(
        current: Snapshot,
        previous: Snapshot?,
        intervalMinutes: Int
    ) -> [String: VideoScoreBreakdown] {
        let items = current.items
        let n = max(items.count, 1)

        var rankValues: [String: Double] = [:]
        var viewValues: [String: Double] = [:]
        var likeRates: [String: Double] = [:]
        var favoriteRates: [String: Double] = [:]
        var coinRates: [String: Double] = [:]

        for item in items {
            let bvid = item.bvid
            let rank = boundedRank(item.rank, count: n)
            rankValues[bvid] = 100 * Double(n - rank + 1) / Double(n)
            viewValues[bvid] = log1p(max(Double(item.stats.views), 0))

            if item.stats.views > 0 {
                let views = Double(item.stats.views)
                likeRates[bvid] = Double(item.stats.likes) / views
                favoriteRates[bvid] = Double(item.stats.favorites) / views
                coinRates[bvid] = Double(item.stats.coins) / views
            }
        }

        let viewPercentiles = percentiles(viewValues)
        let likePercentiles = percentiles(likeRates)
        let favoritePercentiles = percentiles(favoriteRates)
        let coinPercentiles = percentiles(coinRates)

        let previousRanks: [String: Int] = previous.map { snapshot in
            let count = max(snapshot.items.count, 1)
            return Dictionary(
                snapshot.items.map { ($0.bvid, boundedRank($0.rank, count: count)) },
                uniquingKeysWith: { first, _ in first }
            )
        } ?? [:]
        let previousIsComparable: Bool = {
            guard let previous else { return false }
            let gap = current.capturedAt.timeIntervalSince(previous.capturedAt)
            let minutes = boundedInterval(intervalMinutes)
            let allowed = TimeInterval(minutes) * 2 * 60
            return gap > 0 && gap <= allowed + 60
        }()

        var result: [String: VideoScoreBreakdown] = [:]
        for item in items {
            let bvid = item.bvid
            let rank = boundedRank(item.rank, count: n)
            let rankPct = rankValues[bvid]
            let viewPct = viewPercentiles[bvid]
            let likePct = likePercentiles[bvid]
            let favoritePct = favoritePercentiles[bvid]
            let coinPct = coinPercentiles[bvid]

            let trendPct: Double?
            if previousIsComparable, let previousRank = previousRanks[bvid] {
                let raw = 50 + 50 * Double(previousRank - rank) / Double(n)
                trendPct = min(100, max(0, raw))
            } else {
                trendPct = nil
            }

            var weightedCurrent = 0.0
            var currentWeight = 0.0
            if let rankPct { weightedCurrent += rankPct * rankWeight; currentWeight += rankWeight }
            if let viewPct { weightedCurrent += viewPct * viewWeight; currentWeight += viewWeight }
            if let likePct { weightedCurrent += likePct * likeWeight; currentWeight += likeWeight }
            if let favoritePct { weightedCurrent += favoritePct * favoriteWeight; currentWeight += favoriteWeight }
            if let coinPct { weightedCurrent += coinPct * coinWeight; currentWeight += coinWeight }
            let currentState = currentWeight > 0 ? weightedCurrent / currentWeight : nil

            var weighted = weightedCurrent
            var availableWeight = currentWeight
            if let trendPct {
                weighted += trendPct * trendWeight
                availableWeight += trendWeight
            }

            let coverage = availableWeight / 100
            let total: Double? = coverage >= minimumCoverage && availableWeight > 0
                ? weighted / availableWeight
                : nil

            result[bvid] = VideoScoreBreakdown(
                rankPct: rankPct,
                viewPct: viewPct,
                likePct: likePct,
                favoritePct: favoritePct,
                coinPct: coinPct,
                trendPct: trendPct,
                coverage: coverage,
                total: total,
                currentState: currentState
            )
        }
        return result
    }

    /// Keeps arithmetic safe even if a caller constructs `AnalysisData`
    /// without going through `SeedLoader.validate`.
    static func boundedRank(_ rank: Int, count: Int) -> Int {
        min(max(rank, 1), max(count, 1))
    }

    static func boundedInterval(_ minutes: Int) -> Int {
        min(max(minutes, 1), SeedLoader.maxIntervalMinutes)
    }

    /// Average-rank percentile (ties share the same percentile, 0...100).
    private static func percentiles(_ values: [String: Double]) -> [String: Double] {
        let sorted = values.sorted { $0.value < $1.value }
        guard !sorted.isEmpty else { return [:] }
        if sorted.count == 1 { return [sorted[0].key: 50] }

        var out: [String: Double] = [:]
        var start = 0
        while start < sorted.count {
            var end = start
            while end + 1 < sorted.count, sorted[end + 1].value == sorted[start].value {
                end += 1
            }
            let midpoint = Double(start + end) / 2.0
            let percentile = midpoint / Double(sorted.count - 1) * 100
            for index in start...end {
                out[sorted[index].key] = percentile
            }
            start = end + 1
        }
        return out
    }
}
