import SwiftUI
import SwiftData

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
    @State private var throwForBull: Bool

    /// Known players, most active first, offered as one-tap chips.
    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]

    init(mode: GameMode) {
        self.mode = mode
        // Start from the last setup of this mode, so a rematch next time is
        // just START. Otherwise empty fields with "Player N" as placeholder:
        // typing a name needs no deleting first.
        let last = SetupMemory.load(mode)
        var names = last?.names ?? ["", ""]
        let range = mode.playerRange
        while names.count < range.lowerBound { names.append("") }
        if names.count > range.upperBound { names = Array(names.prefix(range.upperBound)) }
        _playerNames = State(initialValue: names)
        _config = State(initialValue: last?.config ?? GameLaunchConfig())
        _throwForBull = State(initialValue: last?.throwForBull ?? true)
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
                            .foregroundStyle(Theme.accent)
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
                        let names = PlayerName.resolve(playerNames)
                        config.players = names.map { GamePlayer(name: $0) }
                        config.playerInputModes = playerNames.indices.map { inputMode(for: $0) }
                        if supportsTypedTotals {
                            // Remember each named player's choice for every future game.
                            for i in names.indices where !PlayerName.isPlaceholder(names[i]) {
                                PlayerPreferences.setInputMode(inputMode(for: i), for: names[i])
                            }
                        }
                        SetupMemory.save(mode, names: playerNames.map(PlayerName.clean), config: config, throwForBull: throwForBull)
                        if throwForBull, playerNames.count > 1 {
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
                                    .fill(Theme.accent)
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
                VStack(alignment: .leading, spacing: 8) {
                HStack {
                    // Initial in a tinted disc: reads as "a person", and
                    // updates as the name is typed.
                    Text(initial(for: playerNames[i], slot: i))
                        .font(OcheFont.heading(16))
                        .foregroundStyle(Theme.accent)
                        .scaledSquare(34)
                        .background(Circle().fill(Theme.accent.opacity(0.16)))
                        .overlay(Circle().strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1))
                        .accessibilityHidden(true)
                    TextField("Player \(i + 1)", text: nameBinding(i))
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
                                .symbolFont(22)
                                .foregroundStyle(Theme.bust)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Remove \(playerNames[i].isEmpty ? "player \(i + 1)" : playerNames[i])")
                    }
                }
                }
                .padding(Spacing.md)
                .cardStyle(cornerRadius: Corner.md)
            }

            if canAddPlayer {
                Button {
                    playerNames.append("")
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("Add Player")
                            .font(OcheFont.bodyBold(15))
                    }
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .background(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(Theme.accent.opacity(0.4), lineWidth: 1.5, antialiased: true))
                }
                .buttonStyle(SquashButtonStyle())
            }

            if !suggestions.isEmpty {
                knownPlayers
            }
        }
    }

    // MARK: Known players

    /// Saved players who are not in this game yet (at most 8).
    private var suggestions: [String] {
        let inGame = Set(playerNames.map(PlayerName.key))
        return profiles
            .map(\.name)
            .filter { !PlayerName.isPlaceholder($0) && !inGame.contains(PlayerName.key($0)) }
            .prefix(8)
            .map { $0 }
    }

    /// One tap puts a known player in the first empty seat (or a new one).
    private var knownPlayers: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TAP TO ADD")
                .font(OcheFont.label(12))
                .foregroundStyle(Theme.textTertiary)
                .tracking(1)
            FlowLayout(spacing: 8) {
                ForEach(suggestions, id: \.self) { name in
                    let canPlace = playerNames.contains(where: { PlayerName.clean($0).isEmpty }) || canAddPlayer
                    Button {
                        add(name)
                    } label: {
                        Text(name)
                            .font(OcheFont.bodyBold(15))
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Theme.surface))
                            .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .disabled(!canPlace)
                    .opacity(canPlace ? 1 : 0.4)
                    .accessibilityLabel("Add \(name)")
                }
            }
        }
        .padding(.top, 4)
    }

    private func add(_ name: String) {
        if let empty = playerNames.firstIndex(where: { PlayerName.clean($0).isEmpty }) {
            playerNames[empty] = name
        } else if canAddPlayer {
            playerNames.append(name)
        }
    }

    /// Bounds-checked binding: removing a row while its field is focused can
    /// otherwise read past the end of the array and crash. Also caps length.
    private func nameBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { index < playerNames.count ? playerNames[index] : "" },
            set: { newValue in
                guard index < playerNames.count else { return }
                playerNames[index] = String(newValue.prefix(PlayerName.maxLength))
            }
        )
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
                    .symbolFont(14, weight: .bold)
                Text(current == .perDart ? "Per dart" : "Total")
                    .font(OcheFont.bodyBold(13))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.accent.opacity(0.14)))
            .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.4), lineWidth: 1))
            .foregroundStyle(Theme.accent)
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
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: Corner.md)
                        .fill(isSelected ? Theme.accent.opacity(0.22) : Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Corner.md)
                        .strokeBorder(isSelected ? Theme.accent : Theme.stroke, lineWidth: isSelected ? 2 : 1)
                )
                .foregroundStyle(isSelected ? Theme.accent : Theme.textSecondary)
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
            .tint(Theme.accent)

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
                    .foregroundStyle(Theme.accent)
                Spacer()
                Stepper(title, value: value, in: range)
                    .labelsHidden()
                    .accessibilityValue("\(value.wrappedValue)")
                    .tint(Theme.accent)
            }
            .padding(Spacing.md)
            .cardStyle(cornerRadius: Corner.md)
        }
    }
}
