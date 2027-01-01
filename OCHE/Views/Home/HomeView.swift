import SwiftUI
import SwiftData

/// The home screen, all on one screen: the board, the club's numbers, one big
/// button to start and a one-tap rematch of the last game.
struct HomeView: View {
    @EnvironmentObject private var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var profiles: [PlayerProfile]
    @Query private var matches: [MatchRecord]
    @State private var showSettings = false
    @State private var boardLanded = false
    @State private var lastPlayed: (mode: GameMode, snapshot: SetupMemory.Snapshot)? = nil
    @State private var unfinished: SavedMatch? = nil
    @State private var evening: Evening? = nil
    @State private var confirmEndEvening = false
    @State private var eveningResult: PastSession? = nil
    @Environment(\.modelContext) private var modelContext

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

            // Scrolls only when large text or a small phone needs it.
            FitOrScroll { menu }
        }
        .onAppear {
            reload()
            if reduceMotion {
                boardLanded = true
            } else {
                withAnimation(.spring(response: 0.9, dampingFraction: 0.75)) { boardLanded = true }
            }
        }
        .onChange(of: router.path.count) { _ in reload() }
        // "Delete All Stats and Players" also forgets the rematch.
        .sheet(isPresented: $showSettings, onDismiss: reload) {
            SettingsSheet()
        }
        .confirmationDialog("End this session?", isPresented: $confirmEndEvening, titleVisibility: .visible) {
            Button("End Session") {
                guard let evening else { return }
                let result = PastSession(evening: evening, games: evening.games(records: matches, unfinished: unfinished))
                // A session in which nothing was thrown is not worth keeping.
                if !result.standings.isEmpty { PastSession.add(result) }
                eveningResult = result
                Evening.clear()
                self.evening = nil
            }
            Button("Keep Playing", role: .cancel) {}
        }
        .fullScreenCover(item: $eveningResult) { result in
            EveningSummaryView(session: result) { eveningResult = nil }
        }
    }

    private func reload() {
        lastPlayed = SetupMemory.lastPlayed()
        unfinished = SavedMatch.load()
        evening = Evening.load()
    }

    private func standings(of evening: Evening) -> [EveningStanding] {
        evening.standings(records: matches, unfinished: unfinished)
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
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

            Spacer(minLength: 0)

            // During an evening the ranking takes the place of the board, so
            // everything still fits on one screen.
            if let evening {
                EveningCard(standings: standings(of: evening), start: evening.start) { confirmEndEvening = true }
            } else {
                heroBoard
            }

            Spacer(minLength: 0)

            if evening != nil {
                EmptyView()
            } else if matches.isEmpty {
                VStack(spacing: 2) {
                    Text("Nothing thrown yet")
                        .font(OcheFont.heading(26))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Start a game to fill the board.")
                        .font(OcheFont.body(15))
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity)
            } else {
                clubStats
            }

            NavigationLink(value: Route.modeSelect) {
                ActionKey(title: "NEW GAME", systemImage: "chevron.right", height: 60)
            }
            .buttonStyle(SquashButtonStyle())

            if evening == nil {
                Button {
                    Evening.start()
                    reload()
                } label: {
                    GhostKey(title: "NEW SESSION", height: 46)
                }
                .buttonStyle(SquashButtonStyle())
            }

            // An unfinished match takes the rematch's place, so the screen
            // stays the same height.
            if let unfinished {
                resumeCard(unfinished)
            } else if let lastPlayed {
                rematchCard(lastPlayed.mode, lastPlayed.snapshot)
            }

            Text("OCHE · \(versionString)")
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.sm)
    }

    /// The board, lit from behind, as large as the screen leaves room for. It
    /// spins into place when the app opens.
    private var heroBoard: some View {
        Dartboard()
            .shadow(color: .black.opacity(0.6), radius: 18, y: 12)
            .rotationEffect(.degrees(boardLanded ? 0 : -54))
            .scaleEffect(boardLanded ? 1 : 0.88)
            .background(
                Circle()
                    .fill(Theme.accent.opacity(0.12))
                    .blur(radius: 48)
            )
            .padding(18)
            .frame(minHeight: 190, idealHeight: 230, maxHeight: 370)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    /// Three numbers over everyone who plays on this phone.
    private var clubStats: some View {
        let best = profiles.map(\.bestCheckoutPoints).max() ?? 0
        return HStack(spacing: 0) {
            clubStat("\(matches.count)", matches.count == 1 ? "Match" : "Matches")
            statDivider
            clubStat("\(profiles.reduce(0) { $0 + $1.total180s })", "180s")
            statDivider
            clubStat(best > 0 ? "\(best)" : "—", "Best checkout")
        }
        .padding(.vertical, 10)
        .cardStyle(cornerRadius: Corner.xl)
    }

    private var statDivider: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(width: 1, height: 30)
    }

    private func clubStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(OcheFont.heading(24))
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(OcheFont.body(12))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func rematchCard(_ mode: GameMode, _ snapshot: SetupMemory.Snapshot) -> some View {
        let people = PlayerName.resolve(snapshot.names)
        let names = snapshot.config.botLevel == nil ? people : people + [DartBot.name]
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

    private func resumeCard(_ saved: SavedMatch) -> some View {
        let names = saved.config.players.map(\.name)
        let title = saved.mode == .standard ? "\(saved.config.startingScore)" : saved.mode.title

        return HStack(spacing: 0) {
            Button {
                var config = saved.config
                config.resumeID = saved.id
                router.path.append(Route.play(saved.mode, config))
            } label: {
                HStack(spacing: Spacing.md) {
                    Image(systemName: "play.circle.fill")
                        .symbolFont(32)
                        .foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Continue \(title)")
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
                }
                .padding(Spacing.lg)
                .contentShape(Rectangle())
            }
            .buttonStyle(SquashButtonStyle())

            Button {
                Evening.keepLegs(of: saved, in: modelContext)
                SavedMatch.clear()
                unfinished = nil
            } label: {
                Image(systemName: "xmark")
                    .symbolFont(14, weight: .bold)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 48, height: 48)
            }
            .accessibilityLabel("Delete the unfinished match")
        }
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: true, highlightColor: Theme.accent)
    }

    /// Starts the last game again without going through setup.
    private func rematch(_ mode: GameMode, _ snapshot: SetupMemory.Snapshot) {
        var config = snapshot.config
        let names = PlayerName.resolve(snapshot.names)
        config.seat(names, inputModes: names.map { PlayerPreferences.inputMode(for: $0) ?? .perDart })
        config.startMethod = snapshot.startMethod
        router.startMatch(mode: mode, config: config)
    }
}

#Preview {
    RootView()
        .environmentObject(SettingsStore())
        .modelContainer(for: [PlayerProfile.self, MatchRecord.self], inMemory: true)
}
