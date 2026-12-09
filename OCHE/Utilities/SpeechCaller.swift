import AVFoundation

/// Spoken "caller" for scores and game events (like a pub referee), gated by
/// the user's caller setting. Uses the system speech synthesizer, so it needs
/// no bundled audio.
final class SpeechCaller {
    static let shared = SpeechCaller()

    var isEnabled = true

    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    /// Calls a completed visit: "One hundred and eighty!" for a max, the plain
    /// number otherwise. A zero visit is called "No score".
    func callVisit(_ total: Int) {
        switch total {
        case 180: speak("One hundred and eighty!", rate: 0.46, pitch: 1.1)
        case 0: speak("No score")
        default: speak(String(total))
        }
    }

    func callBust() { speak("Bust") }

    func callGameShot(_ winner: String) {
        speak("Game shot, \(winner)", rate: 0.46, pitch: 1.05)
    }

    func callNextPlayer(_ name: String) { speak(name) }

    private func speak(_ text: String, rate: Float = 0.5, pitch: Float = 1.0) {
        guard isEnabled else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = rate
        utterance.pitchMultiplier = pitch
        synthesizer.speak(utterance)
    }
}
