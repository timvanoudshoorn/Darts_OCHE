import SwiftUI

/// One player's score card in a 301/501 match. The player on turn gets an
/// accent ring and glow; their score turns green once it can be finished.
struct ScoreCard: View {
    var playerName: String
    var remaining: Int
    var isActive: Bool
    var accent: Color
    var subtitle: String? = nil
    /// Smaller layout when 3+ players share one row.
    var compact: Bool = false

    @State private var slamScale: CGFloat = 1.0

    private var canFinish: Bool { CheckoutTable.isCheckoutPossible(remaining) }
    private var scoreColor: Color {
        if isActive { return Theme.scoreCardColor(forRemaining: remaining) }
        return Color.white.opacity(0.9)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                if isActive {
                    Circle()
                        .fill(accent)
                        .frame(width: 7, height: 7)
                }
                Text(playerName)
                    .font(OcheFont.bodyBold(compact ? 13 : 15))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            Text("\(remaining)")
                .font(OcheFont.scoreDisplay(compact ? 38 : 70))
                .foregroundStyle(scoreColor)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .contentTransition(.numericText())
                .scaleEffect(slamScale, anchor: .leading)
                .animation(.default, value: remaining)

            if let subtitle {
                Text(subtitle)
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(.horizontal, compact ? 8 : 14)
        .padding(.vertical, compact ? 8 : 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: isActive, highlightColor: accent)
        .onChange(of: remaining) { _ in
            withAnimation(Motion.impact) {
                slamScale = 1.06
            }
            withAnimation(Motion.impact.delay(0.08)) {
                slamScale = 1.0
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(playerName), \(remaining) remaining\(isActive && canFinish ? ", checkout possible" : "")\(isActive ? ", current turn" : "")\(subtitle.map { ", " + $0 } ?? "")")
    }
}

/// Players as rows of one table, for 3 or 4 players: easier to compare than
/// narrow cards side by side. The row of the player on turn is taller.
struct PlayerTable: View {
    struct Row {
        var name: String
        var note: String
        var value: Int
        var isActive: Bool
        /// Green number: this score can be finished.
        var isFinish: Bool = false
    }

    let rows: [Row]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Rectangle()
                        .fill(Color.white.opacity(0.06))
                        .frame(height: 1)
                }
                rowView(row)
            }
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Corner.xl))
        .overlay(RoundedRectangle(cornerRadius: Corner.xl).strokeBorder(Theme.stroke, lineWidth: 1))
    }

    private func rowView(_ row: Row) -> some View {
        HStack(spacing: 10) {
            PlayerInitial(name: row.name, isActive: row.isActive, size: 28)

            VStack(alignment: .leading, spacing: 0) {
                Text(row.name)
                    .font(OcheFont.bodyBold(16))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                if row.isActive, !row.note.isEmpty {
                    Text(row.note)
                        .font(OcheFont.body(13))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

            Spacer(minLength: 4)

            if !row.isActive {
                Text(row.note)
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Text("\(row.value)")
                .font(OcheFont.scoreDisplay(row.isActive ? 46 : 28))
                .foregroundStyle(row.isFinish && row.isActive ? Theme.scoreCheckout : Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(minWidth: 56, alignment: .trailing)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 14)
        .frame(minHeight: row.isActive ? 68 : 46)
        .background(row.isActive ? Theme.rowHighlight : Color.clear)
        .overlay(alignment: .leading) {
            if row.isActive {
                Rectangle().fill(Theme.accent).frame(width: 3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name), \(row.value)\(row.note.isEmpty ? "" : ", " + row.note)\(row.isActive ? ", current turn" : "")")
    }
}

/// A player's initial in a disc; solid accent for the player on turn.
struct PlayerInitial: View {
    let name: String
    var isActive: Bool = false
    var size: CGFloat = 32

    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.custom("Rajdhani-Bold", fixedSize: size * 0.52))
            .foregroundStyle(isActive ? Theme.onAccent : Theme.textPrimary)
            .frame(width: size, height: size)
            .background(Circle().fill(isActive ? Theme.accent : Theme.segment))
            .accessibilityHidden(true)
    }
}

/// The up-to-3 darts thrown this turn, as three equal slots.
struct DartsThisTurnView: View {
    var darts: [Dart]
    var accent: Color

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                let dart = i < darts.count ? darts[i] : nil
                ZStack {
                    if let dart {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Theme.surfaceElevated)
                        Text(dart.label)
                            .font(OcheFont.button(20))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .padding(.horizontal, 2)
                            .foregroundStyle(dart.isMiss ? Theme.textTertiary : dart.multiplier.color)
                    } else {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.white.opacity(0.10), lineWidth: 1.5)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 42)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(darts.isEmpty ? "No darts thrown yet this turn" : "Thrown: " + darts.map(\.fullLabel).joined(separator: ", "))
    }
}
