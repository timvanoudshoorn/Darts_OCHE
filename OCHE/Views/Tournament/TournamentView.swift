import SwiftUI
import SwiftData

/// Sets up a knockout tournament, then shows its bracket until there is a
/// champion. Fits one screen.
struct TournamentView: View {
    @EnvironmentObject private var router: AppRouter
    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]

    @State private var names = ["", "", "", ""]
    @State private var startingScore = 501
    @State private var legs = 1
    @State private var confirmEnd = false
    @State private var askWhoStarts = false

    var body: some View {
        ZStack {
            AmbientBackground()

            if let tournament = router.tournament {
                FitOrScroll { bracket(tournament) }
            } else {
                ScrollView { setup }
                    .safeAreaInset(edge: .bottom) {
                        bigButton("START TOURNAMENT", action: start)
                            .padding(.horizontal, Spacing.xl)
                            .padding(.vertical, Spacing.sm)
                            .background(Theme.background.opacity(0.92))
                    }
            }
        }
        .navigationTitle("Tournament")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            if let tournament = router.tournament, tournament.champion == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("End") { confirmEnd = true }
                }
            }
        }
        .confirmationDialog("End this tournament?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End Tournament", role: .destructive) { router.tournament = nil }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The bracket is thrown away. Matches already played stay in your stats.")
        }
    }

    // MARK: Setup

    private var setup: some View {
        VStack(alignment: .leading, spacing: 14) {
            Stepper(value: playerCount, in: Tournament.playerRange) {
                Text("\(names.count) players")
                    .font(OcheFont.heading(22))
                    .foregroundStyle(Theme.textPrimary)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(names.indices, id: \.self) { i in
                    HStack(spacing: 8) {
                        PlayerAvatar(name: PlayerName.clean(names[i]).isEmpty ? "\(i + 1)" : names[i], size: 28)
                        TextField("Player \(i + 1)", text: nameBinding(i))
                            .font(OcheFont.body(16))
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 48)
                    .cardStyle(cornerRadius: Corner.md)
                }
            }

            if !suggestions.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(suggestions, id: \.self) { name in
                        Button { add(name) } label: {
                            HStack(spacing: 6) {
                                PlayerAvatar(name: name, size: 24)
                                Text(name)
                                    .font(OcheFont.bodyBold(14))
                                    .lineLimit(1)
                            }
                            .padding(.leading, 8)
                            .padding(.trailing, 12)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Theme.surface))
                            .foregroundStyle(Theme.textPrimary)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .accessibilityLabel("Add \(name)")
                    }
                }
            }

            Picker("Starting score", selection: $startingScore) {
                Text("301").tag(301)
                Text("501").tag(501)
            }
            .pickerStyle(.segmented)

            Picker("Legs", selection: $legs) {
                Text("1 leg").tag(1)
                Text("First to 2").tag(2)
                Text("First to 3").tag(3)
            }
            .pickerStyle(.segmented)

            Text("The draw is random. Lose a match and you are out.")
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.sm)
    }

    private var playerCount: Binding<Int> {
        Binding(
            get: { names.count },
            set: { count in
                while names.count < count { names.append("") }
                if names.count > count { names.removeLast(names.count - count) }
            }
        )
    }

    private func nameBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { index < names.count ? names[index] : "" },
            set: { value in
                guard index < names.count else { return }
                names[index] = String(value.prefix(PlayerName.maxLength))
            }
        )
    }

    /// Saved players who are not entered yet.
    private var suggestions: [String] {
        let entered = Set(names.map(PlayerName.key))
        return profiles
            .map(\.name)
            .filter { !PlayerName.isPlaceholder($0) && !entered.contains(PlayerName.key($0)) }
            .prefix(8)
            .map { $0 }
    }

    private func add(_ name: String) {
        if let empty = names.firstIndex(where: { PlayerName.clean($0).isEmpty }) {
            names[empty] = name
        } else if names.count < Tournament.playerRange.upperBound {
            names.append(name)
        }
    }

    private func start() {
        router.tournament = Tournament(
            players: PlayerName.resolve(names).shuffled(),
            startingScore: startingScore,
            legs: legs
        )
    }

    // MARK: Bracket

    private func bracket(_ tournament: Tournament) -> some View {
        let next = tournament.nextMatchID
        return VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(tournament.rounds.indices, id: \.self) { r in
                    VStack(spacing: 8) {
                        Text(tournament.roundName(r).uppercased())
                            .font(OcheFont.label(12))
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        VStack(spacing: 0) {
                            ForEach(tournament.rounds[r].indices, id: \.self) { i in
                                Spacer(minLength: 6)
                                matchBox(tournament.rounds[r][i], isNext: next == r * 100 + i, isBye: r == 0)
                                Spacer(minLength: 6)
                            }
                        }
                        .frame(height: 340)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            Spacer(minLength: 0)

            if let champion = tournament.champion {
                VStack(spacing: 4) {
                    PlayerAvatar(name: champion, size: 64)
                    Text("CHAMPION")
                        .font(OcheFont.label(13))
                        .tracking(3)
                        .foregroundStyle(Theme.textSecondary)
                    Text(champion.uppercased())
                        .font(OcheFont.scoreDisplay(48))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                }
                .accessibilityElement(children: .combine)
                bigButton("NEW TOURNAMENT") { router.tournament = nil }
            } else if let next, let match = tournament.match(next), let a = match.a, let b = match.b {
                Text("Next: \(a) vs \(b)")
                    .font(OcheFont.heading(22))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                bigButton("PLAY MATCH") { askWhoStarts = true }
                    .confirmationDialog("Who throws first?", isPresented: $askWhoStarts, titleVisibility: .visible) {
                        ForEach([StartMethod.bullOff, .coinToss, .random], id: \.self) { method in
                            Button(method.title) { play(tournament, id: next, a: a, b: b, start: method) }
                        }
                        Button("Cancel", role: .cancel) {}
                    }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, Spacing.md)
    }

    private func matchBox(_ match: Tournament.Match, isNext: Bool, isBye: Bool) -> some View {
        // Only in the first round is a missing opponent a free pass.
        let empty = isBye && match.winner != nil ? "No opponent" : "?"
        return VStack(alignment: .leading, spacing: 0) {
            slot(match.a, winner: match.winner, empty: "?")
            Divider().overlay(Theme.stroke)
            slot(match.b, winner: match.winner, empty: empty)
        }
        .cardStyle(cornerRadius: Corner.md, isHighlighted: isNext, highlightColor: Theme.accent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(match.a ?? "unknown") against \(match.b ?? "unknown")\(match.winner.map { ", won by \($0)" } ?? "")")
    }

    private func slot(_ name: String?, winner: String?, empty: String) -> some View {
        let won = name != nil && name == winner
        let lost = name != nil && winner != nil && !won
        return Text(name ?? empty)
            .font(OcheFont.bodyBold(14))
            .foregroundStyle(won ? Theme.accent : (name == nil || lost ? Theme.textTertiary : Theme.textPrimary))
            .strikethrough(lost)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .padding(.horizontal, 8)
    }

    private func play(_ tournament: Tournament, id: Int, a: String, b: String, start: StartMethod) {
        var config = GameLaunchConfig()
        config.startingScore = tournament.startingScore
        config.legsToWin = tournament.legs
        config.tournamentMatch = id
        config.seat([a, b], inputModes: [a, b].map { PlayerPreferences.inputMode(for: $0) ?? .perDart })
        config.startMethod = start
        router.startMatch(mode: .standard, config: config)
    }

    private func bigButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(OcheFont.heading(21))
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                .foregroundStyle(Theme.onAccent)
        }
        .buttonStyle(SquashButtonStyle())
    }
}
