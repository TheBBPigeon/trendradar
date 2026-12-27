import XCTest

final class TopicRadarUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func localApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["TOPICRADAR_FORCE_LOCAL_SEED"] = "1"
        return app
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openDraftsTab(_ app: XCUIApplication) {
        let tab = app.tabBars.buttons["草稿"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "Draft tab missing. UI: \(app.debugDescription)")
        tab.tap()
        XCTAssertTrue(app.staticTexts["草稿"].waitForExistence(timeout: 5))
    }

    func testFeedStatsDraftsScreens() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30), "Feed header did not appear")
        shot("01-feed")

        let statsTab = app.tabBars.buttons["统计"]
        XCTAssertTrue(statsTab.waitForExistence(timeout: 10), "Stats tab missing")
        statsTab.tap()
        XCTAssertTrue(app.staticTexts["标签趋势"].waitForExistence(timeout: 20), "Stats did not appear")
        shot("02-stats")

        openDraftsTab(app)
        XCTAssertTrue(app.staticTexts["还没有视频草稿"].waitForExistence(timeout: 10), "Drafts empty state missing")
        shot("03-drafts-empty")
    }

    func testFeedAndStatsBackToTopButtons() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()

        let feedHeader = app.staticTexts["今天，拍什么？"]
        XCTAssertTrue(feedHeader.waitForExistence(timeout: 30), "Feed header did not appear")
        XCTAssertFalse(app.buttons["backToTopButton"].exists, "Back-to-top should start hidden")

        app.swipeUp()
        app.swipeUp()
        let feedTop = app.buttons["backToTopButton"]
        XCTAssertTrue(feedTop.waitForExistence(timeout: 5), "Feed back-to-top button missing after scrolling")
        shot("24-feed-back-to-top")
        feedTop.tap()

        let feedSearch = app.textFields["搜标题、UP 或标签"]
        expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: feedSearch)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(feedTop.waitForNonExistence(timeout: 5), "Feed back-to-top should hide at the top")

        XCTAssertTrue(app.tabBars.buttons["统计"].waitForExistence(timeout: 10))
        app.tabBars.buttons["统计"].tap()
        let statsHeader = app.staticTexts["标签趋势"]
        XCTAssertTrue(statsHeader.waitForExistence(timeout: 20), "Stats did not appear")
        XCTAssertFalse(app.buttons["backToTopButton"].exists, "Stats back-to-top should start hidden")

        app.swipeUp()
        app.swipeUp()
        let statsTop = app.buttons["backToTopButton"]
        XCTAssertTrue(statsTop.waitForExistence(timeout: 5), "Stats back-to-top button missing after scrolling")
        shot("25-stats-back-to-top")
        statsTop.tap()

        expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: statsHeader)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(statsTop.waitForNonExistence(timeout: 5), "Stats back-to-top should hide at the top")
    }

    func testTagDrawAddsOneTagWithoutReplacingExistingSelection() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30))
        openDraftsTab(app)
        let sample = app.buttons["用示例开场"]
        XCTAssertTrue(sample.waitForExistence(timeout: 10))
        sample.tap()

        XCTAssertTrue(app.navigationBars["写一份视频草稿"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["3/5"].waitForExistence(timeout: 5))

        let draw = app.buttons["标签抽卡"]
        XCTAssertTrue(draw.waitForExistence(timeout: 5))
        draw.tap()

        XCTAssertTrue(app.staticTexts["4/5"].waitForExistence(timeout: 5), "Draw should add exactly one tag")
        XCTAssertTrue(app.staticTexts["#千问学习"].exists, "Existing tags must be preserved")
        XCTAssertTrue(app.staticTexts["#经验分享"].exists, "Existing tags must be preserved")
        XCTAssertTrue(app.staticTexts["#论文"].exists, "Existing tags must be preserved")
    }

    func testVideoDetailAndDraftScoringFlow() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30), "Feed header did not appear")
        let firstCard = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'feedCard-'")).firstMatch
        XCTAssertTrue(firstCard.waitForExistence(timeout: 15), "First feed card missing. UI: \(app.debugDescription)")
        firstCard.tap()

        XCTAssertTrue(app.navigationBars["热点拆解"].waitForExistence(timeout: 15), "Detail did not open")
        shot("04-detail-top")
        app.swipeUp()
        app.swipeUp()
        shot("05-detail-scrolled")

        // Back to the feed root.
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()

        openDraftsTab(app)
        let sample = app.buttons["用示例开场"]
        XCTAssertTrue(sample.waitForExistence(timeout: 10), "Sample button missing")
        sample.tap()

        XCTAssertTrue(app.navigationBars["写一份视频草稿"].waitForExistence(timeout: 10), "Editor did not appear")
        shot("06-draft-editor")

        let save = app.buttons["保存草稿 → 系统评分"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Save button missing")
        save.tap()

        XCTAssertTrue(app.navigationBars["系统评分结果"].waitForExistence(timeout: 15), "Score result did not appear")
        shot("07-score-result")

        let done = app.buttons["完成"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "Done button missing")
        done.tap()

        // The draft list should now contain the saved sample draft.
        let draftTitle = app.staticTexts["手把手教你写期末论文，我花了7年才学会"].firstMatch
        XCTAssertTrue(draftTitle.waitForExistence(timeout: 10), "Saved draft card missing")
        shot("08-drafts-list")

        draftTitle.tap()
        XCTAssertTrue(app.navigationBars["草稿详情"].waitForExistence(timeout: 10), "Draft detail did not open")
        shot("09-draft-detail")

        let rescore = app.buttons["复评"]
        XCTAssertTrue(rescore.waitForExistence(timeout: 5), "Rescore button missing")
        rescore.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "已追加一条复评记录")).firstMatch.waitForExistence(timeout: 10))
        shot("10-draft-rescored")

        let share = app.buttons["体检卡"]
        XCTAssertTrue(share.waitForExistence(timeout: 5), "Share button missing")
        share.tap()
        XCTAssertTrue(app.staticTexts["草稿体检卡"].waitForExistence(timeout: 20), "Share screen did not appear")
        XCTAssertTrue(app.buttons["分享这张体检卡"].waitForExistence(timeout: 25), "Share link did not appear (render may have failed)")
        shot("11-share-card")
    }


    func testTimelineInfoAndTagDetailScreens() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30))
        let firstCard = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'feedCard-'")).firstMatch
        XCTAssertTrue(firstCard.waitForExistence(timeout: 15))
        firstCard.tap()
        XCTAssertTrue(app.navigationBars["热点拆解"].waitForExistence(timeout: 15))

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["排名轨迹"].waitForExistence(timeout: 5), "Timeline heading missing")
        shot("12-detail-timeline")
        app.swipeUp()
        shot("13-detail-title-analysis")

        let back = app.navigationBars.buttons.element(boundBy: 0)
        back.tap()

        let infoButton = app.buttons["说明"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 5))
        infoButton.tap()
        XCTAssertTrue(app.navigationBars["说明"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["信息与说明"].waitForExistence(timeout: 5))
        shot("14-data-info")
        app.buttons["关闭"].firstMatch.tap()

        XCTAssertTrue(app.tabBars.buttons["统计"].waitForExistence(timeout: 10))
        app.tabBars.buttons["统计"].tap()
        let firstTag = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tagCard-'")).firstMatch
        XCTAssertTrue(firstTag.waitForExistence(timeout: 15), "Tag card missing")
        firstTag.tap()
        XCTAssertTrue(app.staticTexts["TAG REPORT"].waitForExistence(timeout: 10), "Tag report did not open")
        shot("15-tag-detail")

        let tagVideo = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tagVideo-'")).firstMatch
        XCTAssertTrue(tagVideo.waitForExistence(timeout: 10), "Tag representative video missing")
        tagVideo.tap()
        XCTAssertTrue(app.navigationBars["热点拆解"].waitForExistence(timeout: 15), "Tag video did not open detail")
        shot("23-tag-video-detail")
    }



    func testRemoteStaticRouteLoadsManifest() throws {
        let remoteBase = ProcessInfo.processInfo.environment["TOPICRADAR_REMOTE_TEST_URL"] ?? "http://127.0.0.1:8765"
        let fixtureURL = URL(string: "\(remoteBase)/manifest.json")!
        guard (try? Data(contentsOf: fixtureURL)) != nil else {
            throw XCTSkip("Start the fixture server first: python3 scripts/export_dev_remote.py && python3 -m http.server 8765 --bind 127.0.0.1 --directory dist")
        }

        let app = XCUIApplication()
        app.launchArguments += ["-uiTestingReset"]
        app.launchEnvironment["TOPICRADAR_REMOTE_BASE_URL"] = remoteBase
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30), "Remote route did not load feed")
        let infoButton = app.buttons["说明"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 10))
        infoButton.tap()
        XCTAssertTrue(app.navigationBars["说明"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["远程静态包 · HTTP(S)"].waitForExistence(timeout: 10), "App did not switch to remote route")
        XCTAssertTrue(app.staticTexts["URLSession 拉取远程静态数据包"].exists)
        shot("16-remote-route")
    }

    func testRemoteFallbackShowsRetryBannerAndAllowsAnotherAttempt() throws {
        let fixtureBase = ProcessInfo.processInfo.environment["TOPICRADAR_REMOTE_TEST_URL"] ?? "http://127.0.0.1:8765"
        guard (try? Data(contentsOf: URL(string: "\(fixtureBase)/manifest.json")!)) != nil else {
            throw XCTSkip("Start the fixture server first: python3 scripts/export_dev_remote.py && python3 -m http.server 8765 --bind 127.0.0.1 --directory dist")
        }

        let app = XCUIApplication()
        app.launchArguments += ["-uiTestingReset"]
        app.launchEnvironment["TOPICRADAR_REMOTE_BASE_URL"] = "\(fixtureBase)/unavailable"
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["当前使用本地种子"].waitForExistence(timeout: 10), "Fallback banner missing")
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "HTTP 404")).firstMatch.exists,
            "Fallback banner should show the concrete failure"
        )

        let retry = app.buttons["remoteRetryButton"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5), "Remote retry button missing")
        retry.tap()
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "HTTP 404")).firstMatch.waitForExistence(timeout: 10),
            "Second remote attempt should run and report its own result"
        )
        shot("22-remote-fallback")
    }



    func testSearchAndTimelineForPersistentVideo() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()
        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30))

        let search = app.textFields["搜标题、UP 或标签"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Search field missing")
        search.tap()
        search.typeText("厕纸模拟器")

        let card = app.buttons["feedCard-BV1FPUZziEzH"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Search did not find the persistent sample")
        card.tap()
        XCTAssertTrue(app.navigationBars["热点拆解"].waitForExistence(timeout: 15))

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["排名轨迹"].waitForExistence(timeout: 5))
        shot("17-persistent-video-timeline")
        XCTAssertTrue(app.staticTexts["在榜 7/9 份"].waitForExistence(timeout: 5), "Timeline should show 7 observed points out of 9")
    }

    func testHistoricalBoardKeepsFullVideoDetailHistory() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()
        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30))

        let picker = app.buttons["historyPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10), "History board picker missing")
        picker.tap()
        XCTAssertTrue(app.navigationBars["历史榜单"].waitForExistence(timeout: 10), "History sheet did not open")

        let historicalBoard = app.buttons["historyBoard-2026-12-21T19-38-37+0800"]
        XCTAssertTrue(historicalBoard.waitForExistence(timeout: 10), "Historical date missing")
        historicalBoard.tap()

        XCTAssertTrue(app.staticTexts["那天，拍什么？"].waitForExistence(timeout: 10), "Feed did not switch to history")
        shot("20-history-board")

        let search = app.textFields["搜标题、UP 或标签"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Search field missing in history board")
        search.tap()
        search.typeText("最猎奇")

        // This video is on the 12/21 board, remains listed through 12/24, and
        // is absent from the latest board.
        let card = app.buttons["feedCard-BV1uZUhzyEJM"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Historical-only video missing from 12/21 board")
        card.tap()
        XCTAssertTrue(app.navigationBars["热点拆解"].waitForExistence(timeout: 15), "Historical detail did not open")
        XCTAssertTrue(app.staticTexts["最后在榜表现"].waitForExistence(timeout: 5), "Detail should use last observed snapshot")
        XCTAssertTrue(app.staticTexts["在榜 6/9 份"].waitForExistence(timeout: 5), "Detail should keep all nine snapshot records")

        app.swipeUp()
        shot("21-history-detail")
        app.swipeUp()

        let firstLaterRank = app.staticTexts["historyRank-2026-12-22T19-11-22+0800"]
        XCTAssertTrue(firstLaterRank.waitForExistence(timeout: 5), "Rank after selected date missing")
        XCTAssertEqual(firstLaterRank.label, "#395")

        let lastObservedRank = app.staticTexts["historyRank-2026-12-24T19-16-08+0800"]
        XCTAssertTrue(lastObservedRank.waitForExistence(timeout: 5), "Last observed rank missing")
        XCTAssertEqual(lastObservedRank.label, "#441")

        let latestRank = app.staticTexts["historyRank-2026-12-27T19-00-56+0800"]
        XCTAssertTrue(latestRank.waitForExistence(timeout: 5), "Latest snapshot record missing")
        XCTAssertEqual(latestRank.label, "未上榜")
    }

    func testInfoPageHoldsMethodAndBoundaryCopy() throws {
        let app = localApp()
        app.launchArguments += ["-uiTestingReset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["今天，拍什么？"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "不代表流量承诺")).firstMatch.exists)

        let info = app.buttons["说明"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.tap()
        XCTAssertTrue(app.navigationBars["说明"].waitForExistence(timeout: 10))

        let scoring = app.staticTexts["草稿评分"]
        for _ in 0..<10 where !scoring.isHittable { app.swipeUp() }
        XCTAssertTrue(scoring.isHittable, "Draft scoring section missing from info")
        XCTAssertTrue(app.staticTexts["视频与标签评分"].isHittable, "Video scoring section missing from info")
        shot("18-info-scoring")

        let boundary = app.staticTexts["边界与隐私"]
        for _ in 0..<10 where !boundary.isHittable { app.swipeUp() }
        XCTAssertTrue(boundary.isHittable, "Boundary section missing from info")
        shot("19-info-boundary")
    }

}
