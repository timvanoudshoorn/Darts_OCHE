import Foundation

/// One place for the rules about player names, so setup, stats and saved
/// preferences all agree on who is who.
enum PlayerName {
    /// Longest name kept. Long enough for real names, short enough that score
    /// cards and tabs never have to squeeze a pasted paragraph.
    static let maxLength = 20

    /// Trims surrounding spaces, collapses runs of whitespace (including line
    /// breaks) to one space, drops control characters and caps the length.
    static func clean(_ raw: String) -> String {
        var visible = ""
        visible.unicodeScalars.append(contentsOf: raw.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) || CharacterSet.whitespacesAndNewlines.contains($0)
        })
        let words = visible
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        return String(words.joined(separator: " ").prefix(maxLength))
    }

    /// Comparison key: "  Tim " and "tim" are the same player.
    static func key(_ name: String) -> String {
        clean(name).lowercased()
    }

    /// The automatic names given to unnamed seats ("Player", "Player 3").
    /// Their results are not stored as a personal profile.
    static func isPlaceholder(_ name: String) -> Bool {
        let parts = key(name).split(separator: " ")
        guard parts.first == "player" else { return false }
        return parts.count == 1 || (parts.count == 2 && Int(parts[1]) != nil)
    }

    /// Final names for a match: cleaned, empty seats named "Player N", and
    /// duplicates told apart ("Tim", "Tim 2") so stats never mix two people.
    static func resolve(_ raw: [String]) -> [String] {
        var used = Set<String>()
        var result: [String] = []
        for (index, entry) in raw.enumerated() {
            let base = clean(entry).isEmpty ? "Player \(index + 1)" : clean(entry)
            var candidate = base
            var suffix = 2
            while used.contains(key(candidate)) {
                candidate = "\(base.prefix(maxLength - 3)) \(suffix)"
                suffix += 1
            }
            used.insert(key(candidate))
            result.append(candidate)
        }
        return result
    }
}
