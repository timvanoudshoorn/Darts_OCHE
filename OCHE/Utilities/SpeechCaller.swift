import AVFoundation

/// The match announcer: recorded calls in `Resources/Announcer` (one clip per
/// visit total from 1 to 180, plus "Game on", "Bust", "No score", "You
/// require" and "Game shot"), gated by the user's caller setting. It never
/// speaks player names.
final class SpeechCaller {
    static let shared = SpeechCaller()

    var isEnabled = true
    /// 0 to 1, from Settings.
    var volume: Float = 1

    /// The call being played, and any queued behind it.
    private var players: [AVAudioPlayer] = []

    private init() {}

    /// Calls a completed visit, "No score" for nothing.
    func callVisit(_ total: Int) {
        guard (0...180).contains(total) else { return }
        play(total == 0 ? "no_score" : "score_\(total)")
    }

    /// "You require 40", after whatever is still being said. Only for scores
    /// that can be finished (170 and lower).
    func callRequire(_ remaining: Int) {
        guard CheckoutTable.isCheckoutPossible(remaining) else { return }
        // A turn later, so the call for the last visit (or "Game on") is
        // already playing and this one queues behind it.
        DispatchQueue.main.async {
            self.queue("you_require")
            self.queue(self.number(remaining))
        }
    }

    func callBust() { play("call_bust") }

    func callGameShot() { play("call_gameshot") }

    func callGameOn() { play("call_gameon") }

    /// "Game shot, and the second leg": `number` is how many legs the winner
    /// now has. Past the recorded ordinals it is just "the leg".
    func callLegWon(number: Int) { play((1...4).contains(number) ? "game_shot_leg_\(number)" : "game_shot_leg") }

    /// "Game shot, and the second set", the same way.
    func callSetWon(number: Int) { play((1...4).contains(number) ? "game_shot_set_\(number)" : "game_shot_set") }

    /// Cuts off anything still being said.
    func stop() {
        players.forEach { $0.stop() }
        players = []
    }

    /// The plain number. A few visit totals have a joke call of their own,
    /// which does not fit after "You require".
    private func number(_ n: Int) -> String {
        Bundle.main.url(forResource: "number_\(n)", withExtension: "mp3") != nil ? "number_\(n)" : "score_\(n)"
    }

    private func makePlayer(_ clip: String) -> AVAudioPlayer? {
        guard isEnabled, let url = Bundle.main.url(forResource: clip, withExtension: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.volume = volume
        player.prepareToPlay()
        return player
    }

    /// A new call cuts off the previous one: the latest score matters most.
    private func play(_ clip: String) {
        guard let player = makePlayer(clip) else { return }
        stop()
        players = [player]
        player.play()
    }

    /// Plays after everything queued so far.
    private func queue(_ clip: String) {
        guard let player = makePlayer(clip) else { return }
        players.removeAll { !$0.isPlaying }
        // The clips end on a little silence; starting just before it keeps
        // the words together.
        let wait = players.map { max(0, $0.duration - $0.currentTime - 0.08) }.reduce(0, +)
        player.play(atTime: player.deviceCurrentTime + wait)
        players.append(player)
    }
}
