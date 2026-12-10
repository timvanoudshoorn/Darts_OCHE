import SwiftUI

/// A mode-list row: the mode's colour as a bar, title, what the game is, and
/// a chevron.
struct ModeCard: View {
    let mode: GameMode

    var body: some View {
        HStack(spacing: 14) {
            Capsule()
                .fill(mode.accentColor)
                .frame(width: 5, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(mode.title)
                    .font(OcheFont.heading(20))
                    .foregroundStyle(Theme.textPrimary)
                Text(mode.subtitle)
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer(minLength: Spacing.sm)

            Image(systemName: "chevron.right")
                .symbolFont(14, weight: .bold)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .frame(minHeight: 74)
        .cardStyle(cornerRadius: Corner.xl)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(mode.title). \(mode.subtitle)")
    }
}
