import SwiftUI

/// App entry screen: a one-tap rematch of the last game, every game mode as
/// a tile, and the way into Stats and Settings.
struct HomeView: View {
    @StateObject private var router = AppRouter()
    @State private var showSettings = false
    @State private var showStats = false
    @State private var lastPlayed: (mode: GameMode, snapshot: SetupMemory.Snapshot)? = nil

    /// Surfaced on the home footer so a freshly sideloaded build is provably
    /// the new one (reads CFBundleShortVersionString / CFBundleVersion).
    private var versionString: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) · build \(b)"
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            ZStack {
                AmbientBackground()

                ScrollView { menu }
            }
            .onAppear { lastPlayed = SetupMemory.lastPlayed() }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .modeSelect:
                    ModeSelectView()
                case .setup(let mode):
                    SetupView(mode: mode)
                case .bullThrow(let mode, let config):
                    ThrowForBullView(mode: mode, config: config)
                case .play(let mode, let config):
                    GameRouterView(mode: mode, config: config)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .tint(Theme.textPrimary)
            // "Delete All Stats and Players" also forgets the rematch.
            .sheet(isPresented: $showSettings, onDismiss: { lastPlayed = SetupMemory.lastPlayed() }) {
                SettingsSheet()
            }
            .sheet(isPresented: $showStats) {
                StatsView()
            }
        }
        .environmentObject(router)
        .preferredColorScheme(.dark)
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack {
                Text("DART MASTERS")
                    .font(OcheFont.scoreDisplay(34))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Spacing.sm)
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape.fill")
                        .symbolFont(17, weight: .bold)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.surface))
                        .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityLabel("Settings")
            }

            if let lastPlayed {
                rematchCard(lastPlayed.mode, lastPlayed.snapshot)
            }

            HStack {
                Text("Games")
                    .font(OcheFont.heading(20))
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(value: Route.modeSelect) {
                    Text("About the games")
                        .font(OcheFont.bodyBold(14))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(minHeight: 44)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Self.tileOrder) { mode in
                    NavigationLink(value: Route.setup(mode)) {
                        ModeTile(mode: mode)
                    }
                    .buttonStyle(SquashButtonStyle())
                }

                Button { showStats = true } label: {
                    Label("Stats", systemImage: "chart.bar.xaxis")
                        .font(OcheFont.heading(20))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 82)
                        .overlay(RoundedRectangle(cornerRadius: Corner.xl).strokeBorder(Color.white.opacity(0.12), lineWidth: 1.5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(SquashButtonStyle())
            }

            Text("DART MASTERS · \(versionString)")
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.md)
    }

    /// 301/501 first: it is what most games are.
    private static let tileOrder: [GameMode] = [.standard, .cricket, .aroundTheClock, .countUp, .killer, .halveIt, .practice170]

    private func rematchCard(_ mode: GameMode, _ snapshot: SetupMemory.Snapshot) -> some View {
        let names = PlayerName.resolve(snapshot.names)
        let title = mode == .standard ? "\(snapshot.config.startingScore)" : mode.title

        return VStack(alignment: .leading, spacing: Spacing.md) {
            Text("SAME AS LAST TIME")
                .font(OcheFont.label(13))
                .tracking(1)
                .foregroundStyle(Theme.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(OcheFont.scoreDisplay(mode == .standard ? 44 : 28))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .layoutPriority(1)
                Text(names.joined(separator: " · "))
                    .font(OcheFont.heading(20))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Button { rematch(mode, snapshot) } label: {
                Text("REMATCH")
                    .font(OcheFont.heading(21))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(RoundedRectangle(cornerRadius: Corner.lg).fill(Theme.accent))
                    .foregroundStyle(Theme.onAccent)
                    .shadow(color: Theme.accent.opacity(0.28), radius: 12, y: 6)
            }
            .buttonStyle(SquashButtonStyle())
            .accessibilityLabel("Rematch: \(title), \(names.joined(separator: ", "))")
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(cornerRadius: Corner.xxl)
    }

    /// Starts the last game again without going through setup.
    private func rematch(_ mode: GameMode, _ snapshot: SetupMemory.Snapshot) {
        var config = snapshot.config
        let names = PlayerName.resolve(snapshot.names)
        config.players = names.map { GamePlayer(name: $0) }
        config.playerInputModes = names.map { PlayerPreferences.inputMode(for: $0) ?? .perDart }
        if snapshot.throwForBull, names.count > 1 {
            router.path.append(Route.bullThrow(mode, config))
        } else {
            router.path.append(Route.play(mode, config))
        }
    }
}

/// A game mode on the home screen: its colour as a short strip, title and a
/// few words.
private struct ModeTile: View {
    let mode: GameMode

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(mode.accentColor)
                .frame(width: 28, height: 4)
            Spacer(minLength: Spacing.sm)
            Text(mode.title)
                .font(OcheFont.heading(19))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(mode.shortSubtitle)
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
        .cardStyle(cornerRadius: Corner.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(mode.title). \(mode.subtitle)")
    }
}

#Preview {
    HomeView()
        .environmentObject(SettingsStore())
}
