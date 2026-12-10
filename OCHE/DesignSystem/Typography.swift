import SwiftUI

/// Type ramp built on **Rajdhani** — a condensed, geometric sports/esports
/// typeface (think broadcast scoreboards and gaming HUDs). Bundled as static
/// weights and registered at launch by `FontLoader`, so these faces resolve by
/// PostScript name. If a face ever fails to load, SwiftUI falls back to the
/// system font gracefully.
enum OcheFont {
    /// Builds a custom font that scales with Dynamic Type (`relativeTo` a system
    /// text style chosen from the size) and never drops below 11 pt — the iOS
    /// minimum in `typography.md › Ensuring legibility`.
    private static func scaled(_ name: String, _ size: CGFloat) -> Font {
        let s = max(size, 11)
        let style: Font.TextStyle
        switch s {
        case 34...: style = .largeTitle
        case 24..<34: style = .title2
        case 18..<24: style = .title3
        case 15..<18: style = .body
        case 13..<15: style = .footnote
        default: style = .caption
        }
        return .custom(name, size: s, relativeTo: style)
    }

    // PostScript names of the bundled Rajdhani faces.
    private static let bold = "Rajdhani-Bold"
    private static let semibold = "Rajdhani-SemiBold"
    private static let medium = "Rajdhani-Medium"
    private static let regular = "Rajdhani-Regular"

    /// Big scoreboard numbers (remaining score, totals).
    static func scoreDisplay(_ size: CGFloat = 96) -> Font {
        // Tabular digits so a changing score never makes the layout jiggle.
        scaled(bold, size).monospacedDigit()
    }

    /// Section headings, mode titles.
    static func heading(_ size: CGFloat = 28) -> Font {
        scaled(semibold, size)
    }

    /// Number pad buttons.
    static func button(_ size: CGFloat = 30) -> Font {
        scaled(semibold, size)
    }

    /// Small uppercase labels / eyebrow text.
    static func label(_ size: CGFloat = 13) -> Font {
        scaled(medium, size)
    }

    /// Body copy.
    static func body(_ size: CGFloat = 16) -> Font {
        scaled(regular, size)
    }

    static func bodyBold(_ size: CGFloat = 16) -> Font {
        scaled(medium, size)
    }
}

/// Applies the uppercase tracking style used across headings and labels.
struct UppercaseImpact: ViewModifier {
    var size: CGFloat
    var color: Color = Theme.textPrimary

    func body(content: Content) -> some View {
        content
            .font(OcheFont.heading(size))
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

extension View {
    func ocheHeading(_ size: CGFloat = 28, color: Color = Theme.textPrimary) -> some View {
        modifier(UppercaseImpact(size: size, color: color))
    }
}
