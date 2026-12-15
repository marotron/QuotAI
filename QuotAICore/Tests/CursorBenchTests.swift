import XCTest
@testable import QuotAICore

final class CursorBenchModelFamilyTests: XCTestCase {
    func testFableMapsToClaude() {
        XCTAssertEqual(CursorBenchModelFamily.classify("Fable 5.2 Max"), .claude)
        XCTAssertEqual(CursorBenchModelFamily.classify("fable-5-2-high"), .claude)
    }

    func testMuseMapsToMeta() {
        XCTAssertEqual(CursorBenchModelFamily.classify("Muse Spark 1.3 Max"), .meta)
        XCTAssertEqual(CursorBenchModelFamily.classify("muse-spark"), .meta)
    }

    func testModelLineStripsEffortLevel() {
        let high = CursorBenchModelLine.parse("Haiku 5.5 High")
        XCTAssertEqual(high?.line, "Haiku 5.5")
        XCTAssertEqual(high?.effort, 4)
        XCTAssertEqual(CursorBenchModelLine.parse("Haiku 5.5 Medium")?.effort, 3)
        XCTAssertEqual(CursorBenchModelLine.parse("Haiku 5.5 Low")?.line, "Haiku 5.5")
        XCTAssertEqual(CursorBenchModelLine.parse("GPT-6.2 Astra Extra High")?.line, "GPT-6.2 Astra")
        XCTAssertEqual(CursorBenchModelLine.parse("GPT-6.2 Astra Extra High")?.effort, 5)
        XCTAssertNil(CursorBenchModelLine.parse("Grok 4 Fast"))
    }

    func testNonUSLabs() {
        XCTAssertEqual(CursorBenchModelFamily.classify("DeepSeek V3"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Qwen3 Coder"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("GLM-5"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Kimi K2"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("MiniMax M2"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Yi-Lightning"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Mistral Large"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Codestral 25.1"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Command R, Cohere"), .nonUS)
    }

    func testNonUSMatchesWholeTokensAnywhereInName() {
        XCTAssertEqual(CursorBenchModelFamily.classify("Cursor Kimi K2"), .nonUS)
        XCTAssertEqual(CursorBenchModelFamily.classify("Yield 3"), .other)
        XCTAssertEqual(CursorBenchModelFamily.classify("Gemini 4 Neon High"), .gemini)
    }

    func testKnownWesternFamilies() {
        XCTAssertEqual(CursorBenchModelFamily.classify("Opus 5.5 Max"), .claude)
        XCTAssertEqual(CursorBenchModelFamily.classify("Sonnet 5.5 High"), .claude)
        XCTAssertEqual(CursorBenchModelFamily.classify("Haiku 4.5"), .claude)
        XCTAssertEqual(CursorBenchModelFamily.classify("Gemini 4 Neon High"), .gemini)
        XCTAssertEqual(CursorBenchModelFamily.classify("GPT-6.2 Astra Max"), .gpt)
        XCTAssertEqual(CursorBenchModelFamily.classify("o3-pro"), .gpt)
        XCTAssertEqual(CursorBenchModelFamily.classify("Grok 4 Fast"), .grok)
    }

    func testUnknownFallsToOther() {
        XCTAssertEqual(CursorBenchModelFamily.classify("Composer 2"), .other)
        XCTAssertEqual(CursorBenchModelFamily.classify("Mystery Model"), .other)
    }
}

final class CursorBenchBillingLabTests: XCTestCase {
    func testLabRules() {
        XCTAssertEqual(CursorBenchBillingLab.classify("Grok 4 Fast"), .grok)
        XCTAssertEqual(CursorBenchBillingLab.classify("Composer 2"), .cursorModels)
        XCTAssertEqual(CursorBenchBillingLab.classify("composer-1"), .cursorModels)
        XCTAssertEqual(CursorBenchBillingLab.classify("Opus 5.5 Max"), .other)
        XCTAssertEqual(CursorBenchBillingLab.classify("Sonnet 5.5 High"), .other)
        XCTAssertEqual(CursorBenchBillingLab.classify("Haiku 5.5 Max"), .other)
        XCTAssertEqual(CursorBenchBillingLab.classify("GPT-5.1 Codex High"), .other)
        XCTAssertEqual(CursorBenchBillingLab.classify("Gemini 4 Neon"), .other)
        XCTAssertEqual(CursorBenchBillingLab.classify("Fable 5.2 Max"), .other)
        XCTAssertEqual(CursorBenchBillingLab.classify("Muse Spark 1.3 Max"), .other)
    }

