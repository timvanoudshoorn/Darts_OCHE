import SwiftUI

/// The three tabs, inside the one navigation stack that setup and games are
/// pushed onto, so the tab bar is gone while playing.
struct RootView: View {
    @StateObject private var router = AppRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            TabView {
                HomeView()
                    .tabItem { Label("Home", systemImage: "target") }
                PlayersView()
                    .tabItem { Label("Players", systemImage: "person.2.fill") }
                StatsView()
                    .tabItem { Label("Stats", systemImage: "chart.bar.fill") }
            }
            .tint(Theme.accent)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .modeSelect:
                    ModeSelectView()
                case .tournament:
                    TournamentView()
                case .setup(let mode):
                    SetupView(mode: mode)
                case .bullThrow(let mode, let config):
                    ThrowForBullView(mode: mode, config: config)
                case .pickStarter(let mode, let config):
                    PickStarterView(mode: mode, config: config)
                case .play(let mode, let config):
                    GameRouterView(mode: mode, config: config)
                        .id(config)
                case .daily:
                    DailyView()
                case .dailySetup(let challenge):
                    SetupView(mode: challenge.mode, daily: challenge)
                #if DEBUG
                case .screenshotGameOver:
                    ScreenshotRoute.gameOver()
                case .screenshotKillerLive:
                    ScreenshotRoute.killerLive()
                case .screenshotEvening:
                    ScreenshotRoute.eveningCard()
                case .screenshotEveningEnd:
                    ScreenshotRoute.eveningEnd()
                case .screenshotSessions:
                    ScreenshotRoute.pastSessions()
                #endif
                }
            }
        }
        .tint(Theme.textPrimary)
        .environmentObject(router)
        .preferredColorScheme(.dark)
        #if DEBUG
        .onAppear {
            if let name = UserDefaults.standard.string(forKey: "screenshotRoute"),
               let route = ScreenshotRoute.route(named: name) {
                router.path.append(route)
            }
        }
        #endif
    }
}

#Preview {
    RootView()
        .environmentObject(SettingsStore())
        .modelContainer(for: [PlayerProfile.self, MatchRecord.self], inMemory: true)
}
