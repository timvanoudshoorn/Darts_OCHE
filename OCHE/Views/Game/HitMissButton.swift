import SwiftUI

/// Big pad button for games where "did you hit it?" is all that matters
/// (Around the Clock, Barney, Killer). A filled button is a solid key in its
/// colour with a darker lip under it; an unfilled one is a quiet outline.
/// Colour is never the only signal: every button carries a word.
struct HitMissButton: View {
    var title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    var tint: Color
    var filled: Bool = true
    var height: CGFloat = 64
    var action: () -> Void

    private let lip: CGFloat = 4

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                // minHeight, not height: the button grows with larger text.
                HStack(spacing: 8) {
                    if let systemImage { Image(systemName: systemImage).font(.title3.weight(.bold)) }
                    Text(title)
                        .font(OcheFont.button(24))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                if let subtitle {
                    Text(subtitle)
                        .font(OcheFont.label(12))
                        .opacity(filled ? 0.7 : 0.85)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(filled ? Theme.onAccent : Theme.textSecondary)
            .background { face }
            .padding(.bottom, filled ? lip : 0)
            .background { if filled { underside } }
        }
        .buttonStyle(SquashButtonStyle())
    }

    private var face: some View {
        RoundedRectangle(cornerRadius: Corner.lg, style: .continuous)
            .fill(filled
                  ? AnyShapeStyle(LinearGradient(colors: [tint, tint.opacity(0.8)], startPoint: .top, endPoint: .bottom))
                  : AnyShapeStyle(Theme.surfaceElevated))
            .overlay(
                RoundedRectangle(cornerRadius: Corner.lg, style: .continuous)
                    .strokeBorder(filled ? Color.white.opacity(0.3) : Theme.stroke, lineWidth: 1)
                    .padding(0.5)
            )
    }

    /// The darker edge below the key.
    private var underside: some View {
        RoundedRectangle(cornerRadius: Corner.lg, style: .continuous)
            .fill(tint)
            .overlay(RoundedRectangle(cornerRadius: Corner.lg, style: .continuous).fill(Color.black.opacity(0.45)))
    }
}