    func testOtherOnlyFilterRemovesOnlyComposerAndGrok() {
        let models = [
            CursorBenchModel(model: "Haiku 5.5 Max", score: 48, costPerTask: 1),
            CursorBenchModel(model: "Opus 5.5 Max", score: 60, costPerTask: 10),
            CursorBenchModel(model: "Composer 2", score: 55, costPerTask: 3),
            CursorBenchModel(model: "Gemini 4 Neon", score: 65, costPerTask: 8),
            CursorBenchModel(model: "Grok 4 Fast", score: 50, costPerTask: 2),
            CursorBenchModel(model: "Fable 5.2 Max", score: 61, costPerTask: 5),
        ]
        let filtered = CursorBenchBillingLab.filterOtherOnly(models)
        XCTAssertEqual(
            filtered.map(\.model),
            ["Haiku 5.5 Max", "Opus 5.5 Max", "Gemini 4 Neon", "Fable 5.2 Max"]
        )
    }
}

final class CursorBenchSelectionTests: XCTestCase {
    func testFilterByCostThenTopNByScore() {
        let models = [
            CursorBenchModel(model: "A", score: 60, costPerTask: 12),
            CursorBenchModel(model: "B", score: 55, costPerTask: 3),
            CursorBenchModel(model: "C", score: 50, costPerTask: 2),
            CursorBenchModel(model: "D", score: 40, costPerTask: 1),
        ]
        let filtered = CursorBenchSelection.filter(models, maxCostPerTask: 10, limit: 2)
        XCTAssertEqual(filtered.map(\.model), ["B", "C"])
    }
}

final class CursorBenchCatalogStoreTests: XCTestCase {
    func testNeedsFullRefresh() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(CursorBenchCatalogStore.needsFullRefresh(lastFullRefreshAt: nil, intervalDays: 7, now: now))
        XCTAssertFalse(
            CursorBenchCatalogStore.needsFullRefresh(
                lastFullRefreshAt: now.addingTimeInterval(-3 * 86_400),
                intervalDays: 7,
                now: now
            )
        )
        XCTAssertTrue(
            CursorBenchCatalogStore.needsFullRefresh(
                lastFullRefreshAt: now.addingTimeInterval(-8 * 86_400),
                intervalDays: 7,
                now: now
            )
        )
    }

    func testResolveRebuildsFilteredWhenSettingsChange() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = CursorBenchCatalogStore(directoryURL: dir)
        let full = CursorBenchFixture(
            source: "test",
            benchmark: "CursorBench 4.1",
            asOf: "2026-12-07",
            models: [
                CursorBenchModel(model: "High", score: 60, costPerTask: 8),
                CursorBenchModel(model: "Mid", score: 50, costPerTask: 4),
                CursorBenchModel(model: "Low", score: 40, costPerTask: 1),
            ]
        )
        let first = await store.resolve(
            maxCostPerTask: 10,
            modelCount: 2,
            refreshIntervalDays: 7,
            now: Date(timeIntervalSince1970: 1_000_000),
            bundled: full,
            fetchFull: { full }
        )
        XCTAssertEqual(first.filtered.models.map(\.model), ["High", "Mid"])
        XCTAssertTrue(first.refreshed)

