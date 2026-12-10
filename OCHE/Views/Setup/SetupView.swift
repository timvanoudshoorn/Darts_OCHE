import SwiftUI

/// Quick setup: player names + mode-specific options, then straight into play.
struct SetupView: View {
    let mode: GameMode

    @EnvironmentObject private var router: AppRouter
    @State private var playerNames: [String]
    @State private var config = GameLaunchConfig()
    /// Remembers the last chosen way of entering scores.
    /// Scoring input picked in this setup, by player index. Anyone not listed
    /// uses what they chose in earlier games (see `PlayerPreferences`).
    @State private var chosenModes: [Int: InputMode] = [:]
    @State private var throwForBull = true

    init(mode: GameMode) {
        self.mode = mode
        let defaultCount = mode == .killer ? 2 : 2
        _playerNames = State(initialValue: (1...defaultCount).map { "Player \($0)" })
    }

    private var canAddPlayer: Bool { playerNames.count < mode.playerRange.upperBound }
    private var canRemovePlayer: Bool { playerNames.count > mode.playerRange.lowerBound }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mode.title.uppercased())
                            .font(OcheFont.heading(32))
                            .foregroundStyle(mode.accentColor)
                        Text(mode.subtitle)
                            .font(OcheFont.body(14))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(.top, 8)

                    playersSection
                    optionsSection

                    if playerNames.count > 1 {
                        bullThrowSection
                    }

                    Button {
                        config.players = playerNames.map { GamePlayer(name: $0.isEmpty ? "Player" : $0) }
                        config.playerInputModes = playerNames.indices.map { inputMode(for: $0) }
                        if supportsTypedTotals {
                            // Remember each named player's choice for every future game.
                            for i in playerNames.indices where !playerNames[i].isEmpty {
                                PlayerPreferences.setInputMode(inputMode(for: i), for: playerNames[i])
                            }
                        }
                        if throwForBull {
                            router.path.append(Route.bullThrow(mode, config))
                        } else {
                            router.path.append(Route.play(mode, config))
                        }
                    } label: {
                        Text("START")
                            .font(OcheFont.heading(22))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.lg)
                            .background(
                                RoundedRectangle(cornerRadius: Corner.xl)
                                    .fill(mode.accentColor)
                            )
                            .foregroundStyle(Color.black)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .padding(.top, Spacing.sm)
                    .padding(.bottom, Spacing.xxxl)
                }
                .padding(Spacing.xl)
            }
        }
        .navigationTitle("Setup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    // MARK: Players

    private var playersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Players")

            if supportsTypedTotals {
                Text("Choose how each player enters scores. It is remembered for every game.")
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
            }

            ForEach(playerNames.indices, id: \.self) { i in
                HStack {
                    // Initial in a tinted disc: reads as "a person", and
                    // updates as the name is typed.
                    Text(initial(for: playerNames[i], slot: i))
                        .font(OcheFont.heading(16))
                        .foregroundStyle(mode.accentColor)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(mode.accentColor.opacity(0.16)))
                        .overlay(Circle().strokeBorder(mode.accentColor.opacity(0.45), lineWidth: 1))
                        .accessibilityHidden(true)
                    TextField("Player \(i + 1)", text: $playerNames[i])
                        .font(OcheFont.body(17))
                        .textFieldStyle(.plain)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .foregroundStyle(Theme.textPrimary)

                    if supportsTypedTotals {
                        inputMenu(for: i)
                    }

                    if canRemovePlayer {
                        Button {
                            // Keep each remaining player's choice with them.
                            var shifted: [Int: InputMode] = [:]
                            for (k, v) in chosenModes where k != i { shifted[k > i ? k - 1 : k] = v }
                            chosenModes = shifted
                            playerNames.remove(at: i)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(Theme.bust)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Remove \(playerNames[i].isEmpty ? "player \(i + 1)" : playerNames[i])")
                    }
                }
                .padding(Spacing.md)
                .cardStyle(cornerRadius: Corner.md)
            }

            if canAddPlayer {
                Button {
                    playerNames.append("Player \(playerNames.count + 1)")
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("Add Player")
                            .font(OcheFont.bodyBold(15))
                    }
                    .foregroundStyle(mode.accentColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .background(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(mode.accentColor.opacity(0.4), lineWidth: 1.5, antialiased: true))
                }
                .buttonStyle(SquashButtonStyle())
            }
        }
    }

    private func initial(for name: String, slot: Int) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let first = trimmed.first(where: { $0.isLetter }) { return String(first).uppercased() }
        return "\(slot + 1)"
    }

    // MARK: Throw for the bull

    private var bullThrowSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Throw Order")
            toggleRow(
                "Throw for the Bull",
                isOn: $throwForBull,
                subtitle: "Each player throws one dart at the bull — closest goes first"
            )
        }
    }

    // MARK: Mode-specific options

    @ViewBuilder
    private var optionsSection: some View {
        switch mode {
        case .standard:
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Starting Score")
                HStack(spacing: 12) {
                    scoreChoice(301)
                    scoreChoice(501)
                    scoreChoice(701)
                }
            }

        case .aroundTheClock:
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Options")
                toggleRow("Finish on Bull", isOn: $config.finishOnBull)
                toggleRow("Multipliers Count", isOn: $config.multipliersCount, subtitle: "Doubles/triples skip ahead in the sequence")
                toggleRow("Reverse", isOn: $config.reverse, subtitle: "Run the sequence backwards")
            }

        case .countUp:
            stepperRow("Rounds", value: $config.totalRounds, range: 1...20)

        case .killer:
            stepperRow("Lives", value: $config.startingLives, range: 1...10)

        case .cricket:
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Options")
                toggleRow("Cut-Throat", isOn: $config.cutThroat, subtitle: "Points go to opponents who haven't closed the number — lowest score wins")
            }

        case .halveIt, .practice170:
            EmptyView()
        }
    }

    private var supportsTypedTotals: Bool {
        [GameMode.standard, .countUp, .halveIt, .practice170].contains(mode)
    }

    /// The player's preferred scoring input: what they picked in this setup,
    /// else what they chose in earlier games, else per dart.
    private func inputMode(for index: Int) -> InputMode {
        chosenModes[index] ?? PlayerPreferences.inputMode(for: playerNames[index]) ?? .perDart
    }

    /// A labelled pill that flips between the two ways of entering scores.
    /// Text plus icon (not icon alone), 44pt tall, one tap to switch.
    private func inputMenu(for index: Int) -> some View {
        let current = inputMode(for: index)
        return Button {
            chosenModes[index] = current == .perDart ? .visitTotal : .perDart
        } label: {
            HStack(spacing: 6) {
                Image(systemName: current == .perDart ? "hand.tap.fill" : "number.square.fill")
                    .font(.system(size: 14, weight: .bold))
                Text(current == .perDart ? "Per dart" : "Total")
                    .font(OcheFont.bodyBold(13))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Capsule().fill(mode.accentColor.opacity(0.14)))
            .overlay(Capsule().strokeBorder(mode.accentColor.opacity(0.4), lineWidth: 1))
            .foregroundStyle(mode.accentColor)
        }
        .buttonStyle(SquashButtonStyle())
        .accessibilityLabel("Scoring input")
        .accessibilityValue(current.title)
        .accessibilityHint("Double tap to switch. Remembered for this player in every game")
    }

    private func scoreChoice(_ score: Int) -> some View {
        let isSelected = config.startingScore == score
        return Button {
            config.startingScore = score
        } label: {
            Text("\(score)")
                .font(OcheFont.heading(28))
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: Corner.md)
                        .fill(isSelected ? mode.accentColor.opacity(0.22) : Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Corner.md)
                        .strokeBorder(isSelected ? mode.accentColor : Theme.stroke, lineWidth: isSelected ? 2 : 1)
                )
                .foregroundStyle(isSelected ? mode.accentColor : Theme.textSecondary)
        }
        .buttonStyle(SquashButtonStyle())
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(OcheFont.label(13))
            .foregroundStyle(Theme.textTertiary)
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>, subtitle: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle(isOn: isOn) {
                Text(title)
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textPrimary)
            }
            .tint(mode.accentColor)

            if let subtitle {
                Text(subtitle)
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.md)
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title)
            HStack {
                Text("\(value.wrappedValue)")
                    .font(OcheFont.heading(28))
                    .foregroundStyle(mode.accentColor)
                Spacer()
                Stepper(title, value: value, in: range)
                    .labelsHidden()
                    .accessibilityValue("\(value.wrappedValue)")
                    .tint(mode.accentColor)
            }
            .padding(Spacing.md)
            .cardStyle(cornerRadius: Corner.md)
        }
    }
}
