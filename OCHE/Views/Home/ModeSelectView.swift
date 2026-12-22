import SwiftUI

/// The full game-mode list, reached from "New Game" on the home screen.
///
/// One thing is loud: today's challenge, in the brand colour. The games sit
/// in two columns per category, each tile in its own colour, so the list is
/// half as tall as a column of wide rows and a game is found by its colour
/// and icon.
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
                        tiles(category.modes, firstIndex: index * 3)
                    }

                    header("Tournament")
                    NavigationLink(value: Route.tournament) {
                        HStack(spacing: 12) {
                            icon("trophy.fill", color: Theme.accent)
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

    // MARK: Tiles

    /// Two per row; an odd last game gets the whole row.
    private func tiles(_ modes: [GameMode], firstIndex: Int) -> some View {
        let rows = stride(from: 0, to: modes.count, by: 2).map { Array(modes[$0..<min($0 + 2, modes.count)]) }
        return VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                HStack(spacing: 8) {
                    ForEach(row) { mode in
                        NavigationLink(value: Route.setup(mode)) {
                            ModeTile(mode: mode, wide: row.count == 1)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 16)
                        .animation(Motion.reveal.delay(Double(firstIndex + rowIndex) * 0.04), value: appeared)
                    }
                }
            }
        }
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(OcheFont.label(13))
            .tracking(1)
            .foregroundStyle(Theme.textTertiary)
            .padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }

    private func icon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .symbolFont(18, weight: .bold)
            .foregroundStyle(color)
            .frame(width: 40, height: 40)
            .background(RoundedRectangle(cornerRadius: Corner.md).fill(color.opacity(0.16)))
    }
}

/// A game as a tile: its colour and icon, the name, one line on what it is,
/// and how many players it takes.
struct ModeTile: View {
    let mode: GameMode
    var wide = false

    private var players: String {
        let range = mode.playerRange
        if range.lowerBound == range.upperBound { return "\(range.lowerBound)" }
        return "\(range.lowerBound)-\(range.upperBound)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Image(systemName: mode.icon)
                    .symbolFont(18, weight: .bold)
                    .foregroundStyle(mode.accentColor)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: Corner.md).fill(mode.accentColor.opacity(0.18)))
                    .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(mode.accentColor.opacity(0.35), lineWidth: 1))
                Spacer(minLength: 4)
                HStack(spacing: 3) {
                    Image(systemName: "person.2.fill")
                        .symbolFont(11)
                    Text(players)
                        .font(OcheFont.label(12))
                }
                .foregroundStyle(Theme.textTertiary)
                .padding(.top, 4)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(mode.title)
                    .font(OcheFont.heading(17))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(mode.subtitle)
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(wide ? 1 : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: wide ? 96 : 124, alignment: .topLeading)
        .background(alignment: .bottomTrailing) {
            // The game's icon, large and faint, like a stamp in the corner.
            Image(systemName: mode.icon)
                .font(.system(size: 78, weight: .black))
                .foregroundStyle(mode.accentColor.opacity(0.09))
                .rotationEffect(.degrees(-12))
                .offset(x: 14, y: 18)
                .accessibilityHidden(true)
        }
        .background(
            LinearGradient(colors: [mode.accentColor.opacity(0.20), .clear],
                           startPoint: .topLeading, endPoint: .center)
                .clipShape(RoundedRectangle(cornerRadius: Corner.xl))
        )
        .clipShape(RoundedRectangle(cornerRadius: Corner.xl))
        .cardStyle(cornerRadius: Corner.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(mode.title). \(mode.subtitle). \(players) players")
    }
}

#Preview {
    NavigationStack {
        ModeSelectView()
    }
}