        let second = await store.resolve(
            maxCostPerTask: 5,
            modelCount: 2,
            refreshIntervalDays: 7,
            now: Date(timeIntervalSince1970: 1_000_100),
            bundled: full,
            fetchFull: { XCTFail("should not fetch"); return full }
        )
        XCTAssertEqual(second.filtered.models.map(\.model), ["Mid", "Low"])
        XCTAssertFalse(second.refreshed)
    }

    func testForceRefreshFetchesEvenWhenNotDue() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = CursorBenchCatalogStore(directoryURL: dir)
        let seeded = CursorBenchFixture(
            source: "test",
            benchmark: "CursorBench 4.1",
            asOf: "2026-12-07",
            models: [CursorBenchModel(model: "Seeded", score: 50, costPerTask: 1)]
        )
        let fresh = CursorBenchFixture(
            source: "test",
            benchmark: "CursorBench 4.1",
            asOf: "2026-12-11",
            models: [CursorBenchModel(model: "Fresh", score: 55, costPerTask: 1)]
        )
        let t0 = Date(timeIntervalSince1970: 2_000_000)
        let first = await store.resolve(
            maxCostPerTask: 10,
            modelCount: 50,
            refreshIntervalDays: 7,
            now: t0,
            bundled: seeded,
            fetchFull: { seeded }
        )
        XCTAssertEqual(first.lastFullRefreshAt, t0)
        XCTAssertNil(first.changes) // baseline download: nothing to diff against

        var fetchCount = 0
        let forced = await store.resolve(
            maxCostPerTask: 10,
            modelCount: 50,
            refreshIntervalDays: 7,
            now: t0.addingTimeInterval(100),
            forceRefresh: true,
            bundled: seeded,
            fetchFull: {
                fetchCount += 1
                return fresh
            }
        )
        XCTAssertEqual(fetchCount, 1)
        XCTAssertTrue(forced.refreshed)
        XCTAssertEqual(forced.full.models.map(\.model), ["Fresh"])
        XCTAssertEqual(forced.lastFullRefreshAt, t0.addingTimeInterval(100))
        XCTAssertEqual(forced.changes?.added.map(\.model), ["Fresh"])
        XCTAssertEqual(forced.changes?.removed.map(\.model), ["Seeded"])
        XCTAssertTrue(forced.changes?.changed.isEmpty == true)
    }

    func testFailedForceRefreshKeepsPreviousCacheAndTimestamp() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = CursorBenchCatalogStore(directoryURL: dir)
        let seeded = CursorBenchFixture(
            source: "test",
            benchmark: "CursorBench 4.1",
            asOf: "2026-12-07",
            models: [CursorBenchModel(model: "Seeded", score: 50, costPerTask: 1)]
        )
        let t0 = Date(timeIntervalSince1970: 3_000_000)
        _ = await store.resolve(
            maxCostPerTask: 10,
            modelCount: 50,
            refreshIntervalDays: 7,
            now: t0,
            bundled: seeded,
            fetchFull: { seeded }
        )

        let failed = await store.resolve(
            maxCostPerTask: 10,
            modelCount: 50,
            refreshIntervalDays: 7,
            now: t0.addingTimeInterval(100),
            forceRefresh: true,
            bundled: seeded,
            fetchFull: { throw URLError(.badServerResponse) }
        )
        XCTAssertFalse(failed.refreshed)
        XCTAssertEqual(failed.full.models.map(\.model), ["Seeded"])
        XCTAssertEqual(failed.lastFullRefreshAt, t0)
        XCTAssertNil(failed.changes)
    }

    func testNextFullRefreshAt() {
        let last = Date(timeIntervalSince1970: 4_000_000)
        XCTAssertEqual(
            CursorBenchCatalogStore.nextFullRefreshAt(lastFullRefreshAt: last, intervalDays: 1),
            last.addingTimeInterval(86_400)
        )
        XCTAssertEqual(
            CursorBenchCatalogStore.nextFullRefreshAt(lastFullRefreshAt: last, intervalDays: 7),
            last.addingTimeInterval(7 * 86_400)
        )
        XCTAssertNil(CursorBenchCatalogStore.nextFullRefreshAt(lastFullRefreshAt: nil, intervalDays: 7))
        XCTAssertNil(
            CursorBenchCatalogStore.nextFullRefreshAt(lastFullRefreshAt: .distantPast, intervalDays: 7)
        )
    }
}

final class CursorBenchCatalogChangesTests: XCTestCase {
    private func model(_ name: String, _ score: Double, _ cost: Double, rank: Int? = nil) -> CursorBenchModel {
        CursorBenchModel(rank: rank, model: name, score: score, costPerTask: cost)
    }

    func testDiffCategorizesAddedRemovedChanged() {
        let previous = [
            model("Alpha", 50, 1, rank: 2),
            model("Beta", 40, 2, rank: 3),
            model("Gamma", 30, 3, rank: 4),
            model("Delta", 20, 4, rank: 5),
        ]
        let current = [
            model("Newcomer", 60, 1, rank: 1),
            model("Beta", 40, 2, rank: 2), // rank-only move: unchanged
            model("Alpha", 52, 1, rank: 3), // score changed
            model("Delta", 20, 4.5, rank: 4), // cost changed
        ]
        let changes = CursorBenchCatalogChanges.diff(previous: previous, current: current)
        XCTAssertEqual(changes.added.map(\.model), ["Newcomer"])
        XCTAssertEqual(changes.removed.map(\.model), ["Gamma"])
        XCTAssertEqual(changes.changed.map(\.model), ["Alpha", "Delta"])
        XCTAssertEqual(changes.changed.first?.previous.score, 50)
        XCTAssertEqual(changes.changed.first?.current.score, 52)
        XCTAssertFalse(changes.isEmpty)
    }

