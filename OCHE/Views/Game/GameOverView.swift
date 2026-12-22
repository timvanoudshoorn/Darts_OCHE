import SwiftUI
import SwiftData

/// Shared end-of-match summary: winner, per-player stats (computed fresh from
/// the dart log so Undo/edits are always reflected accurately), and actions
/// to play again or return home. Persists a `MatchRecord` and folds the
/// result into each player's `PlayerProfile` on appear.
struct GameOverView: View {
    let mode: GameMode
    let players: [GamePlayer]
    let winnerIndex: Int?
    let dartLog: [DartLogEntry]
    /// Optional extra line per player (e.g. "0 remaining", "Lives: 3").
    var extraInfo: (Int) -> String? = { _ in nil }
    var winnerNote: String? = nil
    /// For modes where the darts statistics say nothing: the numbers to show
    /// for a player instead.
    var statTiles: ((Int) -> [(String, String)])? = nil

    /// If `nil`, the default behavior (via `AppRouter`) is used: "Play Again"
    /// pushes a fresh match with `config`, "Home" pops to root.
    var onPlayAgain: (() -> Void)? = nil
    var onHome: (() -> Void)? = nil
    /// Goes back into the match with the last dart taken back, for when the
    /// winning dart was entered wrong. `nil` hides the button.
    var onUndo: (() -> Void)? = nil
    var config: GameLaunchConfig

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var router: AppRouter
    @State private var saved = false
    /// What saving this result changed, so Undo can take it back.
    @State private var savedRecord: MatchRecord? = nil
    @State private var changedProfiles: [(profile: PlayerProfile, before: PlayerProfile.Totals?)] = []
    @State private var tournamentBefore: Tournament? = nil
    @State private var revealed = false
    /// Which player's stats the tabs currently show (defaults to the winner).
    @State private var selected: Int? = nil
    /// The result as a picture, made once when the screen appears.
    @State private var shareImage: UIImage? = nil
    @Query private var profiles: [PlayerProfile]
    @Query private var matches: [MatchRecord]

    private var stats: [MatchStatistics] {
        players.indices.map { MatchStatistics.compute(from: dartLog, playerIndex: $0) }
    }

    private var rankedIndices: [Int] {
        let all = stats   // computed once, not once per comparison
        return players.indices.sorted { a, b in
            if a == winnerIndex { return true }
            if b == winnerIndex { return false }
            return all[a].threeDartAverage > all[b].threeDartAverage
        }
    }

