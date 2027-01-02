import SwiftUI
import SwiftData

/// One row per player; tapping a row shows everything about that player.
private struct EveningTable: View {
    var standings: [EveningStanding]
    @State private var open: String?
    private let champion = PastSession.champion(in: PastSession.load()).map { PlayerName.key($0.name) }

    init(standings: [EveningStanding], startsOpen: Bool = true) {
        self.standings = standings
        // The leader starts open.
        _open = State(initialValue: startsOpen ? standings.first?.id : nil)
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
            HStack(spacing: 6) {
                Text("\(rank). \(line.name)")
                if line.id == champion {
                    Image(systemName: "crown.fill")
                        .symbolFont(12)
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Champion")
                }
            }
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

/// The end of a session: the winner, the top three and the awards. Also shows
/// an old session again, then without a DONE button.
struct EveningSummaryView: View {
    var session: PastSession
    var onDone: (() -> Void)? = nil

    @State private var shareImage: UIImage? = nil
    @Query private var profiles: [PlayerProfile]

    /// What this session did to the belt.
    private var beltLine: String? {
        guard session.winner != nil,
              let champion = PastSession.champion(in: PastSession.load().filter { $0.start < session.start } + [session]) else { return nil }
        if champion.defences == 0 { return "NEW CHAMPION" }
        return champion.defences == 1 ? "CHAMPION · 1 DEFENCE" : "CHAMPION · \(champion.defences) DEFENCES"
    }

    private var standings: [EveningStanding] { session.standings }
    private var winner: EveningStanding? { session.winner }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: Spacing.md) {
                    Text("SESSION WINNER")
                        .font(OcheFont.label(14))
                        .tracking(3)
                        .foregroundStyle(Theme.textSecondary)
                    if let winner {
                        PlayerAvatar(name: winner.name, size: 72)
                        Text(winner.name.uppercased())
                            .font(OcheFont.scoreDisplay(54))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                        if let nickname = profiles.nickname(of: winner.name) {
                            Text(nickname)
                                .font(OcheFont.heading(18))
                                .foregroundStyle(Theme.textPrimary)
                        }
                        if let beltLine {
                            Label(beltLine, systemImage: "crown.fill")
                                .font(OcheFont.bodyBold(14))
                                .foregroundStyle(Theme.accent)
                        }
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
                            EveningTable(standings: Array(standings.prefix(3)), startsOpen: false)
                        }
                        .padding(Spacing.lg)
                        .cardStyle(cornerRadius: Corner.xl)
                    }
                    awards
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
            }
            // The buttons stay in reach however long the list of awards is.
            .safeAreaInset(edge: .bottom) { actions }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if shareImage == nil, !standings.isEmpty { shareImage = shareCard.render() }
        }
    }

    @ViewBuilder
    private var awards: some View {
        if !session.awards.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                ForEach(session.awards) { award in
                    VStack(spacing: 1) {
                        Image(systemName: award.icon)
                            .symbolFont(16, weight: .bold)
                            .foregroundStyle(Theme.accent)
                        Text(award.title)
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.textPrimary)
                        Text(award.player)
                            .font(OcheFont.heading(18))
                            .foregroundStyle(Theme.accent)
                        Text(award.detail)
                            .font(OcheFont.body(12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                    .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surfaceElevated))
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if let shareImage {
                ShareLink(
                    item: Image(uiImage: shareImage),
                    preview: SharePreview("OCHE session", image: Image(uiImage: shareImage))
                ) {
                    GhostKey(systemImage: "square.and.arrow.up", width: onDone == nil ? nil : 72)
                }
                .accessibilityLabel("Share session result")
            }
            if let onDone {
                Button(action: onDone) {
                    ActionKey(title: "DONE", height: 54)
                }
            }
        }
        .buttonStyle(SquashButtonStyle())
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.sm)
        // Solid, so the awards do not show through while scrolling.
        .background(Theme.background.ignoresSafeArea(edges: .bottom))
    }

    /// The shareable picture of this session.
    private var shareCard: ShareCard {
        let name = winner?.name
        return ShareCard(
            title: name != nil ? "Session winner" : "Session",
            headline: name ?? "No winner",
            winnerColor: name.map { PlayerPalette.automatic(for: $0) },
            lines: standings.prefix(5).enumerated().map { index, line in
                ShareCard.Line(
                    id: index,
                    name: "\(index + 1). \(line.name)",
                    detail: "\(line.legs) \(line.legs == 1 ? "leg" : "legs") · avg \(String(format: "%.1f", line.average))",
                    isWinner: index == 0 && name != nil
                )
            },
            date: session.start
        )
    }
}

/// Every finished session, newest first, with who won how often.
struct PastSessionsView: View {
    @State private var sessions: [PastSession]
    @Query private var profiles: [PlayerProfile]

    init(sessions: [PastSession]? = nil) {
        _sessions = State(initialValue: sessions ?? PastSession.load())
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: Spacing.sm) {
                    if let champion = PastSession.champion(in: sessions) {
                        VStack(spacing: 2) {
                            Label("CHAMPION", systemImage: "crown.fill")
                                .font(OcheFont.label(13))
                                .foregroundStyle(Theme.textSecondary)
                            Text(champion.name.uppercased())
                                .font(OcheFont.scoreDisplay(40))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                            if let nickname = profiles.nickname(of: champion.name) {
                                Text(nickname)
                                    .font(OcheFont.heading(17))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                            Text(champion.defences == 1 ? "1 title defence" : "\(champion.defences) title defences")
                                .font(OcheFont.body(13))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(Spacing.lg)
                        .cardStyle(cornerRadius: Corner.xl, isHighlighted: true, highlightColor: Theme.accent)
                    }
                    let wins = PastSession.wins(in: sessions)
                    if !wins.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("SESSIONS WON")
                                .font(OcheFont.label(13))
                                .foregroundStyle(Theme.textSecondary)
                            ForEach(wins, id: \.name) { entry in
                                HStack {
                                    Text(entry.name)
                                    Spacer()
                                    Text("\(entry.count)").foregroundStyle(Theme.accent)
                                }
                                .font(OcheFont.heading(20))
                                .foregroundStyle(Theme.textPrimary)
                            }
                        }
                        .padding(Spacing.lg)
                        .cardStyle(cornerRadius: Corner.xl)
                    }
                    if sessions.isEmpty {
                        Text("No finished sessions yet.")
                            .font(OcheFont.body(15))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    ForEach(sessions) { session in
                        NavigationLink(destination: EveningSummaryView(session: session)) {
                            row(session)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .contextMenu {
                            Button("Delete Session", role: .destructive) {
                                PastSession.remove(session.id)
                                sessions.removeAll { $0.id == session.id }
                            }
                        }
                    }
                }
                .padding(Spacing.xl)
            }
        }
        .navigationTitle("Sessions")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ session: PastSession) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(session.winner?.name ?? "No winner")
                    .font(OcheFont.heading(20))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(session.start.formatted(date: .abbreviated, time: .shortened)) · \(session.standings.count) players")
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
            }
            .lineLimit(1)
            Spacer()
            Image(systemName: "chevron.right")
                .symbolFont(14, weight: .bold)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }
}
