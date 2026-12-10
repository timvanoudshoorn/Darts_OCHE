import SwiftUI

/// Central color & style palette for OCHE: a near-black navy canvas,
/// hairline-bordered surfaces and one brand accent, lime.
///
/// Colour carries meaning everywhere: lime is "act here" and "your turn",
/// green is a double or a finish, red is a triple, pink-red is a bust.
/// Some property names are older than their values (`cyan` is the accent).
enum Theme {
    // MARK: Base

    static let background = Color(hex: 0x0B0D12)
    static let surface = Color(hex: 0x161922)
    static let surfaceElevated = Color(hex: 0x1E222E)
    static let stroke = Color.white.opacity(0.07)
    /// Selected segment of a segmented control, idle avatar disc.
    static let segment = Color(hex: 0x2A2F3D)
    /// Highlighted row inside a list (the player on turn).
    static let rowHighlight = Color(hex: 0x232837)

    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.68)   // 9.0:1 on surface (was 0.55 → 6.1:1)
    static let textTertiary = Color.white.opacity(0.5)    // 5.2:1 on surface; was 0.28 → 2.5:1, failing WCAG AA

    // MARK: Accent palette

    /// The brand accent: buttons, the player on turn, highlights.
    static let accent = Color(hex: 0xC8F53C)
    /// Text and icons on top of a solid accent fill.
    static let onAccent = Color(hex: 0x0B0D12)
    /// Older name for `accent`.
    static let cyan = accent
    /// Secondary tint for triple-hits / Halve-It — genuinely distinct from
    /// both the brand accent and `bust` (previously this and `magenta`
    /// were the same color as `bust`).
    static let violet = Color(hex: 0x8B7CF6)
    static let magenta = Color(hex: 0x8B7CF6)
    static let green = Color(hex: 0x2FBE7A)
    static let amber = Color(hex: 0xF0B23E)

    /// Was a cyan→violet gradient; Direction F uses one confident accent
    /// instead, so both stops are the same color — every call site that
    /// renders this (big score numbers, headings, active-state borders)
    /// now gets a flat brand-accent fill rather than a rainbow blend.
    static let accentGradient = LinearGradient(
        colors: [cyan, cyan],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    // MARK: Ambient gradient colors (background glows) — kept as aliases
    // so existing call sites continue to compile.

    static let glowTeal = green
    static let glowSky = cyan
    static let glowPink = violet
    static let glowViolet = violet

    // MARK: Multiplier colors (drive number pad re-tint)

    static let single = Color.white
    static let double = green
    static let triple = Color(hex: 0xF05A4F)   // red, 5.2:1 on surface; double = green, single = white

    // MARK: Score card colors

    static let scoreHigh = Color.white
    static let scoreCheckout = green             // a finish is possible

    // MARK: Game mode accent colors

    static let modeAroundClock = green
    static let modeStandard = cyan
    static let modeCricket = Color(hex: 0x1FB6A6)
    static let modeCountUp = amber
    static let modeKiller = Color(hex: 0xEA6BC4)  // pink: was a near-twin of `bust` red
    static let modeHalveIt = violet
    static let modePractice170 = Color(hex: 0x4DA3FF)  // sky blue: the old orange was too close to the brand colour

    // MARK: Semantic helpers

    /// Genuinely distinct from `triple`/`magenta` now — see the type's doc
    /// comment for the bug this fixes.
    static let bust = Color(hex: 0xFF5F73)  // 6.0:1 on surface (was E2364A → 4.1:1, below 4.5:1)
    static let near = green

    /// Score colour for a remaining x01 score: green as soon as it can be
    /// finished this visit, white otherwise.
    static func scoreCardColor(forRemaining remaining: Int) -> Color {
        CheckoutTable.isCheckoutPossible(remaining) ? scoreCheckout : scoreHigh
    }

    /// Returns the tint color for a given dart multiplier.
    static func color(for multiplier: Multiplier) -> Color {
        switch multiplier {
        case .single: return single
        case .double: return double
        case .triple: return triple
        }
    }
}

extension Color {
    /// Convenience initializer from a packed RGB hex value, e.g. `0x00E5A0`.
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

/// Near-black background behind every screen, with one soft accent glow
/// at the top.
struct AmbientBackground: View {
    var body: some View {
        ZStack {
            Theme.background
                .ignoresSafeArea()

            RadialGradient(
                colors: [Theme.accent.opacity(0.10), .clear],
                center: .top, startRadius: 10, endRadius: 420
            )
            .ignoresSafeArea()
        }
    }
}

/// Deterministic pseudo-random generator so decorative textures look the
/// same on every launch instead of jittering on each redraw.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

/// Glassy card edge — a faint hairline border used to lift cards off the
/// near-black background, evoking frosted-glass panels.
struct WoodFrame: ViewModifier {
    var cornerRadius: CGFloat
    var lineWidth: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(Theme.stroke, lineWidth: lineWidth)
            )
    }
}

extension View {
    func woodFrame(cornerRadius: CGFloat, lineWidth: CGFloat = 1) -> some View {
        modifier(WoodFrame(cornerRadius: cornerRadius, lineWidth: lineWidth))
    }

    /// A flat brand-accent border — used for active-player cards and popups.
    func gradientBorder(cornerRadius: CGFloat, lineWidth: CGFloat = 1.5) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(Theme.accentGradient, lineWidth: lineWidth)
        )
    }

    /// The standard flat surface card: `Theme.surface` fill + a hairline
    /// border, replacing the `RoundedRectangle(...).fill(...).overlay(...)`
    /// pair duplicated across nearly every card in the app. Pass
    /// `isHighlighted` for active/winner states (a colored, thicker border
    /// instead of the default hairline). Composes fine with trailing
    /// modifiers like `.shadow(...)` chained after it.
    func cardStyle(cornerRadius: CGFloat = Corner.lg, isHighlighted: Bool = false, highlightColor: Color = Theme.cyan) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(LinearGradient(
                    colors: [Theme.surfaceElevated, Theme.surface],
                    startPoint: .top, endPoint: .bottom
                ))
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(
                    isHighlighted
                        ? AnyShapeStyle(highlightColor.opacity(0.6))
                        : AnyShapeStyle(LinearGradient(
                            colors: [Color.white.opacity(0.14), Color.white.opacity(0.04)],
                            startPoint: .top, endPoint: .bottom
                        )),
                    lineWidth: isHighlighted ? 2 : 1
                )
        )
        .shadow(color: isHighlighted ? highlightColor.opacity(0.25) : Color.black.opacity(0.35), radius: isHighlighted ? 14 : 8, y: 4)
    }
}

/// A mode badge: a rounded-square glass tile with the mode's SF Symbol
/// centered on top in its accent color — used in place of a plain icon tile.
struct DartboardBadge: View {
    var icon: String
    var accent: Color
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28)
                .fill(LinearGradient(
                    colors: [accent.opacity(0.28), Theme.surfaceElevated],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28)
                        .strokeBorder(accent.opacity(0.35), lineWidth: 1)
                )
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(accent)
        }
        .frame(width: size, height: size)
    }
}
