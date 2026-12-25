import XCTest

extension amiibolinkcontrollerUITests {
    @MainActor
    func testCatalogResetRequiresConfirmation() {
        // 테스트 전용 JSON을 사용해 개인 보관함을 건드리지 않는다.
        let app = appWithTestLibrary()
        app.launch()
        let skip = app.buttons["연결하지 않고 앱으로"]
        XCTAssertTrue(skip.waitForExistence(timeout: 12))
        skip.tap()
        let list = app.buttons["목록"].firstMatch
        let settings = app.buttons["설정"].firstMatch
        let folder = app.buttons["미토피아"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        list.tap()
        XCTAssertTrue(folder.waitForExistence(timeout: 5))
        settings.tap()
        let reset = app.buttons["카탈로그 초기화"]
        let confirmation = app.alerts["앱 카탈로그를 초기화할까요?"]
        reset.tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["취소"].tap()
        list.tap()
        XCTAssertTrue(folder.waitForExistence(timeout: 5))
        settings.tap()
        reset.tap()
        confirmation.buttons["모두 삭제"].tap()
        let done = app.staticTexts["카탈로그를 초기화했습니다."]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        list.tap()
        XCTAssertTrue(app.buttons["폴더 생성"].waitForExistence(timeout: 5))
        XCTAssertFalse(folder.exists)
    }

    @MainActor
    func testEnglishUsesNeutralDeviceAndDataLabels() {
        let app = makeApp(language: "en", locale: "en_US")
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
        let app = makeApp()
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
        let app = makeApp()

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
        let app = makeApp()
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
        let app = makeApp()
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
    func testStartupScreenPreferenceAppliesOnNextLaunch() {
        let app = makeApp()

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
}
