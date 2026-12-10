enum StartupScreen: String {
    case favourites, games

    static let preferenceKey = "startupScreen"
    static let defaultValue: Self = .games
}
