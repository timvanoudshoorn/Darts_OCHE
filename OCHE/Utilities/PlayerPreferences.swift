import Foundation

/// Per-player preferences that follow a player (by name) into every game.
enum PlayerPreferences {
    private static let key = "player.preferredInput"

    private static func normalized(_ name: String) -> String {
        PlayerName.key(name)
    }

    private static func load() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    /// How this player likes to enter scores, if they ever chose.
    static func inputMode(for name: String) -> InputMode? {
        load()[normalized(name)].flatMap(InputMode.init(rawValue:))
    }

    /// Moves a renamed player's preferences to the new name.
    static func rename(from oldName: String, to newName: String) {
        var all = load()
        guard let value = all.removeValue(forKey: normalized(oldName)) else { return }
        all[normalized(newName)] = value
        UserDefaults.standard.set(all, forKey: key)
    }

    /// Forgets every player's preferences (part of "Delete All Data").
    static func removeAll() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func setInputMode(_ mode: InputMode, for name: String) {
        let key = normalized(name)
        guard !key.isEmpty else { return }
        var all = load()
        all[key] = mode.rawValue
        UserDefaults.standard.set(all, forKey: Self.key)
    }
}
