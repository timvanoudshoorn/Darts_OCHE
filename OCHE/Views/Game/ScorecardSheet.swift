import SwiftUI

/// The written scorecard of the running match: one column per player with
/// what every visit scored and what it left.
struct ScorecardSheet: View {
    let names: [String]
    let dartLog: [DartLogEntry]
    /// Per player: they differ with a handicap.
    let startingScores: [Int]
    /// The leg being played, counting from 0.
    let currentLeg: Int

    @Environment(\.dismiss) private var dismiss
    @State private var chosenLeg: Int? = nil

    private var leg: Int { min(chosenLeg ?? currentLeg, currentLeg) }

    private var columns: [[Scorecard.Visit]] {
        names.indices.map { Scorecard.visits(in: dartLog, player: $0, leg: leg, startingScore: startingScores[$0]) }
    }

    var body: some View {
        let all = columns
        let rows = all.map(\.count).max() ?? 0

        return ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                HStack {
                    Text("SCORECARD")
                        .font(OcheFont.heading(24))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if currentLeg > 0 {
                        Picker("Leg", selection: Binding(get: { leg }, set: { chosenLeg = $0 })) {
                            ForEach(Array(0...currentLeg), id: \.self) { Text("Leg \($0 + 1)").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.accent)
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .symbolFont(24)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Close scorecard")
                }

                HStack(spacing: 8) {
                    ForEach(names.indices, id: \.self) { i in
                        Text(names[i])
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity)
                    }
                }

                if rows == 0 {
                    Text("No darts thrown in this leg yet.")
                        .font(OcheFont.body(14))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.top, 24)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(Array(0..<rows), id: \.self) { row in
                                HStack(spacing: 8) {
                                    ForEach(names.indices, id: \.self) { i in
                                        cell(row < all[i].count ? all[i][row] : nil)
                                    }
                                }
                            }
                        }
                    }
                    // Long legs open at the latest visit.
                    .defaultScrollAnchor(.bottom)
                }
            }
            .padding(20)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// What the visit scored, small, with what was left after it, big.
    private func cell(_ visit: Scorecard.Visit?) -> some View {
        VStack(spacing: 0) {
            if let visit {
                Text("\(visit.left)")
                    .font(OcheFont.heading(22))
                    .foregroundStyle(visit.isCheckout ? Theme.scoreCheckout : Theme.textPrimary)
                Text(visit.isBust ? "Bust" : "\(visit.scored)")
                    .font(OcheFont.body(12))
                    .foregroundStyle(visit.isBust ? Theme.bust : Theme.textSecondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity, minHeight: 46)
        .background(RoundedRectangle(cornerRadius: Corner.md).fill(visit == nil ? Color.clear : Theme.surface))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(visit.map { "Visit \($0.id): \($0.isBust ? "bust" : "scored \($0.scored)"), \($0.left) left" } ?? "")
        .accessibilityHidden(visit == nil)
    }
}
