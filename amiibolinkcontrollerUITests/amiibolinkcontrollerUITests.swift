//
//  amiibolinkcontrollerUITests.swift
//  amiibolinkcontrollerUITests
//
//  Created by ming on 11/30/26.
//

import XCTest

final class amiibolinkcontrollerUITests: XCTestCase {

    override func setUpWithError() throws {
        // 화면 전환이 실패하면 그다음 화면의 요소를 조작하기 전에 테스트를 멈춘다.
        continueAfterFailure = false
    }

    @MainActor
    private func appWithTestLibrary() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        let binary = Data(repeating: 0, count: 540).base64EncodedString()
        app.launchEnvironment["UITEST_LIBRARY_JSON"] = """
        {
          "games": [
            {"id":"a","title":"젤다의 전설 브레스 오브 더 와일드","subtitle":""},
            {"id":"b","title":"젤다의 전설 티어스 오브 더 킹덤","subtitle":""},
            {"id":"c","title":"미토피아","alternateTitle":"Miitopia","subtitle":""}
          ],
          "tags": [
            {"id":"one","gameID":"a","title":"링크 - 시간의 오카리나","subtitle":""},
            {"id":"two","gameID":"a","title":"링크 - 스카이워드 소드","subtitle":""}
          ],
          "favourites": [],
          "files": {"one":"\(binary)","two":"\(binary)"}
        }
        """
        return app
    }

    @MainActor
    func testConnectionFailureCanRetryOrCancel() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
    func testEnglishFavouritesSearchPrompt() {
        let app = appWithTestLibrary()
        app.launchArguments = ["-AppleLanguages", "(en-GB)", "-AppleLocale", "en_GB"]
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
    func testEnglishUsesNeutralDeviceAndDataLabels() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        XCTAssertTrue(app.staticTexts["No device connected"].waitForExistence(timeout: 8))
        app.buttons["Continue Without Connecting"].tap()
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let connect = app.buttons["Connect Device"]
        let update = app.buttons["Update Data"]
        XCTAssertTrue(connect.waitForExistence(timeout: 5))
        XCTAssertTrue(update.exists)
        // 미국 지역 설정에서도 앱 자체 문구는 영국식 영어를 사용한다.
        XCTAssertTrue(app.descendants(matching: .any)["startupScreenPicker"].firstMatch.label.contains("Start-up Screen"))
        XCTAssertFalse(app.staticTexts["Bluetooth is unavailable."].exists)
        if app.frame.width >= 600 {
            XCTAssertTrue(connect.frame.maxX <= update.frame.minX || connect.frame.maxY <= update.frame.minY)
            let titleBar = app.navigationBars["Settings"]
            XCTAssertGreaterThanOrEqual(connect.frame.minY, titleBar.frame.maxY)
            let originalPosition = connect.frame.midY
            let leftColumn = app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.65))
            leftColumn.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.28)))
            XCTAssertEqual(connect.frame.midY, originalPosition, accuracy: 1)
        }
    }

    @MainActor
    func testPrivacyPolicyIsAvailableFromSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()

        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        skip.tap()
        app.buttons["설정"].firstMatch.tap()

        let legal = app.buttons["법적 정보"]
        if !legal.isHittable { app.collectionViews.firstMatch.swipeUp() }
        XCTAssertTrue(legal.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["GitHub"].firstMatch.exists)
        legal.tap()
        let policy = app.buttons["개인정보 처리방침"]
        XCTAssertTrue(policy.waitForExistence(timeout: 5))
        policy.tap()

        XCTAssertTrue(app.navigationBars["개인정보 처리방침"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["수집하는 정보"].exists)
    }

    @MainActor
    func testLegalInformationShowsBundledLicenseNotices() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]

        func openLicense(_ name: String, copyright: String) {
            app.launch()
            let skip = app.buttons["연결하지 않고 앱으로"]
            XCTAssertTrue(skip.waitForExistence(timeout: 8))
            skip.tap()
            app.buttons["설정"].firstMatch.tap()

            let legal = app.buttons["법적 정보"]
            if !legal.isHittable { app.collectionViews.firstMatch.swipeUp() }
            XCTAssertTrue(legal.waitForExistence(timeout: 5))
            legal.tap()

            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            row.tap()
            let notice = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", copyright)).firstMatch
            XCTAssertTrue(notice.waitForExistence(timeout: 5))
            app.terminate()
        }

        openLicense("ZIPFoundation", copyright: "Thomas Zoechling")
        openLicense("AmiiboLink & AmiLoop WebBluetooth", copyright: "Daniel Radtke")
    }

    @MainActor
    func testSettingsAlertNamesTheAction() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        skip.tap()
        app.buttons["설정"].firstMatch.tap()
        XCTAssertFalse(app.buttons["펌웨어 업데이트"].exists)
        app.buttons["기기 초기화"].tap()

        let alert = app.alerts["기기 초기화"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts["기기를 먼저 연결해 주세요."].exists)
    }

    @MainActor
    func testDataUpdateOffersServerAndZipFile() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["설정"].firstMatch.tap()
        app.buttons["데이터 업데이트"].tap()

        let server = app.textFields["서버 주소"]
        XCTAssertTrue(server.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ZIP 파일 선택"].exists)
        let download = app.buttons["서버에서 받기"]
        XCTAssertFalse(download.isEnabled)
        server.tap()
        server.typeText("http://example.com")
        XCTAssertTrue(download.isEnabled)
        download.tap()
        let error = app.alerts["오류"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.staticTexts["올바른 서버 주소를 입력하세요."].exists)
    }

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
    func testLandscapeLaunchShowsSkipWithoutScrolling() {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
    func testStartupScreenPreferenceAppliesOnNextLaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]

        func enterApp() {
            app.launch()
            let skip = app.buttons["연결하지 않고 앱으로"]
            XCTAssertTrue(skip.waitForExistence(timeout: 8))
            skip.tap()
        }

        func chooseStartupScreen(_ title: String) {
            app.buttons["설정"].firstMatch.tap()
            let picker = app.descendants(matching: .any)["startupScreenPicker"].firstMatch
            XCTAssertTrue(picker.waitForExistence(timeout: 5))
            picker.tap()
            app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch.tap()
            XCTAssertTrue(app.navigationBars["설정"].exists)
        }

        enterApp()
        chooseStartupScreen("즐겨찾기")
        app.terminate()
        enterApp()
        XCTAssertTrue(app.navigationBars["즐겨찾기"].waitForExistence(timeout: 5))

        chooseStartupScreen("목록")
        app.terminate()
        enterApp()
        XCTAssertTrue(app.navigationBars["목록"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFolderToolbarOpensCreateFolderDialog() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
        if app.keyboards.firstMatch.exists {
            let keyboardTop = app.keyboards.firstMatch.frame.minY
            XCTAssertLessThanOrEqual(source.frame.maxY, keyboardTop)
            XCTAssertLessThanOrEqual(field.frame.maxY, keyboardTop)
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

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
