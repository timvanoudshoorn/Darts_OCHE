import SwiftUI
import SwiftData

/// Today's and this week's challenges: the daily game, a quest to do alone and
/// one to do against a friend, and bigger ones for the week. They give XP,
/// which makes a rank.
struct DailyView: View {
    private enum Tab: Hashable { case today, week }

    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]
    @Query(sort: \PlayerProfile.name)
    private var profiles: [PlayerProfile]

    @AppStorage("challenges.player") private var storedPlayer = ""
    @State private var tab: Tab = .today
    @State private var board = ChallengeBoard()

    private let challenge = DailyChallenge.on(Date())

    /// The player the numbers are for: the chosen one, else the first.
    private var player: String {
        let chosen = profiles.first { PlayerName.key($0.name) == PlayerName.key(storedPlayer) }
        return (chosen ?? profiles.first)?.name ?? ""
    }

    private var boardKey: String {
        "\(player)|\(matches.count)|\(matches.first?.id.uuidString ?? "")"
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                page
            }
        }
        .navigationTitle("Challenges")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task(id: boardKey) {
            board = Challenges.board(for: player, records: matches)
        }
    }

    // MARK: Data

    /// Best score per player today, highest first.
    private var leaders: [(name: String, score: Int)] {
        var best: [String: (name: String, score: Int)] = [:]
        for match in matches where match.dailyKey == challenge.key {
            let log = match.dartLog
            for (i, name) in match.playerNames.enumerated() {
                let score = DailyChallenge.score(mode: match.mode, log: log, player: i)
                let key = PlayerName.key(name)
                if score >= (best[key]?.score ?? 0) { best[key] = (name: name, score: score) }
            }
        }
        return best.values.sorted { $0.score > $1.score }.prefix(5).map { $0 }
    }

    /// Days in a row with a daily played, up to and including today (or
    /// yesterday, while today is still open).
    private var streak: Int {
        let played = Set(matches.compactMap(\.dailyKey))
        let calendar = Calendar.current
        var day = Date()
        if !played.contains(DailyChallenge.on(day).key) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        while played.contains(DailyChallenge.on(day).key), count < 1000 {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    // MARK: Page

    private var page: some View {
        VStack(spacing: 12) {
            standing

            Picker("Period", selection: $tab) {
                Text("Today").tag(Tab.today)
                Text("This week").tag(Tab.week)
            }
            .pickerStyle(.segmented)

            if tab == .today {
                todayPage
            } else {
                weekPage
            }
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.md)
    }

    // MARK: Standing

    private var standing: some View {
        let rank = ChallengeRank.of(board.totalXP)
        return VStack(spacing: 10) {
            if profiles.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(profiles) { profile in
                            let on = PlayerName.key(profile.name) == PlayerName.key(player)
                            Button { storedPlayer = profile.name } label: {
                                Text(profile.name)
                                    .font(OcheFont.bodyBold(14))
                                    .lineLimit(1)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 36)
                                    .background(Capsule().fill(on ? Theme.accent.opacity(0.18) : Theme.surface))
                                    .overlay(Capsule().strokeBorder(on ? Theme.accent : Theme.stroke, lineWidth: on ? 1.5 : 1))
                                    .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                            }
                            .buttonStyle(SquashButtonStyle())
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
            }

            if player.isEmpty {
                Text("Finish a game with a named player to start earning XP.")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            } else {
                HStack(spacing: 12) {
                    PlayerAvatar(name: player, size: 44)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(rank.title.uppercased())
                            .font(OcheFont.heading(20))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(rank.next.map { "\(board.totalXP) / \($0) XP" } ?? "\(board.totalXP) XP · top rank")
                            .font(OcheFont.body(13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: Spacing.sm)
                    VStack(alignment: .trailing, spacing: 2) {
                        Label("\(board.clearedWeeks)", systemImage: "trophy.fill")
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.accent)
                        Label("\(board.clearedDays)", systemImage: "checkmark.seal.fill")
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(board.clearedWeeks) weekly trophies, \(board.clearedDays) days cleared")
                }

                progressBar(rank.fraction(of: board.totalXP), height: 8)
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }

    private func progressBar(_ fraction: Double, height: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: max(height, geo.size.width * CGFloat(fraction)))
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    // MARK: Today

    @ViewBuilder
    private var todayPage: some View {
        featuredCard

        ForEach(board.today.dropFirst()) { row($0) }

        bonusRow(
            done: board.todayCleared,
            text: "Clear all 3 today",
            reward: "+\(Challenges.dayBonus) XP"
        )

        resetLine(until: Challenges.dayEnd(of: Date()))

        leaderboard
    }

    /// The daily game, with its start button.
    private var featuredCard: some View {
        let progress = board.today.first
        return VStack(spacing: 10) {
            Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                .font(OcheFont.label(12))
                .tracking(1)
                .foregroundStyle(Theme.textTertiary)

            HStack(spacing: 12) {
                Image(systemName: challenge.mode.icon)
                    .symbolFont(24, weight: .bold)
                    .foregroundStyle(challenge.mode.accentColor)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(challenge.mode.accentColor.opacity(0.16)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.mode.title.uppercased())
                        .font(OcheFont.heading(22))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(challenge.rules)
                        .font(OcheFont.body(14))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if let progress {
                medals(progress)
            }

            if streak > 0 {
                Label(streak == 1 ? "1 day in a row" : "\(streak) days in a row", systemImage: "flame.fill")
                    .font(OcheFont.bodyBold(14))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(Capsule().fill(Theme.accent.opacity(0.16)))
                    .foregroundStyle(Theme.accent)
            }

            NavigationLink(value: Route.dailySetup(challenge)) {
                Text("PLAY")
                    .font(OcheFont.heading(22))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                    .foregroundStyle(Theme.onAccent)
            }
            .buttonStyle(SquashButtonStyle())
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xxl)
    }

    /// Bronze, silver and gold of the daily game, with the score to reach.
    private func medals(_ progress: ChallengeProgress) -> some View {
        let names = ["Bronze", "Silver", "Gold"]
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(Array(progress.challenge.targets.enumerated()), id: \.offset) { index, target in
                    let got = progress.value >= target
                    VStack(spacing: 0) {
                        Text(names[min(index, names.count - 1)].uppercased())
                            .font(OcheFont.label(11))
                            .foregroundStyle(got ? Theme.onAccent : Theme.textTertiary)
                        Text("\(target)+ · \(progress.challenge.rewards[index]) XP")
                            .font(OcheFont.bodyBold(13))
                            .foregroundStyle(got ? Theme.onAccent : Theme.textPrimary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: Corner.md).fill(got ? Theme.accent : Theme.surface))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(names[min(index, names.count - 1)]), score \(target) or more, \(progress.challenge.rewards[index]) XP\(got ? ", reached" : "")")
                }
            }
            Text(progress.value > 0 ? "Your best today: \(progress.value)" : "Not played yet today")
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: Week

    @ViewBuilder
    private var weekPage: some View {
        ForEach(board.week) { row($0) }

        bonusRow(
            done: board.weekCleared,
            text: "Clear all 3 this week",
            reward: "+\(Challenges.weekBonus) XP · trophy"
        )

        resetLine(until: Challenges.weekEnd(of: Date()))
    }

    // MARK: Rows

    private func row(_ progress: ChallengeProgress) -> some View {
        let item = progress.challenge
        let done = progress.isDone
        return HStack(spacing: 12) {
            Image(systemName: done ? "checkmark" : item.icon)
                .symbolFont(18, weight: .bold)
                .foregroundStyle(done ? Theme.onAccent : Theme.accent)
                .frame(width: 44, height: 44)
                .background(Circle().fill(done ? Theme.accent : Theme.accent.opacity(0.14)))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(OcheFont.heading(18))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if item.versus {
                        Image(systemName: "person.2.fill")
                            .symbolFont(11, weight: .bold)
                            .foregroundStyle(Theme.textTertiary)
                            .accessibilityLabel("Against a friend")
                    }
                }
                Text(item.detail)
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    progressBar(progress.fraction, height: 6)
                    Text("\(min(progress.value, progress.nextTarget))/\(progress.nextTarget)")
                        .font(OcheFont.bodyBold(12))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            Text("+\(item.rewards.reduce(0, +))")
                .font(OcheFont.heading(18))
                .foregroundStyle(done ? Theme.textTertiary : Theme.accent)
                .accessibilityLabel("\(item.rewards.reduce(0, +)) XP")
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: done, highlightColor: Theme.accent)
        .accessibilityElement(children: .combine)
    }

    private func bonusRow(done: Bool, text: String, reward: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "gift.fill")
                .symbolFont(18, weight: .bold)
                .foregroundStyle(done ? Theme.accent : Theme.textSecondary)
            Text(text)
                .font(OcheFont.bodyBold(15))
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Spacing.sm)
            Text(reward)
                .font(OcheFont.bodyBold(14))
                .foregroundStyle(done ? Theme.textTertiary : Theme.accent)
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 48)
        .cardStyle(cornerRadius: Corner.xl)
        .accessibilityElement(children: .combine)
    }

    private func resetLine(until end: Date) -> some View {
        (Text("New challenges in ") + Text(end, style: .relative))
            .font(OcheFont.body(13))
            .foregroundStyle(Theme.textTertiary)
            .frame(maxWidth: .infinity)
    }

    // MARK: Leaderboard

    private var leaderboard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TODAY'S BEST")
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)
            if leaders.isEmpty {
                Text("Nobody has played the daily game yet.")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(Array(leaders.enumerated()), id: \.offset) { index, entry in
                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(OcheFont.heading(18))
                            .foregroundStyle(index == 0 ? Theme.accent : Theme.textTertiary)
                            .frame(width: 22)
                        PlayerAvatar(name: entry.name, size: 30)
                        Text(entry.name)
                            .font(OcheFont.bodyBold(16))
                            .lineLimit(1)
                        Spacer()
                        Text("\(entry.score)")
                            .font(OcheFont.heading(24))
                            .foregroundStyle(index == 0 ? Theme.accent : Theme.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }
}
