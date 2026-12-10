import SwiftUI

/// In-game question card for typed visit totals ("How many darts did you use
/// to finish?"). Replaces the system dialog with the game's own look: a dimmed
/// board, a raised card with a hairline, and big numbered tiles with one dart
/// pip per dart.
struct VisitQuestionCard: View {
    struct Option: Identifiable {
        var id: Int { value }
        var value: Int
        var caption: String
    }

    var title: String
    var subtitle: String
    var options: [Option]
    var accent: Color
    var onPick: (Int) -> Void
    var onCancel: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityHidden(true)

            VStack(spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title.uppercased())
                            .font(OcheFont.heading(20))
                            .foregroundStyle(Theme.textPrimary)
                        Text(subtitle)
                            .font(OcheFont.body(14))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 8)
                    Button(action: onCancel) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Theme.surface))
                            .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1.5))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityLabel("Cancel")
                }

                HStack(spacing: 10) {
                    ForEach(options) { option in
                        Button { onPick(option.value) } label: {
                            VStack(spacing: 6) {
                                Text("\(option.value)")
                                    .font(OcheFont.scoreDisplay(40))
                                HStack(spacing: 4) {
                                    ForEach(0..<3, id: \.self) { i in
                                        Circle()
                                            .fill(i < option.value ? accent : Theme.textTertiary.opacity(0.35))
                                            .frame(width: 7, height: 7)
                                    }
                                }
                                .accessibilityHidden(true)
                                Text(option.caption.uppercased())
                                    .font(OcheFont.label(11))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 104)
                            .background(
                                RoundedRectangle(cornerRadius: Corner.lg)
                                    .fill(LinearGradient(colors: [accent.opacity(0.18), Theme.surfaceElevated], startPoint: .top, endPoint: .bottom))
                            )
                            .overlay(RoundedRectangle(cornerRadius: Corner.lg).strokeBorder(accent.opacity(0.5), lineWidth: 1.5))
                            .foregroundStyle(Theme.textPrimary)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .accessibilityLabel("\(option.value) \(option.value == 1 ? "dart" : "darts")")
                    }
                }
            }
            .padding(Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: 28)
                    .fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom))
            )
            .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .shadow(color: .black.opacity(0.6), radius: 24, y: -6)
            .padding(12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
