import SwiftUI

/// The number to throw at, as a solid key with a soft glow and a thin
/// bright ring, so it is the first thing seen on the screen.
struct TargetBadge: View {
    let text: String
    var accent: Color = Theme.accent
    var width: CGFloat = 112
    var height: CGFloat = 84

    var body: some View {
        Text(text)
            .font(OcheFont.scoreDisplay(54))
            .foregroundStyle(Theme.onAccent)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(.numericText())
            .frame(width: width, height: height)
            .background(
                RoundedRectangle(cornerRadius: Corner.xl, style: .continuous)
                    .fill(LinearGradient(colors: [accent, accent.opacity(0.78)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Corner.xl, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    .padding(1)
            )
            .background(
                // A lip under the key, like a physical button.
                RoundedRectangle(cornerRadius: Corner.xl, style: .continuous)
                    .fill(accent.opacity(0.55))
                    .overlay(RoundedRectangle(cornerRadius: Corner.xl, style: .continuous).fill(Color.black.opacity(0.35)))
                    .offset(y: 4)
            )
            .shadow(color: accent.opacity(0.4), radius: 18, y: 4)
            .accessibilityHidden(true)
    }
}
