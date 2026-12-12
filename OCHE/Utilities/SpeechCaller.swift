import AVFoundation

/// The match announcer: recorded calls in `Resources/Announcer` (one clip per
/// visit total from 1 to 180, plus "Game on", "Bust" and "Game shot"), gated by
/// the user's caller setting. It never speaks player names.
final class SpeechCaller {
    static let shared = SpeechCaller()

    var isEnabled = true
    /// 0 to 1, from Settings.
    var volume: Float = 1

    private var player: AVAudioPlayer?

    private init() {}

    /// Calls a completed visit. There is no call for a visit that scored
    /// nothing.
    func callVisit(_ total: Int) {
        guard (1...180).contains(total) else { return }
        play("score_\(total)")
    }

    func callBust() { play("call_bust") }

    func callGameShot() { play("call_gameshot") }

    func callGameOn() { play("call_gameon") }

    /// A new call cuts off the previous one: the latest score matters most.
    private func play(_ clip: String) {
        guard isEnabled, let url = Bundle.main.url(forResource: clip, withExtension: "mp3") else { return }
        player?.stop()
        player = try? AVAudioPlayer(contentsOf: url)
        player?.volume = volume
        player?.play()
    }
}
