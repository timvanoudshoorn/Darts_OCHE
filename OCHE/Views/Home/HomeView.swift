import SwiftUI

/// The home screen: the board, one big button to start, a one-tap rematch of
/// the last game and every game mode as a tile.
struct HomeView: View {
    @EnvironmentObject private var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showSettings = false
    @State private var boardLanded = false
    @State private var lastPlayed: (mode: GameMode, snapshot: SetupMemory.Snapshot)? = nil

    /// Surfaced on the home footer so a freshly sideloaded build is provably
    /// the new one (reads CFBundleShortVersionString / CFBundleVersion).
    private var versionString: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) · build \(b)"
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView { menu }
        }
        .onAppear {
            lastPlayed = SetupMemory.lastPlayed()
            if reduceMotion {
                boardLanded = true
            } else {
                withAnimation(.spring(response: 0.9, dampingFraction: 0.75)) { boardLanded = true }
            }
        }
        .onChange(of: router.path.count) { _ in lastPlayed = SetupMemory.lastPlayed() }
        // "Delete All Stats and Players" also forgets the rematch.
        .sheet(isPresented: $showSettings, onDismiss: { lastPlayed = SetupMemory.lastPlayed() }) {
            SettingsSheet()
        }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack(spacing: 10) {
                Image("Logo")
                    .resizable()
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .accessibilityHidden(true)
                Text("OCHE")
                    .font(OcheFont.scoreDisplay(38))
                    .tracking(2)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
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

            heroBoard

            NavigationLink(value: Route.modeSelect) {
                Text("NEW GAME")
                    .font(OcheFont.heading(24))
                    .tracking(1)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                    .foregroundStyle(Theme.onAccent)
                    .shadow(color: Theme.accent.opacity(0.3), radius: 14, y: 6)
            }
            .buttonStyle(SquashButtonStyle())

            if let lastPlayed {
                rematchCard(lastPlayed.mode, lastPlayed.snapshot)
            }

            Text("Quick start")
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
                .padding(.top, Spacing.sm)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Self.tileOrder) { mode in
                    NavigationLink(value: Route.setup(mode)) {
                        ModeTile(mode: mode)
                    }
                    .buttonStyle(SquashButtonStyle())
                }
            }

            Text("OCHE · \(versionString)")
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.md)
    }

    /// The board, lit from behind. It spins into place when the app opens.
    private var heroBoard: some View {
        Dartboard()
            .frame(height: PlayerGridLayout.hasTallScreen ? 300 : 220)
            .overlay(Circle().strokeBorder(Theme.accent.opacity(0.55), lineWidth: 2).padding(-6))
            .shadow(color: .black.opacity(0.6), radius: 18, y: 12)
            .rotationEffect(.degrees(boardLanded ? 0 : -54))
            .scaleEffect(boardLanded ? 1 : 0.88)
            .background(
                Circle()
                    .fill(Theme.accent.opacity(0.22))
                    .blur(radius: 46)
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.sm)
            .accessibilityHidden(true)
    }

    /// 301/501 first: it is what most games are.
    private static let tileOrder: [GameMode] = [.standard, .cricket, .aroundTheClock, .countUp, .killer, .halveIt, .practice170]

    private func rematchCard(_ mode: GameMode, _ snapshot: SetupMemory.Snapshot) -> some View {
        let names = PlayerName.resolve(snapshot.names)
        let title = mode == .standard ? "\(snapshot.config.startingScore)" : mode.title

        return Button { rematch(mode, snapshot) } label: {
            HStack(spacing: Spacing.md) {
                HStack(spacing: -10) {
                    ForEach(Array(names.prefix(3).enumerated()), id: \.offset) { _, name in
                        PlayerAvatar(name: name, size: 36)
                    }
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text("Rematch \(title)")
                        .font(OcheFont.heading(20))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(names.joined(separator: " · "))
                        .font(OcheFont.body(13))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: Spacing.sm)

                Image(systemName: "arrow.clockwise")
                    .symbolFont(18, weight: .bold)
                    .foregroundStyle(Theme.accent)
            }
            .padding(Spacing.lg)
            .cardStyle(cornerRadius: Corner.xl)
        }
        .buttonStyle(SquashButtonStyle())
        .accessibilityLabel("Rematch: \(title), \(names.joined(separator: ", "))")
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
    RootView()
        .environmentObject(SettingsStore())
        .modelContainer(for: [PlayerProfile.self, MatchRecord.self], inMemory: true)
}