    func testDiffEmptyWhenListsMatchByName() {
        let models = [model("Alpha", 50, 1), model("Beta", 40, 2)]
        let changes = CursorBenchCatalogChanges.diff(previous: models, current: models)
        XCTAssertTrue(changes.isEmpty)
        XCTAssertEqual(changes.summaryText, "no changes")
    }

    func testSummaryTextCapsNamesAtThree() {
        let changes = CursorBenchCatalogChanges(
            added: ["N1", "N2", "N3", "N4"].map { model($0, 60, 1) },
            removed: [model("Old", 10, 9)],
            changed: ["C1", "C2", "C3", "C4"].map {
                CursorBenchCatalogChanges.ChangedModel(
                    previous: model($0, 40, 1),
                    current: model($0, 41, 1)
                )
            }
        )
        XCTAssertEqual(
            changes.summaryText,
            "4 new: N1, N2, N3 +1 more · 1 removed: Old · 4 changed: C1, C2, C3 +1 more"
        )
    }
}

final class CursorBenchHTMLParserTests: XCTestCase {
    func testParsesSimpleTable() {
        let html = """
        <table>
          <tr><th>Rank</th><th>Model</th><th>Score</th><th>Cost/task</th><th>Tokens</th><th>Steps</th></tr>
          <tr><td>1</td><td>Gemini 4 Neon</td><td>65.4%</td><td>$10.67</td><td>1000</td><td>10</td></tr>
          <tr><td>2</td><td>GPT Cheap</td><td>50%</td><td>$1.00</td><td>500</td><td>5</td></tr>
        </table>
        """
        let models = CursorBenchHTMLParser.parseModels(from: html)
        XCTAssertEqual(models.count, 2)
        XCTAssertEqual(models[0].model, "Gemini 4 Neon")
        XCTAssertEqual(models[0].score, 65.4, accuracy: 0.001)
        XCTAssertEqual(models[1].costPerTask, 1.0, accuracy: 0.001)
    }
}

final class CursorBenchChartZoomTests: XCTestCase {
    func testConstants() {
        XCTAssertEqual(CursorBenchChartZoom.maxZoom, 10, accuracy: 0.001)
        XCTAssertEqual(CursorBenchChartZoom.minSpan, 1, accuracy: 0.001)
        XCTAssertEqual(CursorBenchChartZoom.fullDomain, 0...10)
    }

    func testCustomFullCostPlane() {
        XCTAssertEqual(CursorBenchChartZoom.fullDomain(fullCost: 5), 0...5)
        XCTAssertEqual(CursorBenchChartZoom.minSpan(fullCost: 5), 0.5, accuracy: 0.001)
        XCTAssertEqual(CursorBenchChartZoom.zoomFactor(0...5, fullCost: 5), 1, accuracy: 0.001)
        XCTAssertEqual(
            CursorBenchChartZoom.xAxisTickValues(domain: 0...5, fullCost: 5),
            [0, 1.25, 2.5, 3.75, 5]
        )
    }

    func testValidSelectionRequiresMinSpan() {
        XCTAssertTrue(CursorBenchChartZoom.isValidSelection(span: 1))
        XCTAssertTrue(CursorBenchChartZoom.isValidSelection(span: 2.5))
        XCTAssertFalse(CursorBenchChartZoom.isValidSelection(span: 0.9))
        XCTAssertFalse(CursorBenchChartZoom.isValidSelection(span: 0))
    }

    func testZoomFactorIsTenOverSpan() {
        XCTAssertEqual(CursorBenchChartZoom.zoomFactor(0...10), 1, accuracy: 0.001)
        XCTAssertEqual(CursorBenchChartZoom.zoomFactor(4...5), 10, accuracy: 0.001)
        XCTAssertEqual(CursorBenchChartZoom.zoomFactor(0...5), 2, accuracy: 0.001)
    }

    func testClampShiftsOverhangWhilePreservingSpan() {
        XCTAssertEqual(CursorBenchChartZoom.clamp((-1)...4), 0...5)
        XCTAssertEqual(CursorBenchChartZoom.clamp(7...12), 5...10)
    }

