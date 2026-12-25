/// 저장된 문자열은 다음 진입 시 MainTabState가 읽는다. 화면의 ‘목록’은 저장 키 games에 대응한다.
/// 탭 표시명만 바꿀 때는 case 이름과 preferenceKey를 유지한다.
enum StartupScreen: String {
    case favourites, games

    static let preferenceKey = "startupScreen"
    static let defaultValue: Self = .games
}
