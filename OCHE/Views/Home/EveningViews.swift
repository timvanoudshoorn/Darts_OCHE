import SwiftUI

/// The ranking to show when an evening is closed.
struct EveningResult: Identifiable {
    let id = UUID()
    var standings: [EveningStanding]
}

/// Column titles and one row per player.
private struct EveningTable: View {
    var standings: [EveningStanding]

    var body: some View {
        VStack(spacing: 6) {
            row("", "LEGS", "GEM.", "UITWORP", header: true)
            ForEach(standings) { line in
                row(line.name,
                    "\(line.legs)",
                    String(format: "%.1f", line.average),
                    line.highestCheckout > 0 ? "\(line.highestCheckout)" : "-")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(line.name): \(line.legs) legs, gemiddelde \(String(format: "%.1f", line.average)), hoogste uitworp \(line.highestCheckout)")
            }
        }
    }

    private func row(_ name: String, _ legs: String, _ average: String, _ checkout: String, header: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(name)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(legs)
                .foregroundStyle(header ? Theme.textTertiary : Theme.accent)
                .frame(width: 44, alignment: .trailing)
            Text(average)
                .frame(width: 52, alignment: .trailing)
            Text(checkout)
                .frame(width: 68, alignment: .trailing)
        }
        .font(header ? OcheFont.label(11) : OcheFont.heading(19))
        .foregroundStyle(header ? Theme.textTertiary : Theme.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// "Vanavond" on the home screen, only while an evening is running.
struct EveningCard: View {
    var standings: [EveningStanding]
    var onEnd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Vanavond")
                .font(OcheFont.heading(22))
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if standings.isEmpty {
                Text("Speel een leg 301 of 501 om de stand te vullen.")
                    .font(OcheFont.body(15))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                EveningTable(standings: standings)
            }
            Button(action: onEnd) {
                GhostKey(title: "AVOND AFSLUITEN", height: 44)
            }
            .buttonStyle(SquashButtonStyle())
            .padding(.top, Spacing.sm)
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: true, highlightColor: Theme.accent)
    }
}

/// The end of an evening: the winner and the top three.
struct EveningSummaryView: View {
    var standings: [EveningStanding]
    var onDone: () -> Void

    private var winner: EveningStanding? {
        standings.first.flatMap { $0.legs > 0 ? $0 : nil }
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            FitOrScroll {
                VStack(spacing: Spacing.lg) {
                    Spacer(minLength: 0)
                    Text("WINNAAR VAN DE AVOND")
                        .font(OcheFont.label(14))
                        .tracking(3)
                        .foregroundStyle(Theme.textSecondary)
                    if let winner {
                        PlayerAvatar(name: winner.name, size: 96)
                        Text(winner.name.uppercased())
                            .font(OcheFont.scoreDisplay(68))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                    } else {
                        Text("GEEN WINNAAR")
                            .font(OcheFont.scoreDisplay(44))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    if !standings.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            Text("TOP 3")
                                .font(OcheFont.label(13))
                                .foregroundStyle(Theme.textSecondary)
                            EveningTable(standings: Array(standings.prefix(3)))
                        }
                        .padding(Spacing.lg)
                        .cardStyle(cornerRadius: Corner.xl)
                    }
                    Spacer(minLength: 0)
                    Button(action: onDone) {
                        ActionKey(title: "KLAAR", height: 56)
                    }
                    .buttonStyle(SquashButtonStyle())
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
            }
        }
        .preferredColorScheme(.dark)
    }
}
