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
    @State private var startMethod: StartMethod
    /// While a player is being dragged: where the drag began and where that
    /// player is now.
    @State private var drag: (from: Int, at: Int)? = nil
    @State private var rowHeight: CGFloat = 68
    /// The name field being typed in.
    @FocusState private var focusedName: Int?

    /// Known players, most active first, offered as one-tap chips.
    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]

    init(mode: GameMode) {
        self.mode = mode
        // Options come from the last game of this mode; the players from the
        // last game of any mode, because the same people are still standing
        // there. With neither, empty fields with "Player N" as placeholder.
        let last = SetupMemory.load(mode)
        var names = SetupMemory.lastPlayed()?.snapshot.names ?? last?.names ?? ["", ""]
        let range = mode.playerRange
        while names.count < range.lowerBound { names.append("") }
        if names.count > range.upperBound { names = Array(names.prefix(range.upperBound)) }
        _playerNames = State(initialValue: names)
        _config = State(initialValue: last?.config ?? GameLaunchConfig())
        _startMethod = State(initialValue: last?.startMethod ?? .bullOff)
    }

    private var canAddPlayer: Bool { playerNames.count < mode.playerRange.upperBound }
    private var canRemovePlayer: Bool { playerNames.count > mode.playerRange.lowerBound }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    playersSection
                    optionsSection

                    if !startOptions.isEmpty {
                        whoStartsSection
                    }

                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.sm)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        // Pinned, so starting never needs scrolling.
        .safeAreaInset(edge: .bottom) { startButton }
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    private var startButton: some View {
        Button(action: start) {
            Text("START")
                .font(OcheFont.heading(22))
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                .foregroundStyle(Theme.onAccent)
        }
        .buttonStyle(SquashButtonStyle())
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.sm)
        .background(Theme.background.opacity(0.92))
    }

    private func start() {
        let names = PlayerName.resolve(playerNames)
        config.seat(names, inputModes: playerNames.indices.map { inputMode(for: $0) })
        if supportsTypedTotals {
            // Remember each named player's choice for every future game.
            for i in names.indices where !PlayerName.isPlaceholder(names[i]) {
                PlayerPreferences.setInputMode(inputMode(for: i), for: names[i])
            }
        }
        // The wish is remembered; `startMatch` adjusts it if it cannot work.
        config.startMethod = startMethod
        SetupMemory.save(mode, names: playerNames.map(PlayerName.clean), config: config)
        router.startMatch(mode: mode, config: config)
    }

    // MARK: Players

    private var playersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionHeader("Players")
                Spacer()
                if playerNames.count > 1 {
                    Button(action: shuffle) {
                        Label("Shuffle", systemImage: "shuffle")
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.accent)
                            .frame(minHeight: 28)
                    }
                    .accessibilityHint("Puts the players in a random order")
                }
            }

            ForEach(playerNames.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if canDrag {
                        dragHandle(i)
                    }
                    // Their photo or colour as soon as the name is known.
                    PlayerAvatar(name: PlayerName.clean(playerNames[i]).isEmpty ? "\(i + 1)" : playerNames[i], size: 34)
                    TextField("Player \(i + 1)", text: nameBinding(i))
                        .font(OcheFont.body(17))
                        .textFieldStyle(.plain)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(i < playerNames.count - 1 ? .next : .done)
                        .focused($focusedName, equals: i)
                        .onSubmit {
                            focusedName = i < playerNames.count - 1 ? i + 1 : nil
                        }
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
                .cardStyle(cornerRadius: Corner.md, isHighlighted: drag?.at == i, highlightColor: Theme.accent)
                .background(GeometryReader { geo in
                    Color.clear.onAppear { rowHeight = geo.size.height }
                })
            }

            HStack(spacing: 10) {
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
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(Theme.accent.opacity(0.4), lineWidth: 1.5, antialiased: true))
                    }
                    .buttonStyle(SquashButtonStyle())
                }
                if mode == .standard {
                    computerMenu
                }
            }

            if !suggestions.isEmpty {
                knownPlayers
            }
        }
    }

    /// A new random throwing order.
    private func shuffle() {
        reorder(Array(playerNames.indices).shuffled())
    }

    /// Puts the players in a new order; chosen input modes move along.
    private func reorder(_ order: [Int]) {
        var modes: [Int: InputMode] = [:]
        for (new, old) in order.enumerated() { modes[new] = chosenModes[old] }
        withAnimation(Motion.settle) {
            playerNames = order.map { playerNames[$0] }
            chosenModes = modes
        }
    }

    // MARK: Dragging into order

    /// Only with "In Order" does the list order decide who starts.
    private var canDrag: Bool {
        playerNames.count > 1 && startOptions.contains(.inOrder) && startMethod == .inOrder
    }

    private func dragHandle(_ index: Int) -> some View {
        Image(systemName: "line.3.horizontal")
            .symbolFont(18, weight: .bold)
            .foregroundStyle(Theme.textSecondary)
            .frame(width: 32, height: 44)
            .contentShape(Rectangle())
            // High priority, or the screen scrolls instead.
            .highPriorityGesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { value in
                        let current = drag ?? (from: index, at: index)
                        // Rows are spaced 12 apart.
                        let steps = Int((value.translation.height / (rowHeight + 12)).rounded())
                        let target = min(max(current.from + steps, 0), playerNames.count - 1)
                        if target != current.at {
                            move(current.at, to: target)
                            HapticManager.shared.dartThrown()
                        }
                        drag = (from: current.from, at: target)
                    }
                    .onEnded { _ in drag = nil }
            )
            .accessibilityLabel("Order of player \(index + 1)")
            .accessibilityHint("Swipe up or down to move")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: if index > 0 { move(index, to: index - 1) }
                case .decrement: if index < playerNames.count - 1 { move(index, to: index + 1) }
                @unknown default: break
                }
            }
    }

    private func move(_ from: Int, to: Int) {
        var order = Array(playerNames.indices)
        order.insert(order.remove(at: from), at: to)
        reorder(order)
    }

    /// Adds the computer as an opponent, at a chosen level.
    private var computerMenu: some View {
        Menu {
            Picker("Computer opponent", selection: botBinding) {
                Text("No computer").tag(BotLevel?.none)
                ForEach(BotLevel.allCases, id: \.self) { level in
                    Text(level.title).tag(BotLevel?.some(level))
                }
            }
        } label: {
            HStack {
                Image(systemName: "cpu")
                Text(config.botLevel.map { "CPU: \($0.title)" } ?? "Computer")
                    .font(OcheFont.bodyBold(15))
                    .lineLimit(1)
            }
            .foregroundStyle(config.botLevel == nil ? Theme.accent : Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: Corner.md).fill(config.botLevel == nil ? Color.clear : Theme.accent))
            .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(Theme.accent.opacity(0.4), lineWidth: 1.5))
        }
        .accessibilityLabel("Computer opponent")
        .accessibilityValue(config.botLevel?.title ?? "Off")
    }

    private var botBinding: Binding<BotLevel?> {
        Binding(
            get: { config.botLevel },
            set: { level in
                // Turning it on takes the place of an empty second seat.
                if config.botLevel == nil, level != nil {
                    while playerNames.count > 1, PlayerName.clean(playerNames[playerNames.count - 1]).isEmpty {
                        chosenModes[playerNames.count - 1] = nil
                        playerNames.removeLast()
                    }
                }
                config.botLevel = level
            }
        )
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
                        HStack(spacing: 8) {
                            PlayerAvatar(name: name, size: 28)
                            Text(name)
                                .font(OcheFont.bodyBold(15))
                                .lineLimit(1)
                        }
                            .padding(.leading, 8)
                            .padding(.trailing, 14)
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

    // MARK: Throw for the bull

    private var startOptions: [StartMethod] {
        StartMethod.options(
            mode: mode,
            players: playerNames.count + (config.botLevel == nil ? 0 : 1),
            hasBot: config.botLevel != nil
        )
    }

    private var whoStartsSection: some View {
        let selected = startOptions.contains(startMethod) ? startMethod : .random
        return VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Who Starts")
            HStack(spacing: 6) {
                ForEach(startOptions, id: \.self) { method in
                    let on = method == selected
                    Button { startMethod = method } label: {
                        VStack(spacing: 3) {
                            Image(systemName: method.icon)
                                .symbolFont(17, weight: .bold)
                            Text(method.title)
                                .font(OcheFont.bodyBold(13))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(RoundedRectangle(cornerRadius: Corner.md).fill(on ? Theme.accent : Theme.surface))
                        .foregroundStyle(on ? Theme.onAccent : Theme.textPrimary)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text(selected.explanation)
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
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
                if playerNames.count > 1 || config.botLevel != nil {
                    HStack(spacing: 12) {
                        lengthMenu("Legs", value: $config.legsToWin, choices: [1, 2, 3, 4, 5])
                        lengthMenu("Sets", value: $config.setsToWin, choices: [1, 2, 3, 4, 5])
                    }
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

    /// "Legs: first to 3". The value is how many are needed to win.
    private func lengthMenu(_ title: String, value: Binding<Int>, choices: [Int]) -> some View {
        Menu {
            Picker(title, selection: value) {
                ForEach(choices, id: \.self) { n in
                    Text("First to \(n)").tag(n)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 4)
                Text("First to \(value.wrappedValue)")
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.up.chevron.down")
                    .symbolFont(11, weight: .bold)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 48)
            .cardStyle(cornerRadius: Corner.md)
        }
        .accessibilityLabel("\(title) to win")
        .accessibilityValue("First to \(value.wrappedValue)")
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
