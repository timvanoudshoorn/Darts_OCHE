import Foundation
import AVFoundation

/// Walk-on music: a song per player, copied into the app so it keeps working
/// when the original file moves.
enum WalkOnStore {
    /// How long a walk-on plays.
    static let seconds: Double = 12

    private static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WalkOn", isDirectory: true)
    }

    static func url(for file: String) -> URL {
        folder.appendingPathComponent(file)
    }

    /// Copies a picked file into the app and returns its new file name.
    /// Fails for files the phone cannot play.
    static func importFile(_ source: URL) throws -> String {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + "." + (source.pathExtension.isEmpty ? "mp3" : source.pathExtension)
        let target = url(for: name)
        try FileManager.default.copyItem(at: source, to: target)
        do {
            _ = try AVAudioPlayer(contentsOf: target)
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
        return name
    }

    static func delete(_ file: String?) {
        guard let file else { return }
        try? FileManager.default.removeItem(at: url(for: file))
    }

    static func removeAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Plays one walk-on at a time.
final class WalkOnPlayer {
    private var player: AVAudioPlayer?

    func play(_ file: String, from start: Double) {
        stop()
        player = try? AVAudioPlayer(contentsOf: WalkOnStore.url(for: file))
        if let player, start < player.duration { player.currentTime = start }
        player?.play()
    }

    /// Fades out instead of cutting off.
    func stop() {
        guard let old = player else { return }
        player = nil
        old.setVolume(0, fadeDuration: 0.4)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { old.stop() }
    }
}
