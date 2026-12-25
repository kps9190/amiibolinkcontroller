import XCTest

final class amiibolinkcontrollerUITests: XCTestCase {

    override func setUpWithError() throws {
        // 화면 전환이 실패하면 그다음 화면의 요소를 조작하기 전에 테스트를 멈춘다.
        continueAfterFailure = false
    }

    @MainActor
    /// 모든 테스트에서 시스템 기본 언어와 무관하게 같은 언어·지역 설정으로 앱을 실행한다.
    func makeApp(language: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        return app
    }

    /// 검색과 수정 테스트에는 실행마다 독립적인 임시 보관함을 주입한다.
    /// 실제 배포 ZIP이나 사용자가 저장한 파일 없이도 같은 결과를 확인할 수 있다.
    @MainActor
    func appWithTestLibrary(language: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = makeApp(language: language, locale: locale)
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
}
