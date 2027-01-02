import SwiftUI
import SwiftData

/// Standard Darts (301/501), double-out.
struct X01GameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: X01Engine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    #if DEBUG
    @State private var multiplier: Multiplier = Multiplier(rawValue: UserDefaults.standard.integer(forKey: "screenshotMultiplier")) ?? .single
    #else
    @State private var multiplier: Multiplier = .single
    #endif
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showScorecard = false
    @Query private var profiles: [PlayerProfile]
    @State private var showGameOver = false
    @State private var showConfetti = false
    /// Typed-in visit waiting for a follow-up answer (visit-total mode).
    @State private var finishTotal: Int? = nil
    @State private var doublesTotal: Int? = nil
    @State private var oneEighties = 0

    private let accent = Theme.accent

    /// Per-player override of the setup choice, changed from the switch above the pad.
    @State private var inputOverrides: [Int: InputMode] = [:]

    /// How the player whose turn it is enters scores right now.
    private var currentInput: InputMode {
        inputOverrides[engine.currentPlayerIndex] ?? config.inputMode(forPlayer: engine.currentPlayerIndex)
    }

    /// Binding for the foldout menu: changes only this match, for the player on turn.
    private var inputBinding: Binding<InputMode> {
        Binding(
            get: { currentInput },
            set: { inputOverrides[engine.currentPlayerIndex] = $0 }
        )
    }

    var body: some View {
        Group {
            if showGameOver {
                GameOverView(
                    mode: .standard,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in
                        engine.hasLegs ? matchScore(for: i) : "\(engine.remaining(for: i)) left"
                    },
                    onPlayAgain: nil,
                    onHome: nil,
                    onUndo: {
                        showConfetti = false
                        undo()
                        showGameOver = false
                    },
                    config: config
                )
            } else {
                gameBody
            }
        }
        .tvScoreboard(tvScore)
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .standard, config: config)
    }

    private var tvScore: TVScore {
        TVScore(
            title: engine.hasLegs ? "\(engine.current.startingScore) · Leg \(engine.leg + 1)" : "\(engine.current.startingScore)",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: "\(engine.remaining(for: i))", note: statusText(for: i, short: true))
            },
            active: engine.currentPlayerIndex,
            darts: engine.currentTurnDarts,
            winner: engine.winnerIndex
        )
    }

    private var gameBody: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                GameTopBar(
                    title: "\(engine.current.startingScore)",
                    subtitle: engine.hasLegs ? "Leg \(engine.leg + 1) · \(lengthText)" : "Double out",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: undo,
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() },
                    inputMode: inputBinding,
                    inputPlayer: engine.currentPlayer.name,
                    inputLocked: !engine.currentTurnDarts.isEmpty || botLevel != nil,
                    onScorecard: { showScorecard = true }
                )

                // Tapping the scores opens the scorecard.
                scoreboard
                    .contentShape(Rectangle())
                    .onTapGesture { showScorecard = true }
                    .accessibilityAction(named: "Scorecard") { showScorecard = true }

                let routes = checkoutRoutes
                if !routes.isEmpty {
                    CheckoutSuggestionList(suggestions: routes, color: Theme.scoreCheckout)
                } else if let setup = CheckoutTable.setup(
                    for: engine.remaining(for: engine.currentPlayerIndex),
                    dartsLeft: 3 - engine.currentTurnDarts.count
                ) {
                    CheckoutSetupHint(setup: setup)
                }

                if botLevel != nil {
                    BoardStage(darts: engine.currentTurnDarts) {
                        StageStat(label: "Visit", value: "\(engine.currentTurnDarts.totalPoints)", color: Theme.textPrimary)
                    }

                    botPanel
                } else if currentInput == .visitTotal {
                    ManualVisitPad(
                        accent: accent,
                        remaining: engine.remaining(for: engine.currentPlayerIndex),
                        isValid: { engine.visitKind(total: $0) != .invalid },
                        boardHits: engine.currentTurnDarts,
                        onSubmit: submitVisit
                    )
                } else {
                    BoardStage(darts: engine.currentTurnDarts) {
                        StageStat(label: "Visit", value: "\(engine.currentTurnDarts.totalPoints)", color: Theme.textPrimary)
                    }

                    NumberPad(multiplier: $multiplier, accent: accent, stateFor: cellState, onThrow: handleThrow)
                }
            }
            .padding(16)
            .padding(.bottom, 8)
            .frame(maxHeight: .infinity, alignment: .top)

            if showConfetti {
                ConfettiBurst()
            }
        }
        // One computer dart at a time; paused while a sheet is open.
        .task(id: BotTick(darts: engine.dartLog.count, leg: engine.leg, paused: showSettings || showScorecard)) {
            await throwBotDart()
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .oneEighty(oneEighties)
        .callsRequirement(
            "\(engine.leg).\(engine.currentPlayerIndex).\(engine.current.turnsCompleted[engine.currentPlayerIndex])",
            remaining: { engine.remaining(for: engine.currentPlayerIndex) }
        )
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(isPresented: $showScorecard) {
            ScorecardSheet(
                names: scorecardSeats.map { teamName(of: $0) },
                dartLog: scorecardLog,
                startingScores: scorecardSeats.map { engine.current.startScore($0) },
                currentLeg: engine.leg
            )
        }
        .overlay {
            if let total = finishTotal {
                VisitQuestionCard(
                    title: "Finished!",
                    subtitle: "How many darts did you use to check out \(total)?",
                    options: (1...3).filter { VisitDecomposer.darts(total: total, count: $0, lastMustBeDouble: true) != nil }
                        .map { .init(value: $0, caption: $0 == 1 ? "dart" : "darts") },
                    accent: accent,
                    onPick: { n in finishTotal = nil; playVisit(total, dartsUsed: n) },
                    onCancel: { finishTotal = nil }
                )
            } else if let total = doublesTotal {
                VisitQuestionCard(
                    title: "At a double?",
                    subtitle: "How many of those darts were thrown at a double?",
                    // Not starting on a finish, the first dart was not at a double.
                    options: (0...(CheckoutTable.isOneDartFinish(engine.remaining(for: engine.currentPlayerIndex)) ? 3 : 2))
                        .map { .init(value: $0, caption: $0 == 0 ? "none" : ($0 == 1 ? "dart" : "darts")) },
                    accent: accent,
                    onPick: { n in doublesTotal = nil; playVisit(total, doubleDarts: n) },
                    onCancel: { doublesTotal = nil }
                )
            }
        }
        .animation(Motion.settle, value: finishTotal)
        .animation(Motion.settle, value: doublesTotal)
    }

    /// The scorecard has a column per player, or per team.
    private var scorecardSeats: [Int] {
        engine.players.first?.team != nil ? [0, 1] : Array(engine.players.indices)
    }

    /// In a team match the visits of both partners form one column.
    private var scorecardLog: [DartLogEntry] {
        guard engine.players.first?.team != nil else { return engine.dartLog }
        var visits = [0, 0]
        var last: [(player: Int, turn: Int)?] = [nil, nil]
        return engine.dartLog.map { entry in
            let column = entry.playerIndex % 2
            if let previous = last[column], previous != (entry.playerIndex, entry.turnIndex) { visits[column] += 1 }
            last[column] = (entry.playerIndex, entry.turnIndex)
            var merged = entry
            merged.playerIndex = column
            merged.turnIndex = visits[column]
            return merged
        }
    }

    private var lengthText: String {
        let state = engine.current
        if state.setsToWin > 1 {
            return "First to \(state.setsToWin) sets of \(state.legsToWin) legs"
        }
        return "First to \(state.legsToWin) legs"
    }

    /// Ways to finish with the darts still in hand; a favourite double counts
    /// lightly.
    private var checkoutRoutes: [CheckoutTable.Suggestion] {
        let profile = profiles.profile(named: engine.currentPlayer.name)
        return CheckoutTable.routes(
            for: engine.remaining(for: engine.currentPlayerIndex),
            dartsLeft: 3 - engine.currentTurnDarts.count,
            favourites: profile?.favourites ?? [],
            strong: profile?.throwsStrongRoutes ?? false
        )
    }

    /// Everyone's score, all visible at once: two cards side by side, a
    /// table for 3 or 4 players, and a grid of small cards from 5.
    @ViewBuilder
    private var scoreboard: some View {
        if engine.players.first?.team != nil {
            teamScoreboard
        } else {
            playerScoreboard
        }
    }

    /// "Tim & Sam".
    private func teamName(of seat: Int) -> String {
        engine.current.mates(of: seat).map { engine.players[$0].name }.joined(separator: " & ")
    }

    /// One card per team, the team that throws first on the left.
    private var teamScoreboard: some View {
        PlayerGrid(count: 2) { i in
            let active = engine.current.mates(of: i).contains(engine.currentPlayerIndex)
            ScoreCard(
                playerName: teamName(of: i),
                remaining: engine.remaining(for: i),
                isActive: active,
                accent: accent,
                subtitle: active ? "\(engine.currentPlayer.name) to throw" : " ",
                legs: engine.hasLegs ? engine.legsWon[i] : nil,
                sets: engine.current.setsToWin > 1 ? engine.setsWon[i] : nil
            )
        }
    }

    @ViewBuilder
    private var playerScoreboard: some View {
        PlayerGrid(count: engine.players.count) { i in
            let compact = engine.players.count >= PlayerGridLayout.compactThreshold
            ScoreCard(
                playerName: engine.players[i].name,
                remaining: engine.remaining(for: i),
                isActive: i == engine.currentPlayerIndex,
                accent: accent,
                subtitle: statusText(for: i, short: compact),
                compact: compact,
                legs: engine.hasLegs ? engine.legsWon[i] : nil,
                sets: engine.current.setsToWin > 1 ? engine.setsWon[i] : nil
            )
        }
    }

    /// Line next to a player's score: what they have this turn (or their last
    /// finished visit) and running 3-dart average, e.g. "Last 60 · Avg 45.2".
    /// `short` leaves only the average.
    private func statusText(for index: Int, short: Bool) -> String {
        let stats = MatchStatistics.compute(from: engine.dartLog, playerIndex: index)
        guard stats.dartsThrown > 0 else { return "No darts yet" }
        let average = String(format: "Avg %.1f", stats.threeDartAverage)
        if short { return average }
        if index == engine.currentPlayerIndex, turnTotal > 0 {
            return "+\(turnTotal) · \(average)"
        }
        guard let last = lastVisitText(for: index) else { return average }
        return "\(last) · \(average)"
    }

    /// Where a player stands in a match of several legs: "2 legs", or
    /// "1 set, 2 legs" when sets are played ("S1 L2" on a narrow card).
    private func matchScore(for index: Int) -> String {
        let legs = engine.legsWon[index]
        let sets = engine.setsWon[index]
        guard engine.current.setsToWin > 1 else {
            return legs == 1 ? "1 leg" : "\(legs) legs"
        }
        if engine.isGameOver { return sets == 1 ? "1 set" : "\(sets) sets" }
        return "\(sets == 1 ? "1 set" : "\(sets) sets"), \(legs == 1 ? "1 leg" : "\(legs) legs")"
    }

    /// A leg went to someone, but the match is not over.
    private func announceLeg(winner: String, winnerIndex: Int, visit: Int) {
        let takes = engine.players[winnerIndex].team != nil ? "\(teamName(of: winnerIndex)) take it" : "\(winner) takes it"
        popup = PopupEvent(title: "Leg!", subtitle: takes, icon: "flag.checkered", kind: .checkout, color: Theme.scoreCheckout)
        flashColor = Theme.scoreCheckout
        HapticManager.shared.checkout()
        SoundManager.shared.play(.checkout)
        // The plain "game shot" says "and the match", so legs and sets have
        // their own calls. A set is won when the leg count went back to zero.
        let setWon = engine.current.setsToWin > 1 && engine.legsWon.allSatisfy { $0 == 0 }
        if setWon {
            SpeechCaller.shared.callSetWon(number: engine.setsWon[winnerIndex])
        } else {
            SpeechCaller.shared.callLegWon(number: engine.legsWon[winnerIndex])
        }
    }

    /// The player's most recent completed visit ("Last 60", "Bust").
    private func lastVisitText(for index: Int) -> String? {
        let done = engine.current.turnsCompleted[index]
        guard let turn = engine.dartLog
            .groupedByTurn(playerIndex: index)
            .last(where: { $0.turnIndex < done }),
              (turn.darts.first?.leg ?? 0) == engine.leg else { return nil }
        if turn.darts.contains(where: { $0.isBust }) { return "Bust" }
        return "Last \(turn.darts.reduce(0) { $0 + $1.dart.points })"
    }

    // MARK: Computer opponent

    /// Set while it is the computer's turn.
    private var botLevel: BotLevel? {
        engine.isGameOver ? nil : engine.currentPlayer.botLevel
    }

    private struct BotTick: Equatable {
        var darts: Int
        var leg: Int
        var paused: Bool
    }

    private var botPanel: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(Theme.accent)
            Text("Computer is throwing")
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 120)
        .cardStyle(cornerRadius: Corner.xl)
        .accessibilityElement(children: .combine)
    }

    @MainActor
    private func throwBotDart() async {
        guard botLevel != nil, !showSettings, !showScorecard else { return }
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        guard !Task.isCancelled, !showSettings, !showScorecard, let level = botLevel else { return }
        handleThrow(DartBot.dart(
            remaining: engine.remaining(for: engine.currentPlayerIndex),
            dartsLeft: 3 - engine.currentTurnDarts.count,
            level: level
        ))
    }

    /// Undo goes back to a person's turn: undoing only the computer's dart
    /// would just make it throw again.
    private func undo() {
        engine.undo()
        while engine.currentPlayer.botLevel != nil, engine.canUndo {
            engine.undo()
        }
    }

    // MARK: Visit-total entry

    private func submitVisit(_ total: Int) {
        switch engine.visitKind(total: total) {
        case .invalid: return
        case .finish:
            // Only ask when more than one number of darts is possible.
            let options = (1...3).filter { VisitDecomposer.darts(total: total, count: $0, lastMustBeDouble: true) != nil }
            if options.count == 1 { playVisit(total, dartsUsed: options[0]) } else { finishTotal = total }
        case .normal(let askDoubles):
            if askDoubles { doublesTotal = total } else { playVisit(total) }
        case .bust: playVisit(total)
        }
    }

    private func playVisit(_ total: Int, dartsUsed: Int = 3, doubleDarts: Int? = nil) {
        let playerName = engine.currentPlayer.name
        let playerIndex = engine.currentPlayerIndex
        let outcome = engine.throwVisit(total: total, dartsUsed: dartsUsed, doubleDarts: doubleDarts)
        switch outcome {
        case .bust:
            popup = .bust()
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
            SpeechCaller.shared.callBust()
        case .checkout:
            popup = .gameOver(winner: playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            SpeechCaller.shared.callGameShot()
            withAnimation { showConfetti = true }
            showGameOverSoon()
        case .legWon:
            announceLeg(winner: playerName, winnerIndex: playerIndex, visit: total)
        case .turnComplete, .normal:
            if total == 180 { oneEighties += 1 }
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
            SpeechCaller.shared.callVisit(total)
        }
    }

    /// Opens the end screen after the checkout popup has had a moment, unless
    /// the finish was undone in the meantime.
    private func showGameOverSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if engine.isGameOver { showGameOver = true } else { showConfetti = false }
        }
    }

    private var turnTotal: Int {
        engine.currentTurnDarts.map(\.points).reduce(0, +)
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        if engine.wouldCheckout(dart) { return .checkout }
        if engine.wouldBust(dart) { return .bust }
        let resulting = engine.remaining(for: engine.currentPlayerIndex) - dart.points
        if resulting > 0, resulting <= 40, CheckoutTable.isCheckoutPossible(resulting) {
            return .near
        }
        return .normal
    }

    private func handleThrow(_ dart: Dart) {
        let playerName = engine.currentPlayer.name
        let playerIndex = engine.currentPlayerIndex
        let visitTotal = turnTotal + dart.points
        let outcome = engine.throwDart(dart)

        switch outcome {
        case .bust:
            popup = .bust()
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
            SpeechCaller.shared.callBust()

        case .checkout:
            popup = .gameOver(winner: playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            SpeechCaller.shared.callGameShot()
            withAnimation { showConfetti = true }
            showGameOverSoon()

        case .turnComplete:
            if visitTotal == 180 { oneEighties += 1 }
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
            SpeechCaller.shared.callVisit(visitTotal)

        case .legWon:
            announceLeg(winner: playerName, winnerIndex: playerIndex, visit: visitTotal)

        case .normal:
            if dart.multiplier != .single || dart.isBull {
                popup = .dartHit(dart, accent: accent)
                if dart.multiplier == .triple { flashColor = Theme.triple.opacity(0.6) }
                HapticManager.shared.bigHit()
                SoundManager.shared.play(dart.multiplier == .triple ? .tripleHit : (dart.isBull ? .bullHit : .doubleHit))
            } else {
                HapticManager.shared.dartThrown()
                SoundManager.shared.play(.dartHit)
            }
        }
    }
}
