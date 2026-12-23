import SwiftUI

/// Concentric rings that echo the double and triple rings on the board:
/// 1 = a single dot, 2 = dot and one ring, 3 = dot and two rings.
struct RingGlyph: View {
    var count: Int
    var color: Color
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            if count < 2 {
                // Same footprint as the double and triple glyphs, just fainter.
                Circle().strokeBorder(color.opacity(0.3), lineWidth: 2.5)
            }
            if count >= 3 {
                Circle().strokeBorder(color.opacity(0.9), lineWidth: 2.5)
            }
            if count >= 2 {
                Circle().strokeBorder(color.opacity(0.9), lineWidth: 2.5)
                    .padding(count >= 3 ? size * 0.2 : 0)
            }
            Circle()
                .fill(color)
                .frame(width: size * (count >= 3 ? 0.28 : (count == 2 ? 0.34 : 0.4)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Big pad button for games where "did you hit it?" is all that matters
/// (Around the Clock, Barney, Killer). A filled button is a solid key in its
/// colour with a darker lip under it, a gloss on the top half and slanted,
/// scoreboard-style lettering; an unfilled one is a quiet outline.
/// Colour is never the only signal: every button carries a word.
struct HitMissButton: View {
    var title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    /// 1, 2 or 3 draws the matching ring glyph beside the title.
    var rings: Int? = nil
    var tint: Color
    var filled: Bool = true
    var height: CGFloat = 64
    var action: () -> Void

    private let lip: CGFloat = 4

    /// The same forward lean as the number pad keys.
    private let lean = CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0)

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                // minHeight, not height: the button grows with larger text.
                HStack(spacing: 8) {
                    if let rings {
                        RingGlyph(count: rings, color: filled ? Theme.onAccent.opacity(0.85) : tint, size: 24)
                    }
                    if let systemImage { Image(systemName: systemImage).font(.title3.weight(.bold)) }
                    Text(title)
                        .font(OcheFont.scoreDisplay(titleSize))
                        .tracking(1.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .shadow(color: filled ? Color.white.opacity(0.28) : .clear, radius: 0, y: 1)
                        .transformEffect(lean)
                }
                if let subtitle {
                    Text(subtitle.uppercased())
                        .font(OcheFont.label(12))
                        .tracking(1.2)
                        .opacity(filled ? 0.72 : 0.85)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(filled ? Theme.onAccent : Theme.textSecondary)
            .background { face }
            .padding(.bottom, filled ? lip : 0)
            .background { if filled { underside } }
        }
        .buttonStyle(SquashButtonStyle())
    }

    private var titleSize: CGFloat { height >= 70 ? 30 : 26 }

    private var face: some View {
        let shape = RoundedRectangle(cornerRadius: Corner.lg, style: .continuous)
        return shape
            .fill(filled
                  ? AnyShapeStyle(LinearGradient(colors: [tint, tint.opacity(0.78)], startPoint: .top, endPoint: .bottom))
                  : AnyShapeStyle(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom)))
            .overlay {
                if filled {
                    // Gloss on the top half.
                    shape
                        .fill(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0)], startPoint: .top, endPoint: .center))
                        .allowsHitTesting(false)
                }
            }
            .overlay(
                shape
                    .strokeBorder(filled ? Color.white.opacity(0.3) : Color.white.opacity(0.12), lineWidth: 1)
                    .padding(0.5)
            )
            .clipShape(shape)
    }

    /// The darker edge below the key.
    private var underside: some View {
        RoundedRectangle(cornerRadius: Corner.lg, style: .continuous)
            .fill(tint)
            .overlay(RoundedRectangle(cornerRadius: Corner.lg, style: .continuous).fill(Color.black.opacity(0.5)))
    }
}
