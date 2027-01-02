import SwiftUI
import SwiftData

extension Array where Element == PlayerProfile {
    /// The nickname in quotes, if this player has one.
    func nickname(of name: String) -> String? {
        guard let nickname = profile(named: name)?.nickname, !nickname.isEmpty else { return nil }
        return "\"\(nickname)\""
    }
}
import UIKit

/// The colours a player can choose from. All are light enough for dark text.
enum PlayerPalette {
    static let colors: [Int] = [
        0xC8F53C, 0x4DA3FF, 0xEA6BC4, 0xF0B23E, 0x8B7CF6,
        0x1FB6A6, 0xF05A4F, 0x2FBE7A, 0xFF8A3D, 0xE6E8EE,
    ]

    /// The colour of a player who never picked one: stable per name.
    static func automatic(for name: String) -> Int {
        let sum = PlayerName.key(name).unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return colors[sum % colors.count]
    }

    static func color(_ hex: Int) -> Color { Color(hex: UInt32(hex)) }
}

extension Array where Element == PlayerProfile {
    func profile(named name: String) -> PlayerProfile? {
        let key = PlayerName.key(name)
        return first { PlayerName.key($0.name) == key }
    }

    /// The chosen colour of the player with this name, or their automatic one.
    func color(for name: String) -> Color {
        let chosen = profile(named: name)?.colorHex ?? 0
        return PlayerPalette.color(chosen != 0 ? chosen : PlayerPalette.automatic(for: name))
    }
}

/// A player's photo, or their initial on their colour. Looks the player up by
/// name, so every screen shows the same face.
struct PlayerAvatar: View {
    let name: String
    /// Adds an accent ring: it is this player's turn.
    var isActive: Bool = false
    var size: CGFloat = 32

    @Query private var profiles: [PlayerProfile]

    var body: some View {
        let profile = profiles.profile(named: name)
        let chosen = profile?.colorHex ?? 0
        AvatarCircle(
            name: name,
            colorHex: chosen != 0 ? chosen : PlayerPalette.automatic(for: name),
            photo: profile?.photoData,
            size: size
        )
        .overlay {
            if isActive {
                Circle().strokeBorder(Theme.accent, lineWidth: 2).padding(-3)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The drawing part of an avatar, also used for the preview while editing.
struct AvatarCircle: View {
    let name: String
    let colorHex: Int
    let photo: Data?
    let size: CGFloat

    private static let cache = NSCache<NSData, UIImage>()

    private var image: UIImage? {
        guard let photo else { return nil }
        if let cached = Self.cache.object(forKey: photo as NSData) { return cached }
        guard let decoded = UIImage(data: photo) else { return nil }
        Self.cache.setObject(decoded, forKey: photo as NSData)
        return decoded
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(PlayerPalette.color(colorHex), lineWidth: max(1.5, size * 0.05)))
            } else {
                Text(String(PlayerName.clean(name).prefix(1)).uppercased())
                    .font(.custom("Rajdhani-Bold", fixedSize: size * 0.52))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: size, height: size)
                    .background(Circle().fill(PlayerPalette.color(colorHex)))
            }
        }
    }
}
