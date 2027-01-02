import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Players and match history as one file, so they survive deleting the app or
/// moving to another phone. Walk-on songs are not included.
struct Backup: Codable, Equatable {
    struct Player: Codable, Equatable {
        var name: String
        var createdAt: Date
        var colorHex: Int
        var photo: Data?
        var favouriteDouble: Int
        /// Optional: backups from older builds do not have it.
        var favouriteDoubles: [Int]? = nil
        var nickname: String? = nil
    }

    struct Match: Codable, Equatable {
        var id: UUID
        var date: Date
        var mode: String
        var playerNames: [String]
        var winnerIndex: Int?
        var stats: [MatchStatistics]
        var darts: [DartLogEntry]
        var dailyKey: String? = nil
    }

    var version = 1
    var players: [Player]
    var matches: [Match]
    /// Finished sessions. Optional: backups from older builds do not have it.
    var sessions: [PastSession]? = nil

    func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    static func decode(_ data: Data) throws -> Backup {
        try JSONDecoder().decode(Backup.self, from: data)
    }

    /// Everything that is on this phone now.
    static func current(in context: ModelContext) throws -> Backup {
        let profiles = try context.fetch(FetchDescriptor<PlayerProfile>())
        let records = try context.fetch(FetchDescriptor<MatchRecord>())
        return Backup(
            players: profiles.map {
                Player(name: $0.name, createdAt: $0.createdAt, colorHex: $0.colorHex, photo: $0.photoData, favouriteDouble: $0.favouriteDouble, favouriteDoubles: $0.favouriteDoubles, nickname: $0.nickname)
            },
            matches: records.map {
                Match(id: $0.id, date: $0.date, mode: $0.modeRaw, playerNames: $0.playerNames, winnerIndex: $0.winnerIndex, stats: $0.stats, darts: $0.dartLog, dailyKey: $0.dailyKey)
            },
            sessions: PastSession.load()
        )
    }

    /// Adds what is missing; nothing on the phone is overwritten or removed.
    /// Returns how many matches and players were added.
    @discardableResult
    func restore(into context: ModelContext) throws -> (matches: Int, players: Int) {
        var profiles = try context.fetch(FetchDescriptor<PlayerProfile>())
        var records = try context.fetch(FetchDescriptor<MatchRecord>())

        (sessions ?? []).forEach(PastSession.add)

        var addedPlayers = 0
        for player in players where !profiles.contains(where: { PlayerName.key($0.name) == PlayerName.key(player.name) }) {
            let new = PlayerProfile(name: player.name)
            new.createdAt = player.createdAt
            new.colorHex = player.colorHex
            new.photoData = player.photo
            new.favouriteDouble = player.favouriteDouble
            new.favouriteDoubles = player.favouriteDoubles ?? []
            new.nickname = player.nickname ?? ""
            context.insert(new)
            profiles.append(new)
            addedPlayers += 1
        }

        let known = Set(records.map(\.id))
        var addedMatches = 0
        for match in matches where !known.contains(match.id) {
            let record = MatchRecord(
                mode: GameMode(rawValue: match.mode) ?? .standard,
                playerNames: match.playerNames,
                winnerIndex: match.winnerIndex,
                stats: match.stats,
                dartLog: match.darts
            )
            record.id = match.id
            record.dailyKey = match.dailyKey
            record.date = match.date
            context.insert(record)
            records.append(record)
            addedMatches += 1
        }

        if addedPlayers > 0 || addedMatches > 0 {
            for profile in profiles { profile.rebuild(from: records) }
            try context.save()
        }
        return (addedMatches, addedPlayers)
    }
}

/// The backup as the file the system's save dialog writes.
struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
