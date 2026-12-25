import XCTest

extension amiibolinkcontrollerUITests {
    @MainActor
    func testConnectionFailureCanRetryOrCancel() {
        let app = makeApp()
        app.launch()

        let connect = app.buttons["연결"]
        XCTAssertTrue(connect.waitForExistence(timeout: 8))
        connect.tap()

        let failure = app.alerts["기기 연결 실패"]
        XCTAssertTrue(failure.waitForExistence(timeout: 20))
        failure.buttons["다시 검색"].tap()
        XCTAssertTrue(failure.waitForExistence(timeout: 20))
        failure.buttons["취소"].tap()
        XCTAssertTrue(connect.waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["기기 연결"].exists)
    }

    @MainActor
    func testGuideCanBeOpenedFromLaunchAndSettings() {
        let app = makeApp()
        app.launch()

        let help = app.buttons["사용 방법"]
        XCTAssertTrue(help.waitForExistence(timeout: 8))
        help.tap()

        let guide = app.navigationBars["사용 방법"]
        XCTAssertTrue(guide.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["데이터 쓰기"].exists)
        XCTAssertTrue(app.staticTexts["즐겨찾기 추가"].exists)
        guide.buttons["닫기"].tap()

        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 5))
        enterApp.tap()
        XCTAssertTrue(app.buttons["목록"].waitForExistence(timeout: 5))

        app.buttons["설정"].firstMatch.tap()
        let settings = app.navigationBars["설정"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        if !help.isHittable { app.swipeUp() }
        XCTAssertTrue(help.waitForExistence(timeout: 5))
        help.tap()
        XCTAssertTrue(guide.waitForExistence(timeout: 5))
        guide.buttons["닫기"].tap()
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
    }

    @MainActor
    func testLandscapeLaunchShowsSkipWithoutScrolling() {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = makeApp()
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft

        let landscape = NSPredicate { _, _ in app.frame.width > app.frame.height }
        wait(for: [XCTNSPredicateExpectation(predicate: landscape, object: nil)], timeout: 8)

        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        XCTAssertTrue(skip.isHittable)
        XCTAssertTrue(app.buttons["연결"].isHittable)
    }

    @MainActor
    func testDraggingTabSelectsDestination() throws {
        let app = makeApp()
        app.launch()
        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 12))
        skip.tap()

        let games = app.buttons["목록"].firstMatch
        let favourites = app.buttons["즐겨찾기"].firstMatch
        XCTAssertTrue(games.waitForExistence(timeout: 8))
        try XCTSkipUnless(abs(games.frame.midY - favourites.frame.midY) < 10, "The tabs are in a sidebar.")
        games.tap()
        games.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.25, thenDragTo: favourites.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.75)
        XCTAssertTrue(app.navigationBars["즐겨찾기"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // 3D 리소스와 로컬 저장소를 준비하는 데 걸리는 시작 시간을 비교한다.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
