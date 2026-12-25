import XCTest

extension amiibolinkcontrollerUITests {
    @MainActor
    func testSwipeLeftOffersEditingAndBinReplacement() {
        let app = appWithTestLibrary()
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["목록"].firstMatch.tap()
        let game = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "젤다의 전설 브레스 오브 더 와일드")).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 5))
        game.tap()
        let row = app.staticTexts["링크 - 시간의 오카리나"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        XCTAssertTrue(app.buttons["삭제"].exists)
        app.buttons["수정"].tap()

        let editor = app.navigationBars["데이터 수정"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["이름"].value as? String, "링크 - 시간의 오카리나")
        XCTAssertTrue(app.buttons["BIN 파일 변경"].exists)
        XCTAssertFalse(editor.buttons["저장"].isEnabled)
        app.staticTexts["폴더"].tap()
        let destination = app.buttons["젤다의 전설 티어스 오브 더 킹덤"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5))
        destination.tap()
        if !editor.waitForExistence(timeout: 2) {
            app.navigationBars["폴더"].buttons["데이터 수정"].tap()
        }
        XCTAssertTrue(editor.buttons["저장"].isEnabled)
        editor.buttons["취소"].tap()
        XCTAssertTrue(row.exists)
    }

    @MainActor
    func testAddingDataRequiresBinFileEvenWithName() {
        let app = appWithTestLibrary()
        app.launch()

        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["목록"].firstMatch.tap()

        let game = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "젤다의 전설 브레스 오브 더 와일드")).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 5))
        game.tap()
        let openAddForm = app.buttons["데이터 추가"]
        XCTAssertTrue(openAddForm.waitForExistence(timeout: 5))
        openAddForm.tap()

        let name = app.textFields["이름"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("New item")
        let save = app.navigationBars["데이터 추가"].buttons["추가"]
        XCTAssertTrue(save.exists)
        XCTAssertFalse(save.isEnabled)
        XCTAssertTrue(app.buttons["사진 선택"].exists)
    }

    @MainActor
    func testSelectingGameOpensAmiiboDetails() {
        XCUIDevice.shared.orientation = .portrait
        let app = appWithTestLibrary()
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        if enterApp.waitForExistence(timeout: 5) { enterApp.tap() }

        let gamesTab = app.buttons["목록"].firstMatch
        XCTAssertTrue(gamesTab.waitForExistence(timeout: 8))
        gamesTab.tap()

        let game = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "젤다의 전설 브레스 오브 더 와일드")).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 5))
        game.tap()

        let amiibo = app.staticTexts["링크 - 스카이워드 소드"]
        XCTAssertTrue(amiibo.waitForExistence(timeout: 5))
        if app.frame.width >= 600 {
            XCTAssertTrue(game.isHittable)
            XCTAssertTrue(amiibo.frame.minX >= game.frame.maxX || amiibo.frame.minY >= game.frame.maxY,
                          "선택한 폴더의 데이터는 오른쪽 또는 아래 패널에 표시되어야 합니다.")
        } else {
            let detailBar = app.navigationBars["젤다의 전설 브레스 오브 더 와일드"]
            XCTAssertTrue(detailBar.waitForExistence(timeout: 5))
            let back = app.buttons["BackButton"]
            if back.isHittable {
                back.tap()
            } else {
                detailBar.buttons.firstMatch.tap()
            }
            XCTAssertTrue(app.navigationBars["목록"].waitForExistence(timeout: 5))
            XCTAssertTrue(game.isHittable)
            game.tap()
            XCTAssertTrue(amiibo.waitForExistence(timeout: 5))
        }

        amiibo.swipeLeft()
        let delete = app.buttons["삭제"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        delete.tap()
        let deletePrompt = app.alerts["데이터를 삭제할까요?"]
        XCTAssertTrue(deletePrompt.waitForExistence(timeout: 3))
        deletePrompt.buttons["취소"].tap()

        amiibo.swipeRight()
        let addFavourite = app.buttons["즐겨찾기 추가"]
        if addFavourite.exists {
            addFavourite.tap()
        } else {
            XCTAssertTrue(app.buttons["즐겨찾기 해제"].exists)
        }
        app.buttons["즐겨찾기"].firstMatch.tap()
        let groupByGame = app.buttons["폴더별"]
        if groupByGame.exists { groupByGame.tap() }

        let favouriteGame = app.buttons["젤다의 전설 브레스 오브 더 와일드"]
        XCTAssertTrue(favouriteGame.waitForExistence(timeout: 5))
        favouriteGame.tap()
        XCTAssertTrue(amiibo.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["태그 파일 연결됨"].exists)
        if app.frame.width >= 600 {
            XCTAssertTrue(favouriteGame.isHittable)
            XCTAssertTrue(amiibo.frame.minX >= favouriteGame.frame.maxX || amiibo.frame.minY >= favouriteGame.frame.maxY,
                          "선택한 폴더의 데이터는 오른쪽 또는 아래 패널에 표시되어야 합니다.")
        }
        XCTAssertFalse(app.buttons["데이터 추가"].exists)
    }

    @MainActor
    func testFolderToolbarOpensCreateFolderDialog() {
        let app = makeApp()
        app.launch()
        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        skip.tap()

        app.buttons["목록"].firstMatch.tap()
        let addGame = app.buttons["폴더 생성"].firstMatch
        XCTAssertTrue(app.navigationBars["목록"].waitForExistence(timeout: 5))
        XCTAssertTrue(addGame.waitForExistence(timeout: 5))
        addGame.tap()
        let editor = app.navigationBars["폴더 생성"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["이름"].exists)
        XCTAssertTrue(app.buttons["사진 선택"].exists)
        XCTAssertTrue(editor.buttons["생성"].exists)
        editor.buttons["취소"].tap()
    }

    @MainActor
    func testFavouriteViewModeTogglesWithOneTap() {
        let app = makeApp()
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["즐겨찾기"].firstMatch.tap()

        let list = app.buttons["전체 목록"]
        let grouped = app.buttons["폴더별"]
        let viewMode = app.buttons.matching(NSPredicate(format: "label IN %@", ["전체 목록", "폴더별"])).firstMatch
        XCTAssertTrue(viewMode.waitForExistence(timeout: 8))
        let initialShowsListAction = list.exists
        viewMode.tap()
        let nextAction = initialShowsListAction ? grouped : list
        XCTAssertTrue(nextAction.waitForExistence(timeout: 3))
        nextAction.tap()
        XCTAssertTrue((initialShowsListAction ? list : grouped).waitForExistence(timeout: 3))
    }
}
