import Foundation

/// A light-hearted title for something that stood out over a whole session.
struct SessionAward: Codable, Equatable, Identifiable {
    var title: String
    var player: String
    var detail: String
    var icon: String

    var id: String { title }

    /// The awards of a session, the silly ones first. Each goes to the one
    /// player with the most; a tie gives nobody the award.
    static func awards(for games: [(names: [String], log: [DartLogEntry])], limit: Int = 8) -> [SessionAward] {
        // Every dart and every visit per player, over all matches.
        var names: [String: String] = [:]
        var darts: [String: [DartLogEntry]] = [:]
        var visits: [String: [[DartLogEntry]]] = [:]
        for game in games {
            for (i, name) in game.names.enumerated() where Evening.isRanked(name) {
                let key = PlayerName.key(name)
                names[key] = names[key] ?? PlayerName.clean(name)
                darts[key, default: []] += game.log.filter { $0.playerIndex == i }
                visits[key, default: []] += game.log.groupedByTurn(playerIndex: i).map(\.darts)
            }
        }
        // There is nobody to stand out from alone.
        guard names.count > 1 else { return [] }

        func points(_ visit: [DartLogEntry]) -> Int {
            visit.contains { $0.isBust } ? 0 : visit.reduce(0) { $0 + $1.dart.points }
        }

        var found: [SessionAward] = []
        func most(_ title: String, _ icon: String, minimum: Int, count: (String) -> Int, detail: (Int) -> String) {
            let counts = names.keys.map { ($0, count($0)) }
            guard let best = counts.map(\.1).max(), best >= minimum,
                  counts.filter({ $0.1 == best }).count == 1,
                  let key = counts.first(where: { $0.1 == best })?.0,
                  let name = names[key] else { return }
            found.append(SessionAward(title: title, player: name, detail: detail(best), icon: icon))
        }
        func dartCount(_ key: String, _ matches: (DartLogEntry) -> Bool) -> Int {
            darts[key, default: []].filter(matches).count
        }
        func visitCount(_ key: String, _ matches: ([DartLogEntry]) -> Bool) -> Int {
            visits[key, default: []].filter(matches).count
        }

        most("Wall Painter", "paintbrush.fill", minimum: 3,
             count: { dartCount($0) { $0.dart.isMiss } },
             detail: { "\($0) darts off the board" })
        most("Breakfast Club", "cup.and.saucer.fill", minimum: 1,
             count: { visitCount($0) { $0.count == 3 && points($0) == 26 } },
             detail: { "scored 26, \($0)x" })
        most("Bust King", "crown.fill", minimum: 2,
             count: { dartCount($0) { $0.isBust } },
             detail: { "\($0) busts" })
        most("Small Change", "centsign.circle.fill", minimum: 3,
             count: { visitCount($0) { $0.count == 3 && !$0.contains(where: \.isBust) && points($0) < 20 } },
             detail: { "\($0) visits under 20" })
        most("Wrong Neighbours", "arrow.left.and.right", minimum: 5,
             count: { dartCount($0) { $0.dart.value == 1 || $0.dart.value == 5 } },
             detail: { "\($0) darts in 1 or 5" })
        most("Double Trouble", "arrow.triangle.2.circlepath", minimum: 4,
             count: { dartCount($0) { $0.isCheckoutAttempt && !$0.isCheckoutHit } },
             detail: { "\($0) missed finishes" })
        most("Madhouse", "house.fill", minimum: 1,
             count: { dartCount($0) { $0.isCheckoutHit && $0.dart.value == 1 } },
             detail: { "finished on double 1, \($0)x" })
        most("Bull Magnet", "smallcircle.filled.circle", minimum: 3,
             count: { dartCount($0) { $0.dart.isBull } },
             detail: { "\($0) bulls" })
        most("Big Hitter", "bolt.fill", minimum: 100,
             count: { visits[$0, default: []].map(points).max() ?? 0 },
             detail: { "\($0) in one visit" })
        most("Sharpshooter", "scope", minimum: 3,
             count: { dartCount($0) { $0.dart.multiplier == .triple && !$0.dart.isMiss } },
             detail: { "\($0) trebles" })

        return Array(found.prefix(limit))
    }
}

/// A finished session, kept so it can be looked back at. It is a picture of
/// that moment: it does not add anything to the player stats.
struct PastSession: Codable, Equatable, Identifiable {
    var id = UUID()
    var start: Date
    var end: Date
    var standings: [EveningStanding]
    var awards: [SessionAward]

    var winner: EveningStanding? {
        standings.first.flatMap { $0.legs > 0 ? $0 : nil }
    }

    init(start: Date, end: Date, standings: [EveningStanding], awards: [SessionAward]) {
        self.start = start
        self.end = end
        self.standings = standings
        self.awards = awards
    }

    init(evening: Evening, games: [(names: [String], log: [DartLogEntry])], end: Date = Date()) {
        self.init(start: evening.start, end: end,
                  standings: Evening.ranking(games), awards: SessionAward.awards(for: games))
    }

    /// How many sessions each winner has won, most first.
    static func wins(in sessions: [PastSession]) -> [(name: String, count: Int)] {
        Dictionary(grouping: sessions.compactMap(\.winner), by: \.id)
            .map { (name: $0.value[0].name, count: $0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }

    /// Who holds the belt after these sessions: the latest winner, and how
    /// often in a row they have kept it since taking it.
    static func champion(in sessions: [PastSession]) -> (name: String, defences: Int)? {
        let winners = sessions.sorted { $0.start > $1.start }.compactMap(\.winner)
        guard let holder = winners.first else { return nil }
        let reign = winners.prefix { $0.id == holder.id }.count
        return (holder.name, reign - 1)
    }

    private static let key = "evening.history"

    /// Newest first.
    static func load() -> [PastSession] {
        UserDefaults.standard.data(forKey: key)
            .flatMap { try? JSONDecoder().decode([PastSession].self, from: $0) } ?? []
    }

    /// Adds a session; one that is already there is left alone.
    static func add(_ session: PastSession) {
        var all = load()
        guard !all.contains(where: { $0.id == session.id }) else { return }
        all.append(session)
        store(all.sorted { $0.start > $1.start })
    }

    static func remove(_ id: UUID) {
        store(load().filter { $0.id != id })
    }

    static func clearAll() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    private static func store(_ sessions: [PastSession]) {
        if let data = try? JSONEncoder().encode(sessions) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