    /// A finished multi-player match without a single winner (a shared top
    /// score in Count-Up or Halve-It). The 170 drill never has a winner.
    private var isDraw: Bool {
        winnerIndex == nil && !mode.isPractice && players.count > 1
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            // One screen: winner on top, one tab per player for the stats,
            // actions at the bottom. Scrolls only when large text needs it.
            FitOrScroll { page }

            if winnerIndex != nil || drillDarts != nil {
                ConfettiBurst()
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topLeading) {
            if onUndo != nil {
                Button(action: undo) {
                    Image(systemName: "arrow.uturn.backward")
                        .symbolFont(16, weight: .bold)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.surface))
                        .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1.5))
                        .foregroundStyle(Theme.textPrimary)
                }
                .buttonStyle(SquashButtonStyle())
                .padding(.leading, Spacing.lg)
                .padding(.top, Spacing.sm)
                .accessibilityLabel("Undo the last dart and go back to the match")
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            saveResult()
            if let id = config.tournamentMatch, let winnerIndex {
                if tournamentBefore == nil { tournamentBefore = router.tournament }
                router.tournament?.report(id, winner: players[winnerIndex].name)
            }
            if shareImage == nil { shareImage = shareCard.render() }
            withAnimation(Motion.bounce) {
                revealed = true
            }
        }
    }

    /// Header, player tabs, the chosen player's stats and the actions.
    private var page: some View {
        VStack(spacing: 10) {
            header

            // A new record is the bigger news than the all-time score.
            if let record = recordLine {
                Label(record, systemImage: "star.fill")
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
            } else if let line = rivalryLine {
                Text(line)
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if let line = challengeLine {
                Label(line, systemImage: "flag.checkered")
                    .font(OcheFont.bodyBold(14))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
            }

            if players.count > 1 {
                playerTabs
            }

            playerStatsCard(selected ?? rankedIndices.first ?? 0)

            // Up to 4 rows; more would push the buttons off the screen.
            if mode == .standard, (2...4).contains(players.count) {
                averageComparison
            }

            awardsRow

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                // A tournament match has one way on: back to the bracket.
                if config.tournamentMatch == nil {
                    Button(action: { (onHome ?? defaultHome)() }) {
                        Text("HOME")
                            .font(OcheFont.heading(18))
                            .frame(width: 90)
                            .frame(minHeight: 54)
                            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: Corner.xl).strokeBorder(Theme.stroke, lineWidth: 1))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                if let shareImage {
                    ShareLink(
                        item: Image(uiImage: shareImage),
                        preview: SharePreview("OCHE result", image: Image(uiImage: shareImage))
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .symbolFont(19, weight: .bold)
                            .frame(width: 58)
                            .frame(minHeight: 54)
                            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: Corner.xl).strokeBorder(Theme.stroke, lineWidth: 1))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .accessibilityLabel("Share result")
                }
                Button {
                    if config.tournamentMatch != nil {
                        if !router.path.isEmpty { router.path.removeLast() }
                    } else {
                        (onPlayAgain ?? defaultPlayAgain)()
                    }
                } label: {
                    Text(config.tournamentMatch != nil ? "TO THE BRACKET" : "REMATCH")
                        .font(OcheFont.heading(20))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                        .foregroundStyle(Color.black)
                }
            }
            .buttonStyle(SquashButtonStyle())
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.top, 8)
        .padding(.bottom, Spacing.md)
    }

    /// The winner's face and name, big and centred.
    private var header: some View {
        VStack(spacing: 0) {
            Text(drillDarts != nil ? "170 CHECKED OUT" : (winnerIndex != nil ? "WINNER" : (isDraw ? "RESULT" : "SESSION COMPLETE")))
                .font(OcheFont.label(14))
                .tracking(3)
                .foregroundStyle(Theme.textSecondary)
            if let drillDarts {
                Text("\(drillDarts) DARTS")
                    .font(OcheFont.scoreDisplay(68))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(drillNote)
                    .font(OcheFont.body(15))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            } else if let winnerIndex {
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [Theme.accent.opacity(0.35), .clear], center: .center, startRadius: 20, endRadius: 90))
                        .frame(width: 150, height: 150)
                    Circle()
                        .strokeBorder(Theme.accent, lineWidth: 3)
                        .frame(width: 92, height: 92)
                    PlayerAvatar(name: players[winnerIndex].name, size: 82)
                    Image(systemName: "crown.fill")
                        .symbolFont(22, weight: .bold)
                        .foregroundStyle(Theme.accent)
                        .offset(y: -60)
                        .shadow(color: Theme.accent.opacity(0.6), radius: 8)
                }
                .frame(height: 124)
                .padding(.top, 12)
                .scaleEffect(revealed ? 1 : 0.7)
                .opacity(revealed ? 1 : 0)
                Text(players[winnerIndex].name.uppercased())
                    .font(OcheFont.scoreDisplay(68))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .shadow(color: Theme.accent.opacity(0.45), radius: 22)
                    .scaleEffect(revealed ? 1 : 0.6)
                    .opacity(revealed ? 1 : 0)
                    .accessibilityLabel("Winner: \(players[winnerIndex].name)")
                if let winnerNote {
                    Text(winnerNote)
                        .font(OcheFont.body(14))
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                Text(isDraw ? "DRAW" : "NO RESULT")
                    .font(OcheFont.scoreDisplay(48))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// How many darts the team needed, once the 170 drill is finished.
    private var drillDarts: Int? {
        mode == .practice170 && dartLog.last?.isCheckoutHit == true ? dartLog.count : nil
    }

    /// Who hit the double, and how it compares with the best so far.
    private var drillNote: String {
        let hitter = dartLog.last.map { players[$0.playerIndex].name } ?? ""
        let earlier = matches
            .filter { $0.mode == .practice170 && $0.id != savedRecord?.id }
            .compactMap { FinishStats.drillDarts($0.dartLog) }
            .min()
        guard let earlier, let drillDarts else { return "\(hitter) hit the double" }
        let verdict = drillDarts < earlier ? "New best, it was \(earlier)" : "Best so far: \(earlier)"
        return "\(hitter) hit the double. \(verdict)"
    }

    /// 3-dart averages next to each other as bars. Only for 301/501, the one
    /// mode where an average says who played better.
    private var averageComparison: some View {
        let all = stats
        let best = max(all.map(\.threeDartAverage).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 6) {
            Text("3-DART AVERAGE")
                .font(OcheFont.label(13))
                .tracking(1)
                .foregroundStyle(Theme.textSecondary)
            ForEach(rankedIndices, id: \.self) { i in
                HStack(spacing: 10) {
                    Text(players[i].name)
                        .font(OcheFont.bodyBold(14))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .frame(width: 64, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.07))
                            Capsule()
                                .fill(i == winnerIndex ? Theme.accent : Color.white.opacity(0.35))
                                .frame(width: geo.size.width * CGFloat(all[i].threeDartAverage / best))
                        }
                    }
                    .frame(height: 10)
                    Text(String(format: "%.1f", all[i].threeDartAverage))
                        .font(OcheFont.heading(17))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(minWidth: 40, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(players[i].name), average \(String(format: "%.1f", all[i].threeDartAverage))")
            }
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.xl)
    }

    /// One tab per player, winner first.
    private var playerTabs: some View {
        HStack(spacing: 8) {
            ForEach(rankedIndices, id: \.self) { i in
                let on = i == (selected ?? rankedIndices.first)
                Button { selected = i } label: {
                    HStack(spacing: 4) {
                        if i == winnerIndex {
                            Image(systemName: "crown.fill").symbolFont(11)
                        }
                        Text(players[i].name.uppercased())
                            .font(OcheFont.bodyBold(13))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(on ? Theme.accent.opacity(0.18) : Theme.surface))
                    .overlay(Capsule().strokeBorder(on ? Theme.accent : Theme.stroke, lineWidth: on ? 1.5 : 1))
                    .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    /// "All-time: Tim 12 – 9 Roan", after a duel between two saved players.
    private var rivalryLine: String? {
        guard players.count == 2,
              players.allSatisfy({ $0.botLevel == nil && !PlayerName.isPlaceholder($0.name) }) else { return nil }
        let (a, b) = (players[0].name, players[1].name)
        let rivalry = Rivalry.between(a, b, results: matches.map(\.rivalryResult))
        guard rivalry.played > 1 else { return nil }
        return "All-time: \(a) \(rivalry.winsA) – \(rivalry.winsB) \(b)"
    }

    /// "Tim: Treble Trouble, +15 XP": the daily and weekly challenges this
    /// match moved forward.
    private var challengeLine: String? {
        guard saved else { return nil }
        let names = players
            .filter { $0.botLevel == nil && !PlayerName.isPlaceholder($0.name) }
            .map(\.name)
        let gains = Challenges.gains(for: names, records: matches, newMatch: savedRecord?.id)
        guard !gains.isEmpty else { return nil }
        return gains.prefix(2).map { gain in
            let what = gain.titles.isEmpty ? "challenge bonus" : gain.titles.prefix(2).joined(separator: ", ")
            return "\(gain.player): \(what) +\(gain.xp) XP"
        }.joined(separator: " · ")
    }

    /// "New record for Tim: highest checkout 96".
    private var recordLine: String? {
        guard mode == .standard else { return nil }
        let all = stats
        for i in rankedIndices where i < all.count {
            let key = PlayerName.key(players[i].name)
            guard var before = changedProfiles
                // New players have no old record; skipping them first also avoids
                // reading a profile that Undo just deleted.
                .first(where: { $0.before != nil && PlayerName.key($0.profile.name) == key })?.before else { continue }
            // A best leg only counts against legs from the same starting score.
            let earlier = matches.filter { $0.id != savedRecord?.id }.map(\.summary)
            let start = config.startingScore
            before.bestLeg = FinishStats.best(for: players[i].name, in: earlier)[.x01(start)] ?? 0
            let records = PersonalBest.records(stats: all[i], before: before)
            if !records.isEmpty {
                return "New record for \(players[i].name): \(records.prefix(2).joined(separator: ", "))"
            }
        }
        return nil
    }

    /// Up to three awards side by side.
    @ViewBuilder
    private var awardsRow: some View {
        let awards = MatchAward.awards(for: dartLog, playerCount: players.count)
        if !awards.isEmpty {
            HStack(spacing: 6) {
                ForEach(awards) { award in
                    VStack(spacing: 1) {
                        Image(systemName: award.icon)
                            .symbolFont(14, weight: .bold)
                            .foregroundStyle(Theme.accent)
                        Text(award.title)
                            .font(OcheFont.bodyBold(13))
                            .foregroundStyle(Theme.textPrimary)
                        Text(players[award.playerIndex].name)
                            .font(OcheFont.body(12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 4)
                    .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surfaceElevated))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(award.title): \(players[award.playerIndex].name), \(award.detail)")
                }
            }
        }
    }

    /// The shareable picture of this result.
    private var shareCard: ShareCard {
        let all = stats
        let winnerName = winnerIndex.map { players[$0].name }
        let profile = winnerName.flatMap { profiles.profile(named: $0) }
        let chosen = profile?.colorHex ?? 0
        return ShareCard(
            title: winnerName != nil ? "\(mode.title) winner" : mode.title,
            headline: winnerName ?? (isDraw ? "Draw" : "Session done"),
            winnerColor: winnerName.map { chosen != 0 ? chosen : PlayerPalette.automatic(for: $0) },
            winnerPhoto: profile?.photoData,
            lines: rankedIndices.map { i in
                ShareCard.Line(
                    id: i,
                    name: players[i].name,
                    detail: mode == .standard
                        ? String(format: "avg %.1f", all[i].threeDartAverage)
                        : (extraInfo(i) ?? ""),
                    isWinner: i == winnerIndex
                )
            },
            date: Date()
        )
    }

    /// The next match starts with the next player, as in a real match
    /// where the throw alternates; everyone keeps their input mode.
    private func defaultPlayAgain() {
        router.restart(mode: mode, config: config.rotatedStarter())
    }

    private func defaultHome() {
        router.popToRoot()
    }

    private func playerStatsCard(_ i: Int) -> some View {
        let s = stats[i]
        let isWinner = i == winnerIndex

        return VStack(alignment: .leading, spacing: 6) {
            // The tab above already says whose numbers these are.
            if players.count == 1 || extraInfo(i) != nil {
                HStack {
                    Text(players[i].name.uppercased())
                        .font(OcheFont.heading(16))
                        .foregroundStyle(isWinner ? Theme.accent : Theme.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    if let extra = extraInfo(i) {
                        Text(extra)
                            .font(OcheFont.body(13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }

            if let statTiles {
                HStack(spacing: 6) {
                    ForEach(Array(statTiles(i).enumerated()), id: \.offset) { _, tile in
                        statBlock(tile.0, tile.1)
                    }
                }
            } else {
            HStack(spacing: 6) {
                statBlock("3-DART AVG", String(format: "%.1f", s.threeDartAverage))
                statBlock("FIRST 9 AVG", String(format: "%.1f", s.firstNineAverage))
                statBlock("CHECKOUT %", s.checkoutAttempts > 0 ? String(format: "%.0f%%", s.checkoutPercentage) : "—")
            }

            HStack(spacing: 6) {
                statBlock("HIGHEST", "\(s.highestTurn)")
                statBlock("HIGHEST CO", s.highestCheckout > 0 ? "\(s.highestCheckout)" : "—")
                statBlock("BEST LEG", s.bestLegDarts.map { "\($0) darts" } ?? "—")
            }

            HStack(spacing: 6) {
                scoreChip("100+", s.oneHundredPlus)
                scoreChip("140+", s.oneFortyPlus)
                scoreChip("180", s.oneEightys)
            }
            }
        }
        .padding(10)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: isWinner, highlightColor: Theme.accent)
    }

    /// Neutral capsule: the number is white, the label quiet. Colour is kept
    /// for multipliers and state, not for decoration.
    private func scoreChip(_ title: String, _ count: Int) -> some View {
        HStack(spacing: 6) {
            Text("\(count)")
                .font(OcheFont.heading(18))
                .foregroundStyle(Theme.textPrimary)
            Text("× \(title)")
                .font(OcheFont.bodyBold(13))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(Capsule().fill(Theme.surfaceElevated))
        .accessibilityElement(children: .combine)
    }

    private func statBlock(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surface))
    }

    private func saveResult() {
        guard !saved else { return }
        saved = true

        let allStats = stats
        let record = MatchRecord(mode: mode, playerNames: players.map(\.name), winnerIndex: winnerIndex, stats: allStats, dartLog: dartLog)
        record.dailyKey = config.dailyKey
        modelContext.insert(record)
        savedRecord = record

        // Only 301/501 darts are real scoring darts: a Cricket or Killer dart
        // would drag the lifetime 3-dart average around, so other modes only
        // add to matches played and won.
        let includeScoring = mode == .standard
        // A solo game is practice, not a win.
        let canWin = players.count > 1
        let existing = (try? modelContext.fetch(FetchDescriptor<PlayerProfile>())) ?? []

        for (i, player) in players.enumerated() where i < allStats.count {
            // Unnamed guests ("Player 2") and the computer are not tracked.
            guard !PlayerName.isPlaceholder(player.name), player.botLevel == nil else { continue }
            let key = PlayerName.key(player.name)
            let known = existing.first { PlayerName.key($0.name) == key }
            let profile = known ?? {
                let new = PlayerProfile(name: PlayerName.clean(player.name))
                modelContext.insert(new)
                return new
            }()
            // No "before" means this match created the player.
            changedProfiles.append((profile, known?.totals))

            profile.record(stats: allStats[i], won: canWin && i == winnerIndex, includeScoring: includeScoring)
        }

        try? modelContext.save()
    }

    /// Takes the saved result back and returns to the match.
    private func undo() {
        if let savedRecord { modelContext.delete(savedRecord) }
        for change in changedProfiles {
            if let before = change.before {
                change.profile.totals = before
            } else {
                modelContext.delete(change.profile)
            }
        }
        try? modelContext.save()
        if let tournamentBefore { router.tournament = tournamentBefore }
        onUndo?()
    }
}
