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
    /// Legs and sets won; nil when the match does not have them.
    var legs: Int? = nil
    var sets: Int? = nil

    @State private var slamScale: CGFloat = 1.0

    private var canFinish: Bool { CheckoutTable.isCheckoutPossible(remaining) }
    private var scoreColor: Color {
        if isActive { return Theme.scoreCardColor(forRemaining: remaining) }
        return Color.white.opacity(0.9)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                PlayerAvatar(name: playerName, isActive: isActive, size: compact ? 18 : 24)
                    .padding(.trailing, 2)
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

            if let legs {
                WonBadges(legs: legs, sets: sets, compact: compact)
                    .padding(.bottom, 4)
            }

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
        .overlay {
            if isActive {
                RoundedRectangle(cornerRadius: Corner.xl)
                    .fill(LinearGradient(colors: [accent.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center))
                    .allowsHitTesting(false)
            }
        }
        .onChange(of: remaining) { _ in
            withAnimation(Motion.impact) {
                slamScale = 1.06
            }
            withAnimation(Motion.impact.delay(0.08)) {
                slamScale = 1.0
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(playerName), \(remaining) remaining\(isActive && canFinish ? ", checkout possible" : "")\(isActive ? ", current turn" : "")\(legs.map { ", \($0) legs won" } ?? "")\(sets.map { ", \($0) sets won" } ?? "")\(subtitle.map { ", " + $0 } ?? "")")
    }
}

/// The legs (and sets) a player has won, as big solid numbers.
struct WonBadges: View {
    var legs: Int
    var sets: Int?
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let sets {
                badge("SETS", "S", sets, filled: true)
            }
            badge("LEGS", "L", legs, filled: sets == nil)
        }
        .accessibilityHidden(true)
    }

    private func badge(_ long: String, _ short: String, _ count: Int, filled: Bool) -> some View {
        HStack(spacing: 4) {
            Text(compact ? short : long)
                .font(OcheFont.label(11))
            Text("\(count)")
                .font(OcheFont.heading(compact ? 16 : 19))
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, compact ? 5 : 8)
        .padding(.vertical, 1)
        .background(Capsule().fill(filled ? Theme.accent : Theme.surfaceElevated))
        .foregroundStyle(filled ? Theme.onAccent : Theme.textPrimary)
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
        var legs: Int? = nil
        var sets: Int? = nil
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
            PlayerAvatar(name: row.name, isActive: row.isActive, size: 28)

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

            if let legs = row.legs {
                WonBadges(legs: legs, sets: row.sets, compact: true)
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
        .accessibilityLabel("\(row.name), \(row.legs.map { "\($0) legs won, " } ?? "")\(row.sets.map { "\($0) sets won, " } ?? "")\(row.value)\(row.note.isEmpty ? "" : ", " + row.note)\(row.isActive ? ", current turn" : "")")
    }
}

/// The current visit in one card: the board with this visit's darts on the
/// left, the three darts as chips and the visit total on the right.
struct VisitStrip: View {
    var darts: [Dart]
    var accent: Color

    var body: some View {
        HStack(spacing: 12) {
            Dartboard(hits: darts)
                .frame(width: 108, height: 108)

            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        chip(i < darts.count ? darts[i] : nil)
                    }
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("THIS VISIT")
                        .font(OcheFont.label(12))
                        .tracking(1.2)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text("\(darts.reduce(0) { $0 + $1.points })")
                        .font(OcheFont.scoreDisplay(30))
                        .foregroundStyle(darts.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                        .contentTransition(.numericText())
                }
            }
        }
        .padding(10)
        .cardStyle(cornerRadius: Corner.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(darts.isEmpty ? "No darts thrown yet this turn" : "Thrown: " + darts.map(\.fullLabel).joined(separator: ", ") + ", total \(darts.reduce(0) { $0 + $1.points })")
    }

    @ViewBuilder
    private func chip(_ dart: Dart?) -> some View {
        ZStack {
            if let dart {
                RoundedRectangle(cornerRadius: 11)
                    .fill(dart.isMiss ? Theme.surfaceElevated : dart.multiplier.color.opacity(0.18))
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(dart.isMiss ? Color.clear : dart.multiplier.color.opacity(0.55), lineWidth: 1.2)
                Text(dart.label)
                    .font(OcheFont.button(20))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(dart.isMiss ? Theme.textTertiary : dart.multiplier.color)
            } else {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(Color.white.opacity(0.10), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 50)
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
                let tone = dart.map { $0.isMiss ? Theme.textTertiary : $0.multiplier.color } ?? Color.white
                ZStack {
                    if let dart {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: [tone.opacity(0.26), tone.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(tone.opacity(0.55), lineWidth: 1.5)
                        Text(dart.label)
                            .font(OcheFont.scoreDisplay(26))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .padding(.horizontal, 2)
                            .foregroundStyle(dart.isMiss ? Theme.textTertiary : Theme.textPrimary)
                            .shadow(color: .black.opacity(0.5), radius: 0, y: 1.5)
                            .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
                    } else {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        Text("\(i + 1)")
                            .font(OcheFont.scoreDisplay(22))
                            .foregroundStyle(Color.white.opacity(0.16))
                            .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 46)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(darts.isEmpty ? "No darts thrown yet this turn" : "Thrown: " + darts.map(\.fullLabel).joined(separator: ", "))
    }
}
