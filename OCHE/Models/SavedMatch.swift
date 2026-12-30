import SwiftUI
import SwiftData

/// The match that was left unfinished, so it can be picked up later: after
/// "Save for Later", or when iOS closed the app. Only one is kept.
struct SavedMatch: Codable {
    var id: UUID
    var mode: GameMode
    var config: GameLaunchConfig
    /// The engine's state, encoded.
    var state: Data
    /// Last time this match was thrown in during an evening session; `nil`
    /// outside one. Optional so older saved matches still decode.
    var eveningAt: Date? = nil

    private static let key = "match.saved"

    /// The match on screen right now.
    static var activeID: UUID? = nil

    static func load() -> SavedMatch? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(SavedMatch.self, from: $0) }
    }

    static func save(_ match: SavedMatch) {
        if let data = try? JSONEncoder().encode(match) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// Forgets the saved match only if it is the one on screen: leaving a new
    /// match before the first dart must not delete an older saved one.
    static func discardActive() {
        if load()?.id == activeID { clear() }
    }
}

extension GameEngineBase {
    /// Puts a saved state back when `id` is the saved match.
    func resume(_ id: UUID?) -> Self {
        if let id, let saved = SavedMatch.load(), saved.id == id,
           let state = try? JSONDecoder().decode(State.self, from: saved.state) {
            restore(state)
        }
        return self
    }
}

/// Saves the match after every change and forgets it once it is finished.
private struct MatchKeeper<Game: Codable & Equatable>: ViewModifier {
    struct Progress: Equatable {
        var game: Game
        var isOver: Bool
    }

    let progress: Progress
    let mode: GameMode
    let config: GameLaunchConfig
    @State private var newID = UUID()
    @Environment(\.modelContext) private var modelContext

    private var id: UUID { config.resumeID ?? newID }

    func body(content: Content) -> some View {
        content
            .onAppear { SavedMatch.activeID = id }
            .onChange(of: progress) { now in
                if now.isOver {
                    SavedMatch.discardActive()
                } else if let state = try? JSONEncoder().encode(now.game) {
                    let old = SavedMatch.load()
                    var match = SavedMatch(id: id, mode: mode, config: config, state: state)
                    match.eveningAt = Evening.load() != nil ? Date() : (old?.id == id ? old?.eveningAt : nil)
                    // This match takes the place of another unfinished one.
                    if let old, old.id != id { Evening.keepLegs(of: old, in: modelContext) }
                    SavedMatch.save(match)
                }
            }
    }
}

extension View {
    func keepsMatch<Game: Codable & Equatable>(_ game: Game, isOver: Bool, mode: GameMode, config: GameLaunchConfig) -> some View {
        modifier(MatchKeeper(progress: .init(game: game, isOver: isOver), mode: mode, config: config))
    }
}
