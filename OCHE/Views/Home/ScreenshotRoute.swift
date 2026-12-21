import SwiftUI

#if DEBUG
/// Lets the CI take screenshots of single screens: launching the debug build
/// with `-screenshotRoute <name>` jumps straight to that screen. Not part of
/// release builds.
enum ScreenshotRoute {
    static func route(named name: String) -> Route? {
        let players = [GamePlayer(name: "Tim"), GamePlayer(name: "Roan"), GamePlayer(name: "Sam")]
        var config = GameLaunchConfig()
        config.players = players
        switch name {
        case "modeSelect": return .modeSelect
        case "daily": return .daily
        case "barney": return .play(.barney, config)
        case "doubles": return .play(.doubles, config)
        case "trainer": return .play(.checkoutTrainer, config)
        case "killer": return .play(.killer, config)
        case "clock": return .play(.aroundTheClock, config)
        default: return nil
        }
    }
}
#endif
