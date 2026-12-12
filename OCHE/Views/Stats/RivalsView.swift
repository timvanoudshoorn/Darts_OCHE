import SwiftUI
import SwiftData

/// Head to head: who leads between two players. One screen.
struct RivalsView: View {
    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]
    @Query private var matches: [MatchRecord]

    @State private var first: String? = nil
    @State private var second: String? = nil

    private var a: String? { first ?? profiles.first?.name }
    private var b: String? { second ?? profiles.first { $0.name != a }?.name }

    var body: some View {
        ZStack {
            AmbientBackground()

            if let a, let b {
                FitOrScroll { page(a, b) }
            } else {
                Text("Add a second player to compare.")
                    .font(OcheFont.body(15))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .navigationTitle("Head to Head")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func page(_ a: String, _ b: String) -> some View {
        let rivalry = Rivalry.between(a, b, results: matches.map(\.rivalryResult))
        return VStack(spacing: 20) {
            HStack(alignment: .top) {
                side(a, other: b) { first = $0 }
                Text("VS")
                    .font(OcheFont.heading(18))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 34)
                side(b, other: a) { second = $0 }
            }

            HStack(spacing: 18) {
                score(rivalry.winsA, leads: rivalry.winsA > rivalry.winsB)
                Text("–")
                    .font(OcheFont.scoreDisplay(48))
                    .foregroundStyle(Theme.textTertiary)
                score(rivalry.winsB, leads: rivalry.winsB > rivalry.winsA)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(a) \(rivalry.winsA), \(b) \(rivalry.winsB)")

            if rivalry.played == 0 {
                Text("They have not played each other yet.")
                    .font(OcheFont.body(15))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                if let holder = rivalry.streakHolder {
                    Text(rivalry.streak > 1 ? "\(holder) has won the last \(rivalry.streak)" : "\(holder) won the last one")
                        .font(OcheFont.heading(21))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 8) {
                    Text("LAST MATCHES, NEWEST FIRST")
                        .font(OcheFont.label(12))
                        .foregroundStyle(Theme.textTertiary)
                    HStack(spacing: 8) {
                        ForEach(Array(rivalry.recent.enumerated()), id: \.offset) { _, winner in
                            PlayerAvatar(name: winner, size: 30)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Recent winners: \(rivalry.recent.joined(separator: ", "))")
            }

            Spacer(minLength: 0)
        }
        .padding(Spacing.xl)
    }

    private func side(_ name: String, other: String, pick: @escaping (String) -> Void) -> some View {
        Menu {
            ForEach(profiles.map(\.name).filter { $0 != other }, id: \.self) { option in
                Button(option) { pick(option) }
            }
        } label: {
            VStack(spacing: 8) {
                PlayerAvatar(name: name, size: 88)
                HStack(spacing: 4) {
                    Text(name)
                        .font(OcheFont.heading(20))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Image(systemName: "chevron.down")
                        .symbolFont(11, weight: .bold)
                }
                .foregroundStyle(Theme.textPrimary)
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityLabel("Player: \(name). Change")
    }

    private func score(_ wins: Int, leads: Bool) -> some View {
        Text("\(wins)")
            .font(OcheFont.scoreDisplay(96))
            .foregroundStyle(leads ? Theme.accent : Theme.textPrimary)
    }
}
