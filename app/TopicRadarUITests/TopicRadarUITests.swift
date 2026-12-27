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
