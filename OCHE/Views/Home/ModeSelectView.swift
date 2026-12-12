import SwiftUI

/// The full game-mode list, reached from "New Game" on the home screen.
struct ModeSelectView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    NavigationLink(value: Route.tournament) {
                        tournamentCard
                    }
                    .buttonStyle(SquashButtonStyle())

                    ForEach(Array(GameMode.allCases.enumerated()), id: \.element) { idx, mode in
                        NavigationLink(value: Route.setup(mode)) {
                            ModeCard(mode: mode)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)
                        .animation(
                            Motion.reveal.delay(Double(idx) * 0.05),
                            value: appeared
                        )
                    }
                }
                .padding(Spacing.xl)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .navigationTitle("Choose a Game")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .tint(Theme.textPrimary)
        .onAppear { appeared = true }
    }

    private var tournamentCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "trophy.fill")
                .symbolFont(22, weight: .bold)
            VStack(alignment: .leading, spacing: 2) {
                Text("Tournament")
                    .font(OcheFont.heading(20))
                Text("Knockout for 3 to 8 players")
                    .font(OcheFont.body(13))
                    .opacity(0.75)
            }
            Spacer(minLength: Spacing.sm)
            Image(systemName: "chevron.right")
                .symbolFont(14, weight: .bold)
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, Spacing.lg)
        .frame(minHeight: 74)
        .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        ModeSelectView()
    }
}