    func testClampExpandsTightSpanToMinSpanAtMidpoint() {
        let clamped = CursorBenchChartZoom.clamp(4.5...5.0)
        XCTAssertEqual(clamped.lowerBound, 4.25, accuracy: 0.001)
        XCTAssertEqual(clamped.upperBound, 5.25, accuracy: 0.001)
    }

    func testClampNestedCapPinsAtEdges() {
        let left = CursorBenchChartZoom.clamp((-0.5)...0.2)
        XCTAssertEqual(left.lowerBound, 0, accuracy: 0.001)
        XCTAssertEqual(left.upperBound, 1, accuracy: 0.001)
        let right = CursorBenchChartZoom.clamp(9.5...10.5)
        XCTAssertEqual(right.lowerBound, 9, accuracy: 0.001)
        XCTAssertEqual(right.upperBound, 10, accuracy: 0.001)
    }

    func testIsZoomed() {
        XCTAssertFalse(CursorBenchChartZoom.isZoomed(0...10))
        XCTAssertTrue(CursorBenchChartZoom.isZoomed(1...9))
        XCTAssertTrue(CursorBenchChartZoom.isZoomed(0...5))
    }

    func testFullDomainAxisTicks() {
        XCTAssertEqual(
            CursorBenchChartZoom.xAxisTickValues(domain: 0...10),
            [0, 2.5, 5, 7.5, 10]
        )
    }

    func testZoomedAxisTicksUseNiceSteps() {
        XCTAssertEqual(
            CursorBenchChartZoom.xAxisTickValues(domain: 4...5),
            [4, 4.25, 4.5, 4.75, 5]
        )
        XCTAssertEqual(
            CursorBenchChartZoom.xAxisTickValues(domain: 2.5...5),
            [2.5, 3, 3.5, 4, 4.5, 5]
        )
        XCTAssertEqual(
            CursorBenchChartZoom.xAxisTickValues(domain: 0...5),
            [0, 1, 2, 3, 4, 5]
        )
    }

    func testScoreDomainPads() {
        let domain = CursorBenchChartZoom.scoreDomain(scores: [50, 60])
        XCTAssertEqual(domain.lowerBound, 49.2, accuracy: 0.01)
        XCTAssertEqual(domain.upperBound, 60.8, accuracy: 0.01)
    }

    func testScoreTicksCoverPointsOnEitherSideOfThirty() {
        let domain = CursorBenchChartZoom.scoreDomain(scores: [28.9, 31, 60])
        let ticks = CursorBenchChartZoom.yAxisTickValues(domain: domain)
        XCTAssertTrue(ticks.contains(30))
        XCTAssertTrue(domain.contains(28.9))
        XCTAssertTrue(domain.contains(31))
        XCTAssertTrue(ticks.allSatisfy(domain.contains))
        XCTAssertEqual(CursorBenchChartZoom.scoreTickLabel(30), "30%")
    }

    func testTickLabels() {
        XCTAssertEqual(CursorBenchChartZoom.moneyTickLabel(5), "$5.00")
        XCTAssertEqual(CursorBenchChartZoom.scoreTickLabel(65.4), "65%")
    }

    func testFixtureDecode() throws {
        let json = """
        {
          "source": "https://cursor.com/cursorbench",
          "benchmark": "CursorBench 4.1",
          "asOf": "2026-12-06",
          "models": [
            {"rank": 1, "model": "Gemini 4 Neon", "score": 65.4, "costPerTask": 10.67, "tokensPerTask": 1, "stepsPerTask": 2}
          ]
        }
        """.data(using: .utf8)!
        let fixture = try CursorBenchFixture.decode(from: json)
        XCTAssertEqual(fixture.asOf, "2026-12-06")
        XCTAssertEqual(fixture.models.count, 1)
        XCTAssertEqual(fixture.models[0].model, "Gemini 4 Neon")
    }
}

final class CursorBenchRemoteTests: XCTestCase {
    func testRemoteRejectsAnOversizedCatalogueFromItsHeaders() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [OversizedCursorBenchResponse.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        do {
            _ = try await CursorBenchRemote.fetchFullFixture(session: session)
            XCTFail("Expected oversized catalogue to be rejected")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .dataLengthExceedsMaximum)
        }
    }
}

private final class OversizedCursorBenchResponse: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(
            url: CursorBenchRemote.sourceURL,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Length": "16777216"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
