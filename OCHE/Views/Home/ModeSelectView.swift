import SwiftUI

/// The full game-mode list, reached from "New Game" on the home screen.
///
/// One thing is loud: today's challenge, in the brand colour. The games sit
/// as one list per category, so the challenge banner stays the one accent.
struct ModeSelectView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    dailyBanner

                    ForEach(Array(GameMode.Category.allCases.enumerated()), id: \.element) { index, category in
                        header(category.rawValue)
                        list(category.modes, firstIndex: index * 3)
                    }

                    header("Tournament")
                    NavigationLink(value: Route.tournament) {
                        HStack(spacing: 12) {
                            ScoreMark(text: "KO")
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Knockout")
                                    .font(OcheFont.heading(18))
                                    .foregroundStyle(Theme.textPrimary)
                                Text("3 to 8 players, one bracket")
                                    .font(OcheFont.body(13))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer(minLength: Spacing.sm)
                            Image(systemName: "chevron.right")
                                .symbolFont(13, weight: .bold)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(Spacing.md)
                        .frame(minHeight: 64)
                        .cardStyle(cornerRadius: Corner.xl)
                        .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(SquashButtonStyle())
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .navigationTitle("Choose a Game")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .tint(Theme.textPrimary)
        .onAppear { appeared = true }
    }

    // MARK: Daily challenge

    /// The one solid-brand element on the screen.
    private var dailyBanner: some View {
        let challenge = DailyChallenge.on(Date())
        return NavigationLink(value: Route.daily) {
            HStack(spacing: 14) {
                Image(systemName: "calendar")
                    .symbolFont(24, weight: .bold)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.onAccent.opacity(0.14)))
                VStack(alignment: .leading, spacing: 1) {
                    Text("DAILY & WEEKLY CHALLENGES")
                        .font(OcheFont.label(12))
                        .tracking(1)
                        .opacity(0.75)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("Today: \(challenge.mode.title)")
                        .font(OcheFont.heading(22))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: Spacing.sm)
                Image(systemName: "chevron.right")
                    .symbolFont(14, weight: .bold)
            }
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Spacing.lg)
            .frame(minHeight: 76)
            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Daily and weekly challenges. Today's game: \(challenge.mode.title)")
        }
        .buttonStyle(SquashButtonStyle())
    }

    // MARK: Lists

    /// One card per category, one line per game, like a fixture list.
    private func list(_ modes: [GameMode], firstIndex: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(modes.enumerated()), id: \.element) { index, mode in
                if index > 0 {
                    Rectangle().fill(Theme.stroke).frame(height: 1)
                }
                NavigationLink(value: Route.setup(mode)) {
                    ModeRow(mode: mode)
                }
                .buttonStyle(SquashButtonStyle())
            }
        }
        .cardStyle(cornerRadius: Corner.xl)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 16)
        .animation(Motion.reveal.delay(Double(firstIndex) * 0.04), value: appeared)
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(OcheFont.label(13))
            .tracking(1)
            .foregroundStyle(Theme.textTertiary)
            .padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }

}

/// A game as a line on a scoreboard: its number or letter in scoreboard
/// lettering, the name, one line on what it is and how many can play.
struct ModeRow: View {
    let mode: GameMode

    private var players: String {
        let range = mode.playerRange
        if range.lowerBound == range.upperBound { return "\(range.lowerBound)" }
        return "\(range.lowerBound)-\(range.upperBound)"
    }

    private var mark: String {
        switch mode {
        case .standard: return "501"
        case .cricket: return "15-20"
        case .barney: return "20-15"
        case .killer: return "K"
        case .halveIt: return "÷2"
        case .countUp: return "+"
        case .aroundTheClock: return "1-20"
        case .checkoutTrainer: return "OUT"
        case .doubles: return "D"
        case .practice170: return "170"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ScoreMark(text: mark)
            VStack(alignment: .leading, spacing: 0) {
                Text(mode.title)
                    .font(OcheFont.heading(17))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(mode.subtitle)
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: Spacing.sm)
            Text("\(players)P")
                .font(OcheFont.label(12))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(mode.title). \(mode.subtitle). \(players) players")
    }
}

/// The big leaning number in front of a game.
struct ScoreMark: View {
    let text: String

    var body: some View {
        Text(text)
            .font(OcheFont.scoreDisplay(24))
            .foregroundStyle(Theme.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
            .frame(width: 56, alignment: .leading)
            .accessibilityHidden(true)
    }
}

#Preview {
    NavigationStack {
        ModeSelectView()
    }
}
