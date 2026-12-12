import SwiftUI

/// Decides who throws first with a coin toss or a random draw.
struct PickStarterView: View {
    let mode: GameMode
    let config: GameLaunchConfig

    @EnvironmentObject private var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Who starts, once it is known.
    @State private var winner: Int? = nil
    @State private var coinAngle: Double = 0
    @State private var flipping = false
    /// The name lit up while the random draw runs.
    @State private var highlight = 0

    private var players: [GamePlayer] { config.players }
    private var isCoin: Bool { config.startMethod == .coinToss && players.count == 2 }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 20) {
                Text(isCoin ? "COIN TOSS" : "WHO STARTS?")
                    .font(OcheFont.heading(28))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, Spacing.xl)

                Spacer(minLength: 0)

                if isCoin { coinToss } else { draw }

                Spacer(minLength: 0)

                Text(winner.map { "\(players[$0].name) starts" } ?? " ")
                    .font(OcheFont.scoreDisplay(40))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                if let winner {
                    bigButton("START MATCH") { start(with: winner) }
                } else if isCoin {
                    bigButton("FLIP THE COIN", action: flip)
                        .disabled(flipping)
                        .opacity(flipping ? 0.5 : 1)
                } else {
                    // Keeps the layout still while the names are cycling.
                    bigButton("START MATCH") {}.hidden()
                }
            }
            .padding(Spacing.xl)
        }
        .task { if !isCoin { await runDraw() } }
    }

    // MARK: Coin

    private var coinToss: some View {
        VStack(spacing: 28) {
            Coin(angle: coinAngle, heads: players[0].name, tails: players[1].name)
            HStack {
                side("HEADS", players[0].name)
                side("TAILS", players[1].name)
            }
        }
    }

    private func side(_ label: String, _ name: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)
            Text(name)
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func flip() {
        guard !flipping else { return }
        flipping = true
        let result = Int.random(in: 0...1)
        let seconds = reduceMotion ? 0 : 1.8
        // Five full turns, ending on the side that won.
        withAnimation(.easeOut(duration: seconds)) {
            coinAngle = 360 * 5 + (result == 1 ? 180 : 0)
        }
        HapticManager.shared.dartThrown()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            HapticManager.shared.dartThrown()
            winner = result
        }
    }

    // MARK: Random draw

    private var draw: some View {
        VStack(spacing: 8) {
            ForEach(players.indices, id: \.self) { i in
                let lit = i == highlight
                HStack(spacing: 12) {
                    PlayerAvatar(name: players[i].name, size: 32)
                    Text(players[i].name)
                        .font(OcheFont.heading(20))
                        .lineLimit(1)
                    Spacer()
                }
                .foregroundStyle(lit ? Theme.onAccent : Theme.textPrimary)
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: 46)
                .background(RoundedRectangle(cornerRadius: Corner.md).fill(lit ? Theme.accent : Theme.surface))
            }
        }
    }

    @MainActor
    private func runDraw() async {
        guard winner == nil else { return }
        let result = Int.random(in: players.indices)
        if !reduceMotion {
            // A few rounds down the list, slowing down towards the winner.
            let steps = players.count * max(2, 12 / players.count) + result
            for step in 0...steps {
                highlight = step % players.count
                HapticManager.shared.dartThrown()
                let delay = 0.06 + 0.22 * pow(Double(step) / Double(steps), 3)
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                if Task.isCancelled { return }
            }
        }
        highlight = result
        winner = result
    }

    // MARK: Start

    private func start(with first: Int) {
        var next = config
        next.reorder(players.indices.map { (first + $0) % players.count })
        if !router.path.isEmpty { router.path.removeLast() }
        router.path.append(Route.play(mode, next))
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

/// A coin with a player on each side. Animatable, so the visible face changes
/// halfway through every turn.
private struct Coin: View, Animatable {
    var angle: Double
    let heads: String
    let tails: String

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let showingHeads = cos(angle * .pi / 180) >= 0
        ZStack {
            Circle().fill(Theme.surfaceElevated)
            Circle().strokeBorder(Theme.accent, lineWidth: 6)
            VStack(spacing: 6) {
                PlayerAvatar(name: showingHeads ? heads : tails, size: 84)
                Text(showingHeads ? "HEADS" : "TAILS")
                    .font(OcheFont.heading(18))
                    .foregroundStyle(Theme.accent)
            }
            // The back face would otherwise be upside down.
            .rotation3DEffect(.degrees(showingHeads ? 0 : 180), axis: (x: 1, y: 0, z: 0))
        }
        .frame(width: 190, height: 190)
        .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0))
        .shadow(color: Theme.accent.opacity(0.35), radius: 24)
        .accessibilityHidden(true)
    }
}
