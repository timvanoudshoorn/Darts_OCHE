import Foundation

/// Remembers the last setup per game mode (players, options, who starts), so
/// "the same as last time" is one tap on START instead of retyping names.
enum SetupMemory {
    struct Snapshot: Codable {
        /// Player names as typed; unnamed seats are stored as "".
        var names: [String]
        /// Mode options. `players` is left empty: names live in `names`.
        var config: GameLaunchConfig
        /// Only read for setups saved before `config.startMethod` existed.
        var throwForBull: Bool

        var startMethod: StartMethod {
            config.startMethod ?? (throwForBull ? .bullOff : .inOrder)
        }
    }

    private static func key(_ mode: GameMode) -> String { "setup.last.\(mode.rawValue)" }
    private static let lastModeKey = "setup.lastPlayedMode"

    /// The mode that was started most recently, with its setup: what the
    /// rematch card on the home screen offers.
    static func lastPlayed() -> (mode: GameMode, snapshot: Snapshot)? {
        guard let raw = UserDefaults.standard.string(forKey: lastModeKey),
              let mode = GameMode(rawValue: raw),
              let snapshot = load(mode) else { return nil }
        return (mode, snapshot)
    }

    static func load(_ mode: GameMode) -> Snapshot? {
        guard let data = UserDefaults.standard.data(forKey: key(mode)) else { return nil }
        // A snapshot from an older app version that no longer decodes is
        // simply ignored: setup then starts fresh.
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    static func save(_ mode: GameMode, names: [String], config: GameLaunchConfig) {
        var options = config
        options.players = []
        options.playerInputModes = []
        let snapshot = Snapshot(
            names: names.map { PlayerName.isPlaceholder($0) ? "" : $0 },
            config: options,
            throwForBull: config.startMethod == .bullOff
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: key(mode))
            UserDefaults.standard.set(mode.rawValue, forKey: lastModeKey)
        }
    }

    /// Puts a renamed player's new name into every remembered setup, so a
    /// rematch does not bring back the old one.
    static func rename(from oldName: String, to newName: String) {
        let oldKey = PlayerName.key(oldName)
        for mode in GameMode.allCases {
            guard var snapshot = load(mode) else { continue }
            snapshot.names = snapshot.names.map { PlayerName.key($0) == oldKey ? newName : $0 }
            if let data = try? JSONEncoder().encode(snapshot) {
                UserDefaults.standard.set(data, forKey: key(mode))
            }
        }
    }

    /// Forgets every mode's last setup (part of "Delete All Data").
    static func removeAll() {
        UserDefaults.standard.removeObject(forKey: lastModeKey)
        for mode in GameMode.allCases {
            UserDefaults.standard.removeObject(forKey: key(mode))
        }
    }
}
