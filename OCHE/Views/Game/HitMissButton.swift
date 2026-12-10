import SwiftUI

/// Big pad button for games where "did you hit it?" is all that matters
/// (Around the Clock, Killer). Colour is never the only signal: every button
/// carries a word, and HIT also carries a check mark.
struct HitMissButton: View {
    var title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    var tint: Color
    var filled: Bool = true
    var height: CGFloat = 64
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                // minHeight, not height: the button grows with larger text.
                HStack(spacing: 8) {
                    if let systemImage { Image(systemName: systemImage).font(.title3.weight(.bold)) }
                    Text(title).font(OcheFont.button(24))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                if let subtitle {
                    Text(subtitle).font(OcheFont.label(12)).opacity(0.85)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, minHeight: height)
            .background(RoundedRectangle(cornerRadius: Corner.lg).fill(filled ? tint.opacity(0.2) : Theme.surfaceElevated))
            .overlay(RoundedRectangle(cornerRadius: Corner.lg).strokeBorder(filled ? tint : Theme.stroke, lineWidth: filled ? 2 : 1))
            .foregroundStyle(filled ? tint : Theme.textSecondary)
        }
        .buttonStyle(SquashButtonStyle())
    }
}
