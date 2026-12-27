import XCTest
@testable import TopicRadar

final class TopicRadarTests: XCTestCase {
    private func makeAnalysis() throws -> AnalysisData {
        let bundle = try SeedLoader.loadBundled()
        return AnalysisData(bundle: bundle)
    }

    func testSeedBundleLoadsFromAppResources() throws {
        let bundle = try SeedLoader.loadBundled()
        XCTAssertEqual(bundle.schemaVersion, 1)
        XCTAssertEqual(bundle.snapshots.count, 9)
        XCTAssertEqual(bundle.snapshots.last?.items.count, 666)
        XCTAssertTrue(bundle.source.name.contains("BiliBili-Analyzer"))
        XCTAssertGreaterThan(bundle.intervalMinutes, 0)

        let first = try XCTUnwrap(bundle.snapshots.first?.capturedAt)
        let last = try XCTUnwrap(bundle.snapshots.last?.capturedAt)
        XCTAssertLessThan(first, last)
    }

    func testTagNormalizationAndNoSemanticMerge() {
        XCTAssertEqual(TagNormalizer.canonicalKey("  #AI 工具 "), "ai工具")
        XCTAssertEqual(TagNormalizer.canonicalKey("ai工具"), "ai工具")
        XCTAssertNotEqual(TagNormalizer.canonicalKey("AI"), TagNormalizer.canonicalKey("AI绘画"))
        XCTAssertEqual(TagNormalizer.deduplicated(["AI", "ai", "AI工具", "ai工具"]), ["AI", "AI工具"])
    }

    func testAnalysisProducesComparableTrendCounts() throws {
        let analysis = try makeAnalysis()
        XCTAssertEqual(analysis.latest.items.count, 666)
        XCTAssertEqual(analysis.videos.count, 666)
        XCTAssertTrue(analysis.trendComparable)
        XCTAssertGreaterThan(analysis.newCount, 0)
        XCTAssertLessThanOrEqual(analysis.newCount, analysis.videos.count)
        XCTAssertGreaterThan(analysis.risingCount, 0)

        let newVideo = try XCTUnwrap(analysis.videos.first(where: \.isNew))
        XCTAssertNil(newVideo.previousRank)
        XCTAssertNil(newVideo.rankDelta)

        let moved = try XCTUnwrap(analysis.videos.first(where: { $0.rankDelta != nil && $0.rankDelta! > 0 }))
        XCTAssertEqual(moved.rankDelta, moved.previousRank! - moved.item.rank)
    }

    func testScoringCoverageAndTagAggregation() throws {
        let analysis = try makeAnalysis()
        let scored = analysis.videos.filter { $0.score.total != nil }
        XCTAssertFalse(scored.isEmpty)
        XCTAssertTrue(analysis.videos.allSatisfy { $0.score.coverage <= 1.0 })
        XCTAssertTrue(scored.allSatisfy { ($0.score.total ?? -1) >= 0 && ($0.score.total ?? 101) <= 100 })
        XCTAssertFalse(analysis.tagStats.isEmpty)
        XCTAssertTrue(analysis.tagStats.contains(where: { $0.total != nil }))
        XCTAssertTrue(analysis.tagStats.filter { $0.count >= 2 }.contains(where: { $0.total != nil }))
    }

    func testTitleFeaturesAndMatch() {
        let signals = TitleAnalyzer.signals(for: "3 个方法，让 AI 帮你整理期末复习资料")
        XCTAssertTrue(signals.contains("数字"))
        XCTAssertTrue(signals.contains("教程攻略"))
        XCTAssertGreaterThan(TitleAnalyzer.styleScore(for: "3 个方法，让 AI 帮你整理期末复习资料"), 0)
        XCTAssertLessThanOrEqual(TitleAnalyzer.styleScore(for: "3 个方法，让 AI 帮你整理期末复习资料"), 20)

        let match = TitleAnalyzer.match(title: "用 AI 工具整理论文", tags: ["AI工具", "论文"])
        XCTAssertGreaterThan(match.score ?? 0, 80)
        XCTAssertEqual(match.matched.count, 2)
    }

    func testDraftWithUnknownTagDoesNotFabricateTotal() throws {
        let analysis = try makeAnalysis()
        let record = analysis.evaluateDraft(
            title: "3 个方法，让 AI 帮你整理期末复习资料",
            tags: ["绝对不存在的标签xyz"]
        )
        XCTAssertNil(record.total)
        XCTAssertEqual(record.lines.count, 4)
        XCTAssertTrue(record.notes.contains(where: { $0.contains("没有样本") }))
        XCTAssertLessThan(record.coverage, 1.0)
    }

    func testDraftOnRealTagGetsHistoryReadyRecord() throws {
        let analysis = try makeAnalysis()
        let record = analysis.evaluateDraft(
            title: "3 个方法，让 AI 帮你整理期末复习资料",
            tags: ["AI"]
        )
        XCTAssertEqual(record.snapshotID, analysis.latest.snapshotID)
        XCTAssertEqual(record.rulesVersion, analysis.bundle.rulesVersion)
        XCTAssertEqual(record.lines.count, 4)
        XCTAssertGreaterThan(record.lines[2].value ?? 0, 0, "AI should match the title")
    }

    func testCoreMLTitleIntentModelLoadsAndPredicts() {
        let classifier = TitleIntentClassifier.shared
        XCTAssertTrue(classifier.isAvailable, classifier.failureMessage ?? "model unavailable")
        let result = classifier.predict(title: "手把手教你写期末论文，我花了7年才学会")
        XCTAssertNotNil(result)
        XCTAssertFalse(result?.label.isEmpty ?? true)
        XCTAssertGreaterThan(result?.confidence ?? 0, 0)
        XCTAssertEqual(result?.probabilities.count, 6)
    }

    func testRouteDefaultsToRemoteAndSupportsExplicitOverrides() throws {
        let remote = try XCTUnwrap(URL(string: "https://tjutrendradar.space"))
        let fixture = try XCTUnwrap(URL(string: "http://127.0.0.1:8765"))

        XCTAssertEqual(AppConfig.resolve(environment: [:]), .remote(baseURL: remote))
        XCTAssertEqual(
            AppConfig.resolve(environment: ["TOPICRADAR_REMOTE_BASE_URL": fixture.absoluteString]),
            .remote(baseURL: fixture)
        )
        XCTAssertEqual(
            AppConfig.resolve(environment: ["TOPICRADAR_FORCE_LOCAL_SEED": "1"]),
            .localSeed
        )
        XCTAssertEqual(
            AppConfig.resolve(environment: [
                "TOPICRADAR_FORCE_LOCAL_SEED": "1",
                "TOPICRADAR_REMOTE_BASE_URL": fixture.absoluteString,
            ]),
            .localSeed
        )
    }

    @MainActor
    func testTagDrawReturnsOneUnselectedTag() throws {
        let model = AppModel()
        model.analysis = AnalysisData(bundle: try SeedLoader.loadBundled())
        let allCandidates = model.suggestedTagNames(limit: 200)
        XCTAssertGreaterThan(allCandidates.count, 2)

        let remaining = try XCTUnwrap(allCandidates.last)
        let excluded = Array(allCandidates.dropLast())
        let drawn = try XCTUnwrap(model.drawNewTagName(excluding: excluded))

        XCTAssertEqual(TagNormalizer.canonicalKey(drawn), TagNormalizer.canonicalKey(remaining))
        XCTAssertNil(model.drawNewTagName(excluding: allCandidates))
    }
}
