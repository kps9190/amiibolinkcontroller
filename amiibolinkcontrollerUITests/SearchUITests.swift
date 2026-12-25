import XCTest

extension amiibolinkcontrollerUITests {
    @MainActor
    func testEnglishFavouritesSearchPrompt() {
        let app = appWithTestLibrary(language: "en-GB", locale: "en_GB")
        app.launch()
        let enter = app.buttons["Continue Without Connecting"]
        XCTAssertTrue(enter.waitForExistence(timeout: 12))
        enter.tap()
        app.buttons["Favourites"].firstMatch.tap()
        app.buttons["Search"].firstMatch.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.placeholderValue, "Search Favourites")
        XCTAssertTrue(app.staticTexts["Search Favourites"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testFocusedSearchFollowsHeightChanges() throws {
        // 경첩 제어가 없는 시뮬레이터에서도 검색을 닫지 않고 사용 가능 높이를 바꾼다.
        let device = XCUIDevice.shared
        let original = device.orientation
        defer { device.orientation = original }
        device.orientation = .portrait
        let app = appWithTestLibrary()
        app.launchEnvironment["UITEST_FOLD_Y"] = "190"
        app.launch()
        let enter = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enter.waitForExistence(timeout: 12))
        enter.tap()
        app.buttons["즐겨찾기"].firstMatch.tap()
        app.buttons.matching(NSPredicate(format: "label IN %@", ["검색", "Search"])).firstMatch.tap()
        let field = app.descendants(matching: .any)["search.query"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("Mii")
        let keyboard = app.keyboards.firstMatch
        try XCTSkipUnless(keyboard.waitForExistence(timeout: 5), "소프트웨어 키보드가 필요합니다.")
        let source = app.buttons["search.source"]
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
        let portraitBottom = source.frame.maxY
        XCTAssertLessThanOrEqual(portraitBottom, keyboard.frame.minY)
        device.orientation = .landscapeLeft
        XCTAssertLessThan(source.frame.maxY, portraitBottom)
        device.orientation = .portrait
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        XCTAssertEqual(source.frame.maxY, portraitBottom, accuracy: 2)
        XCTAssertEqual(source.label, "즐겨찾기")
        field.typeText("t")
        XCTAssertEqual(field.value as? String, "Miit")
    }

    @MainActor
    func testStackedSearchBar() {
        let app = appWithTestLibrary()
        // Duo 세로 화면의 접힘 선(475.5pt)을 10pt 폭의 가상 영역으로 재현한다.
        app.launchEnvironment["UITEST_FOLD_Y"] = "470.5"
        app.launch()
        let enter = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enter.waitForExistence(timeout: 8))
        enter.tap()

        let search = app.buttons.matching(NSPredicate(format: "label IN %@", ["검색", "Search"])).firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        let source = app.buttons["search.source"]
        let field = app.descendants(matching: .any)["search.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Mii")
        let result = app.staticTexts["미토피아"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        // 접힘 선의 위치와 무관하게 펼친 세로 화면과 같은 크기의 검색창을 사용한다.
        XCTAssertLessThan(result.frame.maxY, field.frame.minY)
        XCTAssertEqual(source.frame.height, 48, accuracy: 1)
        XCTAssertEqual(source.frame.midY, field.frame.midY, accuracy: 5)
        let keyboard = app.keyboards.firstMatch
        if keyboard.exists {
            // XCUI가 추천 단어 영역(44pt)을 키보드 프레임에서 제외하는 경우도 있다.
            func checkDocked() {
                let gap = keyboard.frame.minY - source.frame.maxY
                XCTAssertTrue(abs(gap - 8) <= 2 || abs(gap - 52) <= 2, "검색바와 키보드 간격 \(gap)pt")
                XCTAssertLessThanOrEqual(field.frame.maxY, keyboard.frame.minY)
                XCTAssertEqual(source.frame.midY, field.frame.midY, accuracy: 5)
                XCTAssertEqual(field.value as? String, "Mii")
            }
            checkDocked()
            field.typeText("\n")
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
            XCTAssertGreaterThan(source.frame.maxY, app.frame.maxY - 70)
            field.tap()
            XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
            checkDocked()
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
        // 길게만 누르면 현재 탭 그대로 닫히고, 위로 밀어 떼면 손끝의 탭으로 바뀐다.
        source.tap()
        XCTAssertTrue(source.exists)
        XCTAssertEqual(source.label, "목록")
        source.press(forDuration: 1.2)
        XCTAssertTrue(source.waitForExistence(timeout: 2))
        XCTAssertEqual(source.label, "목록")
        let start = source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.45, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -100)))
        XCTAssertTrue(source.wait(for: \.label, toEqual: "즐겨찾기", timeout: 5))
        XCTAssertEqual(source.frame.height, 48, accuracy: 1)
        XCTAssertEqual(field.value as? String, "Mii")
        app.buttons["닫기"].tap()
        XCTAssertTrue(app.navigationBars["즐겨찾기"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testWideSearchBar() {
        let app = appWithTestLibrary()
        app.launchEnvironment["UITEST_VERTICAL_FOLD"] = "1"
        app.launch()
        let enter = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enter.waitForExistence(timeout: 8))
        enter.tap()

        let search = app.buttons.matching(NSPredicate(format: "label IN %@", ["검색", "Search"])).firstMatch
        let source = app.buttons["search.source"]
        let field = app.descendants(matching: .any)["search.query"]
        for title in ["즐겨찾기", "목록"] {
            app.buttons[title].firstMatch.tap()
            XCTAssertTrue(search.waitForExistence(timeout: 5))
            search.tap()
            XCTAssertTrue(source.waitForExistence(timeout: 5))
            XCTAssertEqual(source.label, title)
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText("Mii")
            let screen = app.frame
            XCTAssertLessThan(source.frame.midX, screen.minX + screen.width * 0.25)
            XCTAssertLessThan(field.frame.minX, screen.midX)
            XCTAssertGreaterThan(field.frame.maxX, screen.midX)
            XCTAssertEqual(field.frame.midY, source.frame.midY, accuracy: 5)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = title
            shot.lifetime = .keepAlways
            add(shot)
            let destination = title == "즐겨찾기" ? "목록" : "즐겨찾기"
            // 한 번의 길게 누르기와 드래그로 가운데 목록 또는 맨 위 즐겨찾기를 선택한다.
            let start = source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let end = start.withOffset(CGVector(dx: 0, dy: destination == "목록" ? -52 : -100))
            start.press(forDuration: 0.45, thenDragTo: end)
            XCTAssertTrue(source.wait(for: \.label, toEqual: destination, timeout: 5))
            XCTAssertEqual(field.value as? String, "Mii")
            let result = app.staticTexts["미토피아"].firstMatch
            if destination == "목록" {
                XCTAssertTrue(result.waitForExistence(timeout: 5))
                app.buttons["닫기"].tap()
                XCTAssertTrue(app.navigationBars["목록"].waitForExistence(timeout: 5))
            } else {
                XCTAssertTrue(result.waitForNonExistence(timeout: 5))
                let origin = source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                origin.press(forDuration: 0.45, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: -16)))
                XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5))
            }
            XCTAssertFalse(source.exists)
        }
    }

    @MainActor
    func testNativeTabsOpenOneScopedSearchField() {
        let app = appWithTestLibrary()
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["즐겨찾기"].firstMatch.tap()

        let searchButton = app.buttons.matching(NSPredicate(format: "label IN %@", ["검색", "Search"])).firstMatch
        let searchFields = app.searchFields
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        XCTAssertEqual(searchFields.count, 0)

        searchButton.tap()
        let favouritesSearch = searchFields.firstMatch
        XCTAssertTrue(favouritesSearch.waitForExistence(timeout: 5))
        XCTAssertEqual(searchFields.count, 1)
        XCTAssertEqual(favouritesSearch.placeholderValue, "즐겨찾기 검색")
        favouritesSearch.tap()
        favouritesSearch.typeText("Mii")
        XCTAssertEqual(searchFields.count, 1)
        // 폴더 행은 접근성 설정에 따라 텍스트 또는 버튼으로 노출될 수 있다.
        let folderResult = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ AND elementType IN %@", "미토피아",
                        [XCUIElement.ElementType.staticText.rawValue, XCUIElement.ElementType.button.rawValue])
        ).firstMatch
        XCTAssertFalse(folderResult.exists)
        let closeSearch = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "Close", "취소", "닫기"])).firstMatch
        XCTAssertTrue(closeSearch.waitForExistence(timeout: 5))
        closeSearch.tap()

        // 키보드와 검색창이 닫히는 동안에는 탭이 보여도 누를 수 없다.
        let settings = app.buttons["설정"]
        XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5))
        XCTAssertFalse(searchButton.exists)
        XCTAssertEqual(searchFields.count, 0)

        app.buttons["목록"].tap()
        XCTAssertTrue(app.navigationBars["목록"].waitForExistence(timeout: 5))
        app.swipeUp()
        app.buttons["즐겨찾기"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["즐겨찾기"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["목록"].exists)
        app.buttons["목록"].tap()
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()
        let searchField = searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        XCTAssertEqual(searchField.placeholderValue, "폴더 또는 데이터 검색")
        XCTAssertEqual(searchFields.count, 1)
        searchField.tap()
        searchField.typeText("Mii")
        XCTAssertTrue(folderResult.waitForExistence(timeout: 5))
        XCTAssertEqual(searchFields.count, 1)
        XCTAssertFalse(app.buttons["기기 연결"].exists)
    }
}
