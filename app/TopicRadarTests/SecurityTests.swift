import XCTest
@testable import TopicRadar

final class SecurityTests: XCTestCase {
    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    // MARK: - Bundle validation

    func testMinimalValidBundlePassesValidation() throws {
        try SeedLoader.validate(makeBundle())
    }

    func testSeedValidationRejectsDuplicateBVIDAndSnapshotID() throws {
        let duplicateInSnapshot = makeBundle(items: [
            makeItem(bvid: "BV1DUPLICATE", rank: 1),
            makeItem(bvid: "BV1DUPLICATE", rank: 2),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(duplicateInSnapshot))

        let first = makeSnapshot(id: "same", date: referenceDate, items: [makeItem(bvid: "BV1AAAAAA", rank: 1)])
        let second = makeSnapshot(id: "same", date: referenceDate.addingTimeInterval(3600), items: [makeItem(bvid: "BV1BBBBBB", rank: 1)])
        XCTAssertThrowsError(try SeedLoader.validate(makeBundle(snapshots: [first, second])))
    }

    func testSeedValidationRejectsInvalidRanksAndCounts() throws {
        let missingRank = makeBundle(items: [
            makeItem(bvid: "BV1AAAAAA", rank: 1),
            makeItem(bvid: "BV1BBBBBB", rank: 3),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(missingRank))

        let duplicatedRank = makeBundle(items: [
            makeItem(bvid: "BV1AAAAAA", rank: 1),
            makeItem(bvid: "BV1BBBBBB", rank: 1),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(duplicatedRank))

        let negativeMetric = makeBundle(items: [
            makeItem(bvid: "BV1AAAAAA", rank: 1, views: -1),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(negativeMetric))

        let badInterval = makeBundle(intervalMinutes: Int.max)
        XCTAssertThrowsError(try SeedLoader.validate(badInterval))

        XCTAssertThrowsError(try SeedLoader.validate(makeBundle(snapshots: [])))
    }

    func testSeedValidationRejectsOversizedTextAndDisallowedURLs() throws {
        let longTitle = makeBundle(items: [
            makeItem(bvid: "BV1AAAAAA", rank: 1, title: String(repeating: "a", count: 513)),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(longTitle))

        let wrongVideoHost = makeBundle(items: [
            makeItem(bvid: "BV1AAAAAA", rank: 1, url: "https://evil.example/video/BV1AAAAAA"),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(wrongVideoHost))

        let insecureCover = makeBundle(items: [
            makeItem(bvid: "BV1AAAAAA", rank: 1, coverURL: "http://i0.hdslb.com/cover.jpg"),
        ])
        XCTAssertThrowsError(try SeedLoader.validate(insecureCover))

        let wrongRepository = SeedBundle(
            schemaVersion: 1,
            rulesVersion: "test-v1",
            generatedAt: referenceDate,
            intervalMinutes: 1440,
            source: SeedSource(
                name: "test",
                repository: "https://gitlab.example/repo",
                license: "MIT",
                note: "test"
            ),
            snapshots: [makeSnapshot(id: "s1", date: referenceDate, items: [makeItem(bvid: "BV1AAAAAA", rank: 1)])],
            hotwords: []
        )
        XCTAssertThrowsError(try SeedLoader.validate(wrongRepository))
    }

    // MARK: - Analysis safety without prior validation

    func testAnalysisDeduplicatesBVIDsAndSurvivesExtremeNumbers() {
        let duplicateSnapshot = makeSnapshot(id: "now", date: referenceDate.addingTimeInterval(3600), items: [
            makeItem(bvid: "BV1DUPLICATE", rank: Int.min),
            makeItem(bvid: "BV1DUPLICATE", rank: Int.max),
            makeItem(bvid: "BV1OTHER", rank: 3),
        ])
        let previous = makeSnapshot(id: "before", date: referenceDate, items: [
            makeItem(bvid: "BV1DUPLICATE", rank: Int.max),
            makeItem(bvid: "BV1OTHER", rank: 1),
        ])
        let unvalidated = makeBundle(
            snapshots: [previous, duplicateSnapshot],
            intervalMinutes: Int.max
        )

        let analysis = AnalysisData(bundle: unvalidated)
        XCTAssertEqual(analysis.videos.count, 2)
        XCTAssertEqual(analysis.videoByID.count, 2)
        XCTAssertTrue(analysis.videos.allSatisfy { $0.score.coverage <= 1.0 })
        XCTAssertTrue(analysis.tagStats.allSatisfy { $0.count >= 1 })

        let emptyAnalysis = AnalysisData(bundle: makeBundle(snapshots: []))
        XCTAssertTrue(emptyAnalysis.videos.isEmpty)
        XCTAssertTrue(emptyAnalysis.tagStats.isEmpty)
    }

    // MARK: - URL policy and origin scope

    func testOutboundURLPolicyOnlyAllowsTrustedHTTPSHosts() {
        XCTAssertNotNil(RadarURLPolicy.videoURL("https://www.bilibili.com/video/BV1SDSGz8Emo"))
        XCTAssertNotNil(RadarURLPolicy.videoURL("https://b23.tv/example"))
        XCTAssertNotNil(RadarURLPolicy.coverURL("https://i0.hdslb.com/cover.jpg"))
        XCTAssertNotNil(RadarURLPolicy.repositoryURL("https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result"))

        XCTAssertNil(RadarURLPolicy.videoURL("http://www.bilibili.com/video/BV1"))
        XCTAssertNil(RadarURLPolicy.videoURL("https://www.bilibili.com.evil.example/video/BV1"))
        XCTAssertNil(RadarURLPolicy.videoURL("https://evil.example/?next=https://www.bilibili.com"))
        XCTAssertNil(RadarURLPolicy.videoURL("https://user:pass@www.bilibili.com/video/BV1"))
        XCTAssertNil(RadarURLPolicy.videoURL("https://www.bilibili.com:8443/video/BV1"))
        XCTAssertNil(RadarURLPolicy.videoURL("javascript:alert(1)"))
        XCTAssertNil(RadarURLPolicy.coverURL("https://evil.example/cover.jpg"))
        XCTAssertNil(RadarURLPolicy.repositoryURL("https://gitlab.com/example/repo"))
        XCTAssertNil(RadarURLPolicy.coverURL(""))
    }

    func testRemoteScopeRejectsOtherOriginsPortsAndPaths() throws {
        let base = try XCTUnwrap(URL(string: "https://example.com:8443/api/"))
        let scope = try XCTUnwrap(RemoteURLScope(baseURL: base))
        XCTAssertTrue(scope.contains(try XCTUnwrap(URL(string: "https://example.com:8443/api/manifest.json"))))
        XCTAssertFalse(scope.contains(try XCTUnwrap(URL(string: "https://example.com:9443/api/manifest.json"))))
        XCTAssertFalse(scope.contains(try XCTUnwrap(URL(string: "https://example.com:8443/other/manifest.json"))))
        XCTAssertFalse(scope.contains(try XCTUnwrap(URL(string: "http://example.com:8443/api/manifest.json"))))

        XCTAssertNil(RemoteURLScope(baseURL: try XCTUnwrap(URL(string: "http://example.com"))))
        XCTAssertNotNil(RemoteURLScope(baseURL: try XCTUnwrap(URL(string: "http://127.0.0.1:8765"))))
    }

    // MARK: - Remote loader integration with URLProtocol

    func testRemoteLoaderAcceptsHashBoundPackage() async throws {
        let config = try makeStubConfiguration()
        let seed = try SeedLoader.loadBundled()
        let bundleData = try Data(contentsOf: try XCTUnwrap(Bundle.main.url(forResource: "seed_bundle", withExtension: "json")))
        let hash = RemoteIntegrity.sha256Hex(bundleData)
        let manifest = try makeManifest(bundleData: bundleData, seed: seed, hash: hash)
        installStub(manifest: manifest, bundleData: bundleData, bundlePath: "/v/\(hash)/seed_bundle.json")

        let loader = RemoteDataLoader(configuration: config, timeout: 3)
        let loaded = try await loader.load(baseURL: try XCTUnwrap(URL(string: "https://fixture.example")))
        XCTAssertEqual(loaded.snapshots.last?.items.count, 666)
        XCTAssertEqual(loaded.snapshots.count, 9)
    }

    func testRemoteLoaderRetriesTransientServerFailuresThenSucceeds() async throws {
        let config = try makeStubConfiguration()
        let seed = try SeedLoader.loadBundled()
        let bundleData = try Data(contentsOf: try XCTUnwrap(Bundle.main.url(forResource: "seed_bundle", withExtension: "json")))
        let hash = RemoteIntegrity.sha256Hex(bundleData)
        let manifest = try makeManifest(bundleData: bundleData, seed: seed, hash: hash)
        let bundlePath = "/v/\(hash)/seed_bundle.json"
        var manifestAttempts = 0

        StubURLProtocol.handler = { request, stub in
            switch request.url?.path {
            case "/manifest.json":
                manifestAttempts += 1
                if manifestAttempts < 3 {
                    stub.reply(status: 503, body: Data())
                } else {
                    stub.reply(status: 200, body: manifest)
                }
            case bundlePath:
                stub.reply(status: 200, body: bundleData)
            default:
                stub.reply(status: 404, body: Data())
            }
        }

        let loader = RemoteDataLoader(
            configuration: config,
            timeout: 3,
            maxFetchAttempts: 3,
            retryDelay: 0.001
        )
        let loaded = try await loader.load(baseURL: try XCTUnwrap(URL(string: "https://fixture.example")))
        XCTAssertEqual(manifestAttempts, 3)
        XCTAssertEqual(loaded.snapshots.count, 9)
    }

    func testRemoteLoaderStopsAfterBoundedTransientRetries() async throws {
        let config = try makeStubConfiguration()
        let base = try XCTUnwrap(URL(string: "https://fixture.example"))
        var manifestAttempts = 0
        StubURLProtocol.handler = { _, stub in
            manifestAttempts += 1
            stub.reply(status: 503, body: Data())
        }

        let loader = RemoteDataLoader(
            configuration: config,
            timeout: 3,
            maxFetchAttempts: 3,
            retryDelay: 0.001
        )
        do {
            _ = try await loader.load(baseURL: base)
            XCTFail("Expected the transient failure to surface")
        } catch {
            XCTAssertEqual(manifestAttempts, 3)
            guard let dataError = error as? TopicRadarDataError,
                  case .httpStatus("manifest.json", 503) = dataError else {
                XCTFail("Unexpected error: \(error)")
                return
            }
        }
    }

    func testRemoteLoaderRejectsChecksumAndSizeMismatch() async throws {
        let config = try makeStubConfiguration()
        let seed = try SeedLoader.loadBundled()
        let bundleData = try Data(contentsOf: try XCTUnwrap(Bundle.main.url(forResource: "seed_bundle", withExtension: "json")))
        let wrongHash = String(repeating: "0", count: 64)
        let manifest = try makeManifest(bundleData: bundleData, seed: seed, hash: wrongHash)
        installStub(manifest: manifest, bundleData: bundleData, bundlePath: "/v/\(wrongHash)/seed_bundle.json")

        let loader = RemoteDataLoader(configuration: config, timeout: 3)
        await assertRemoteFailure(.bundleIntegrityMismatch) {
            _ = try await loader.load(baseURL: try XCTUnwrap(URL(string: "https://fixture.example")))
        }

        let realHash = RemoteIntegrity.sha256Hex(bundleData)
        let wrongSize = try makeManifest(
            bundleData: bundleData,
            seed: seed,
            hash: realHash,
            bundleBytes: bundleData.count - 1
        )
        installStub(manifest: wrongSize, bundleData: bundleData, bundlePath: "/v/\(realHash)/seed_bundle.json")
        await assertRemoteFailure(.bundleIntegrityMismatch) {
            _ = try await loader.load(baseURL: try XCTUnwrap(URL(string: "https://fixture.example")))
        }
    }

    func testRemoteLoaderRejectsOversizedManifestAndBlockedRedirect() async throws {
        let config = try makeStubConfiguration()
        let oversized = Data(repeating: 0x20, count: RemoteDataLoader.maxManifestBytes + 1)
        StubURLProtocol.handler = { request, stub in
            stub.reply(status: 200, body: oversized)
        }
        let loader = RemoteDataLoader(configuration: config, timeout: 3)
        await assertRemoteFailure(.responseTooLarge) {
            _ = try await loader.load(baseURL: try XCTUnwrap(URL(string: "https://fixture.example")))
        }

        StubURLProtocol.handler = { request, stub in
            try stub.redirect(to: try XCTUnwrap(URL(string: "https://evil.example/manifest.json")))
        }
        await assertRemoteFailure(.untrustedRemoteURL) {
            _ = try await loader.load(baseURL: try XCTUnwrap(URL(string: "https://fixture.example")))
        }
    }

    func testRemoteLoaderRejectsNonHTTPSRemoteBase() async throws {
        let loader = RemoteDataLoader(timeout: 1)
        await assertRemoteFailure(.insecureRemoteURL) {
            _ = try await loader.load(baseURL: try XCTUnwrap(URL(string: "http://example.com")))
        }
    }

    func testRemoteLoaderRejectsWrongSchemaBindingAndBundlePath() async throws {
        let config = try makeStubConfiguration()
        let seed = try SeedLoader.loadBundled()
        let bundleData = try Data(contentsOf: try XCTUnwrap(Bundle.main.url(forResource: "seed_bundle", withExtension: "json")))
        let hash = RemoteIntegrity.sha256Hex(bundleData)
        let loader = RemoteDataLoader(configuration: config, timeout: 3)
        let base = try XCTUnwrap(URL(string: "https://fixture.example"))

        var manifest = try makeManifest(bundleData: bundleData, seed: seed, hash: hash, schemaVersion: 1)
        installStub(manifest: manifest, bundleData: bundleData, bundlePath: "/v/\(hash)/seed_bundle.json")
        await assertRemoteFailure(.unsupportedSchema) {
            _ = try await loader.load(baseURL: base)
        }

        manifest = try makeManifest(
            bundleData: bundleData,
            seed: seed,
            hash: hash,
            dataAt: try XCTUnwrap(seed.snapshots.max(by: { $0.capturedAt < $1.capturedAt })).capturedAt.addingTimeInterval(-3600)
        )
        installStub(manifest: manifest, bundleData: bundleData, bundlePath: "/v/\(hash)/seed_bundle.json")
        await assertRemoteFailure(.invalidRemoteManifest) {
            _ = try await loader.load(baseURL: base)
        }

        manifest = try makeManifest(
            bundleData: bundleData,
            seed: seed,
            hash: hash,
            bundle: "v/\(hash)/other.json"
        )
        installStub(manifest: manifest, bundleData: bundleData, bundlePath: "/v/\(hash)/seed_bundle.json")
        await assertRemoteFailure(.invalidRemoteManifest) {
            _ = try await loader.load(baseURL: base)
        }
    }

    // MARK: - Helpers

    private enum ExpectedRemoteFailure {
        case insecureRemoteURL
        case untrustedRemoteURL
        case responseTooLarge
        case bundleIntegrityMismatch
        case invalidRemoteManifest
        case unsupportedSchema
    }

    private func assertRemoteFailure(
        _ expected: ExpectedRemoteFailure,
        file: StaticString = #filePath,
        line: UInt = #line,
        operation: () async throws -> Void
    ) async {
        do {
            try await operation()
            XCTFail("Expected remote failure", file: file, line: line)
        } catch {
            guard let error = error as? TopicRadarDataError else {
                XCTFail("Unexpected error: \(error)", file: file, line: line)
                return
            }
            switch (expected, error) {
            case (.insecureRemoteURL, .insecureRemoteURL),
                 (.untrustedRemoteURL, .untrustedRemoteURL),
                 (.bundleIntegrityMismatch, .bundleIntegrityMismatch),
                 (.invalidRemoteManifest, .invalidRemoteManifest),
                 (.unsupportedSchema, .unsupportedSchema):
                break
            case (.responseTooLarge, .responseTooLarge):
                break
            default:
                XCTFail("Unexpected error: \(error)", file: file, line: line)
            }
        }
    }

    private var referenceDate: Date {
        Date(timeIntervalSince1970: 1_800_000_000)
    }

    private func makeItem(
        bvid: String,
        rank: Int,
        title: String = "测试标题",
        url: String? = nil,
        coverURL: String = "https://i0.hdslb.com/test.jpg",
        views: Int = 1_000
    ) -> VideoItem {
        VideoItem(
            bvid: bvid,
            rank: rank,
            title: title,
            author: "测试作者",
            category: "测试分区",
            subcategory: "测试子分区",
            url: url ?? "https://www.bilibili.com/video/\(bvid)",
            coverURL: coverURL,
            durationSeconds: 60,
            publishedAt: nil,
            tags: ["AI"],
            stats: VideoStats(
                views: views,
                likes: 100,
                coins: 10,
                favorites: 10,
                shares: 1,
                replies: 1,
                danmakus: 1
            )
        )
    }

    private func makeSnapshot(id: String, date: Date, items: [VideoItem]) -> Snapshot {
        Snapshot(snapshotID: id, capturedAt: date, items: items)
    }

    private func makeBundle(
        snapshots: [Snapshot]? = nil,
        items: [VideoItem]? = nil,
        intervalMinutes: Int = 1440
    ) -> SeedBundle {
        let resolved = snapshots ?? [
            makeSnapshot(id: "snapshot-1", date: referenceDate, items: items ?? [makeItem(bvid: "BV1AAAAAA", rank: 1)]),
        ]
        return SeedBundle(
            schemaVersion: 1,
            rulesVersion: "test-v1",
            generatedAt: referenceDate,
            intervalMinutes: intervalMinutes,
            source: SeedSource(
                name: "test",
                repository: "https://github.com/example/repo",
                license: "MIT",
                note: "test"
            ),
            snapshots: resolved,
            hotwords: []
        )
    }

    private func makeStubConfiguration() throws -> URLSessionConfiguration {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return config
    }

    private func makeManifest(
        bundleData: Data,
        seed: SeedBundle,
        hash: String,
        bundleBytes: Int? = nil,
        schemaVersion: Int = 2,
        dataAt: Date? = nil,
        bundle: String? = nil
    ) throws -> Data {
        let latest = try XCTUnwrap(seed.snapshots.max(by: { $0.capturedAt < $1.capturedAt }))
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let object: [String: Any] = [
            "schemaVersion": schemaVersion,
            "version": hash,
            "generatedAt": formatter.string(from: latest.capturedAt.addingTimeInterval(60)),
            "dataAt": formatter.string(from: dataAt ?? latest.capturedAt),
            "bundle": bundle ?? "v/\(hash)/seed_bundle.json",
            "bundleSHA256": hash,
            "bundleBytes": bundleBytes ?? bundleData.count,
        ]
        return try JSONSerialization.data(withJSONObject: object)
    }

    private func installStub(
        manifest: Data,
        bundleData: Data,
        bundlePath: String
    ) {
        StubURLProtocol.handler = { request, stub in
            switch request.url?.path {
            case "/manifest.json":
                stub.reply(status: 200, body: manifest)
            case bundlePath:
                stub.reply(status: 200, body: bundleData)
            default:
                stub.reply(status: 404, body: Data())
            }
        }
    }
}

private final class StubURLProtocol: URLProtocol {
    static var handler: ((URLRequest, StubURLProtocol) throws -> Void)?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            try handler(request, self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    func reply(status: Int, body: Data) {
        guard let url = request.url,
              let response = HTTPURLResponse(
                url: url,
                statusCode: status,
                httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]
              ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    func redirect(to url: URL) throws {
        guard let original = request.url,
              let response = HTTPURLResponse(
                url: original,
                statusCode: 302,
                httpVersion: "HTTP/1.1",
                headerFields: ["Location": url.absoluteString]
              ) else {
            throw URLError(.badServerResponse)
        }
        client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: url), redirectResponse: response)
    }
}
