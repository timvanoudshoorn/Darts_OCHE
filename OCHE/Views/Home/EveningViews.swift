import SwiftUI

/// The ranking to show when an evening is closed.
struct EveningResult: Identifiable {
    let id = UUID()
    var standings: [EveningStanding]
}

/// One row per player; tapping a row shows everything about that player.
private struct EveningTable: View {
    var standings: [EveningStanding]
    @State private var open: String?

    init(standings: [EveningStanding]) {
        self.standings = standings
        // The leader starts open.
        _open = State(initialValue: standings.first?.id)
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text("PLAYER").frame(maxWidth: .infinity, alignment: .leading)
                Text("LEGS").frame(width: 48, alignment: .trailing)
                Text("AVG").frame(width: 56, alignment: .trailing)
                Color.clear.frame(width: 16, height: 1)
            }
            .font(OcheFont.label(11))
            .foregroundStyle(Theme.textTertiary)

            ForEach(Array(standings.enumerated()), id: \.element.id) { index, line in
                VStack(spacing: 6) {
                    Button {
                        withAnimation(Motion.settle) { open = open == line.id ? nil : line.id }
                    } label: {
                        row(index + 1, line)
                    }
                    .buttonStyle(SquashButtonStyle())
                    if open == line.id {
                        details(line)
                    }
                }
            }
        }
    }

    private func row(_ rank: Int, _ line: EveningStanding) -> some View {
        HStack(spacing: 8) {
            Text("\(rank). \(line.name)")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(line.legs)")
                .foregroundStyle(Theme.accent)
                .frame(width: 48, alignment: .trailing)
            Text(String(format: "%.1f", line.average))
                .frame(width: 56, alignment: .trailing)
            Image(systemName: open == line.id ? "chevron.up" : "chevron.down")
                .symbolFont(11, weight: .bold)
                .foregroundStyle(Theme.textTertiary)
                .frame(width: 16)
        }
        .font(OcheFont.heading(19))
        .foregroundStyle(Theme.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(minHeight: 34)
        .contentShape(Rectangle())
    }

    private func details(_ line: EveningStanding) -> some View {
        let stats: [(String, String)] = [
            ("WON-LOST", "\(line.legs)-\(line.legsLost)"),
            ("FIRST 9", String(format: "%.1f", line.firstNineAverage)),
            ("CHECKOUT %", line.checkoutPercentage.map { String(format: "%.0f%%", $0) } ?? "-"),
            ("DOUBLES", "\(line.checkoutHits)/\(line.checkoutAttempts)"),
            ("HIGH OUT", line.highestCheckout > 0 ? "\(line.highestCheckout)" : "-"),
            ("BEST LEG", line.bestLegDarts.map { "\($0)" } ?? "-"),
            ("HIGH VISIT", "\(line.highestTurn)"),
            ("DARTS", "\(line.darts)"),
            ("100+", "\(line.oneHundredPlus)"),
            ("140+", "\(line.oneFortyPlus)"),
            ("180", "\(line.oneEightys)"),
            ("POINTS", "\(line.points)"),
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
            ForEach(stats, id: \.0) { label, value in
                VStack(spacing: 0) {
                    Text(value)
                        .font(OcheFont.heading(17))
                        .foregroundStyle(Theme.textPrimary)
                    Text(label)
                        .font(OcheFont.label(11))
                        .foregroundStyle(Theme.textTertiary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surfaceElevated))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// "Session" on the home screen, only while a session is running.
struct EveningCard: View {
    var standings: [EveningStanding]
    var start: Date
    var onEnd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Session")
                    .font(OcheFont.heading(22))
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Since \(start.formatted(date: .omitted, time: .shortened))")
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
            }
            if standings.isEmpty {
                Text("Play a leg of 301 or 501 to fill the table.")
                    .font(OcheFont.body(15))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                totals
                EveningTable(standings: standings)
            }
            Button(action: onEnd) {
                GhostKey(title: "END SESSION", height: 44)
            }
            .buttonStyle(SquashButtonStyle())
            .padding(.top, Spacing.sm)
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: true, highlightColor: Theme.accent)
    }

    /// The whole group at a glance.
    private var totals: some View {
        let legs = standings.reduce(0) { $0 + $1.legs }
        let darts = standings.reduce(0) { $0 + $1.darts }
        let high = standings.map(\.highestCheckout).max() ?? 0
        let maxes = standings.reduce(0) { $0 + $1.oneEightys }
        return HStack(spacing: 0) {
            total("\(legs)", "Legs")
            total("\(darts)", "Darts")
            total("\(maxes)", "180s")
            total(high > 0 ? "\(high)" : "-", "High out")
        }
    }

    private func total(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(OcheFont.heading(22))
                .foregroundStyle(Theme.accent)
            Text(label)
                .font(OcheFont.body(12))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The end of an evening: the winner and the top three.
struct EveningSummaryView: View {
    var standings: [EveningStanding]
    var onDone: () -> Void

    private var winner: EveningStanding? {
        standings.first.flatMap { $0.legs > 0 ? $0 : nil }
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            FitOrScroll {
                VStack(spacing: Spacing.lg) {
                    Spacer(minLength: 0)
                    Text("SESSION WINNER")
                        .font(OcheFont.label(14))
                        .tracking(3)
                        .foregroundStyle(Theme.textSecondary)
                    if let winner {
                        PlayerAvatar(name: winner.name, size: 96)
                        Text(winner.name.uppercased())
                            .font(OcheFont.scoreDisplay(68))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                    } else {
                        Text("NO WINNER")
                            .font(OcheFont.scoreDisplay(44))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    if !standings.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            Text("TOP 3")
                                .font(OcheFont.label(13))
                                .foregroundStyle(Theme.textSecondary)
                            EveningTable(standings: Array(standings.prefix(3)))
                        }
                        .padding(Spacing.lg)
                        .cardStyle(cornerRadius: Corner.xl)
                    }
                    Spacer(minLength: 0)
                    Button(action: onDone) {
                        ActionKey(title: "DONE", height: 56)
                    }
                    .buttonStyle(SquashButtonStyle())
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
            }
        }
        .preferredColorScheme(.dark)
    }
}
