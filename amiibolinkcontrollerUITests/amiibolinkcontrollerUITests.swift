//
//  amiibolinkcontrollerUITests.swift
//  amiibolinkcontrollerUITests
//
//  Created by ming on 11/30/26.
//

import XCTest

final class amiibolinkcontrollerUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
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
        XCTAssertFalse(app.staticTexts["Bluetooth is unavailable."].exists)
        if app.frame.width >= 750 {
            XCTAssertLessThan(connect.frame.midX, update.frame.midX)
        }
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
        server.typeText("example.com")
        XCTAssertTrue(download.isEnabled)
    }

    @MainActor
    func testSwipeLeftOffersEditingAndBundledBinReplacement() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["게임"].firstMatch.tap()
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
        editor.buttons["취소"].tap()
        XCTAssertTrue(row.exists)
    }

    @MainActor
    func testAddingDataRequiresBinFileEvenWithName() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()

        let enterApp = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(enterApp.waitForExistence(timeout: 8))
        enterApp.tap()
        app.buttons["게임"].firstMatch.tap()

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
    }

    @MainActor
    func testSelectingGameOpensAmiiboDetails() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let enterApp = app.buttons["연결하지 않고 앱으로"]
        if enterApp.waitForExistence(timeout: 5) { enterApp.tap() }

        let gamesTab = app.buttons["게임"].firstMatch
        XCTAssertTrue(gamesTab.waitForExistence(timeout: 8))
        gamesTab.tap()

        let game = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "젤다의 전설 브레스 오브 더 와일드")).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 5))
        game.tap()

        let amiibo = app.staticTexts["링크 - 스카이워드 소드"]
        XCTAssertTrue(amiibo.waitForExistence(timeout: 5))
        if app.frame.width >= 750 {
            XCTAssertTrue(game.isHittable)
            XCTAssertGreaterThan(amiibo.frame.minX, game.frame.minX)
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
        let groupByGame = app.buttons["게임별"]
        if groupByGame.exists { groupByGame.tap() }

        let favouriteGame = app.buttons["젤다의 전설 브레스 오브 더 와일드"]
        XCTAssertTrue(favouriteGame.waitForExistence(timeout: 5))
        favouriteGame.tap()
        XCTAssertTrue(amiibo.waitForExistence(timeout: 5))
        if app.frame.width >= 750 {
            XCTAssertTrue(favouriteGame.isHittable)
            XCTAssertGreaterThan(amiibo.frame.minX, favouriteGame.frame.minX)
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

        chooseStartupScreen("게임")
        app.terminate()
        enterApp()
        XCTAssertTrue(app.navigationBars["게임"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLibraryTitlesAppearBesideTheirToolbarActions() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        skip.tap()

        app.buttons["게임"].firstMatch.tap()
        let gamesBar = app.navigationBars["게임"]
        let gamesTitle = gamesBar.staticTexts["게임"]
        let addGame = gamesBar.buttons["게임 추가"]
        XCTAssertTrue(gamesTitle.waitForExistence(timeout: 5), gamesBar.debugDescription)
        XCTAssertTrue(addGame.exists)
        XCTAssertLessThan(abs(gamesTitle.frame.midY - addGame.frame.midY), 15)

        app.buttons["즐겨찾기"].firstMatch.tap()
        let favouritesBar = app.navigationBars["즐겨찾기"]
        let favouritesTitle = favouritesBar.staticTexts["즐겨찾기"]
        let grouping = favouritesBar.buttons.matching(NSPredicate(format: "label IN %@", ["전체 목록", "게임별"])).firstMatch
        XCTAssertTrue(favouritesTitle.waitForExistence(timeout: 5), favouritesBar.debugDescription)
        XCTAssertTrue(grouping.exists)
        XCTAssertLessThan(abs(favouritesTitle.frame.midY - grouping.frame.midY), 15)
        grouping.tap()
        XCTAssertTrue(favouritesTitle.waitForExistence(timeout: 5), favouritesBar.debugDescription)
        XCTAssertTrue(grouping.exists)
        XCTAssertLessThan(abs(favouritesTitle.frame.midY - grouping.frame.midY), 15)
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
        let grouped = app.buttons["게임별"]
        let viewMode = app.buttons.matching(NSPredicate(format: "label IN %@", ["전체 목록", "게임별"])).firstMatch
        XCTAssertTrue(viewMode.waitForExistence(timeout: 8))
        let initialShowsListAction = list.exists
        viewMode.tap()
        let nextAction = initialShowsListAction ? grouped : list
        XCTAssertTrue(nextAction.waitForExistence(timeout: 3))
        nextAction.tap()
        XCTAssertTrue((initialShowsListAction ? list : grouped).waitForExistence(timeout: 3))
    }

    @MainActor
    func testNativeTabsOpenOneScopedSearchField() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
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
        XCTAssertEqual(favouritesSearch.placeholderValue, "즐겨찾기 데이터 검색")
        favouritesSearch.tap()
        favouritesSearch.typeText("Mii")
        XCTAssertFalse(app.staticTexts["미토피아"].exists)
        let closeSearch = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "Close", "취소", "닫기"])).firstMatch
        XCTAssertTrue(closeSearch.waitForExistence(timeout: 5))
        closeSearch.tap()

        app.buttons["설정"].tap()
        XCTAssertTrue(app.navigationBars["설정"].waitForExistence(timeout: 5))
        XCTAssertFalse(searchButton.exists)
        XCTAssertEqual(searchFields.count, 0)

        app.buttons["게임"].tap()
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()
        let searchField = searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        XCTAssertEqual(searchField.placeholderValue, "게임 또는 데이터 검색")
        XCTAssertEqual(searchFields.count, 1)
        searchField.tap()
        searchField.typeText("Mii")
        XCTAssertTrue(app.staticTexts["미토피아"].waitForExistence(timeout: 5))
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
