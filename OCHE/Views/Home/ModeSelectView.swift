import SwiftUI

/// The full game-mode list, reached from "New Game" on the home screen.
struct ModeSelectView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    NavigationLink(value: Route.daily) {
                        banner("calendar", "Daily Challenge", DailyChallenge.on(Date()).mode.title)
                    }
                    .buttonStyle(SquashButtonStyle())

                    ForEach(GameMode.Category.allCases, id: \.self) { category in
                        header(category.rawValue)
                        ForEach(category.modes) { mode in
                            NavigationLink(value: Route.setup(mode)) {
                                ModeCard(mode: mode)
                            }
                            .buttonStyle(SquashButtonStyle())
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 20)
                            .animation(Motion.reveal, value: appeared)
                        }
                    }

                    header("Tournament")
                    NavigationLink(value: Route.tournament) {
                        banner("trophy.fill", "Knockout", "For 3 to 8 players")
                    }
                    .buttonStyle(SquashButtonStyle())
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

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(OcheFont.label(13))
            .tracking(1)
            .foregroundStyle(Theme.textTertiary)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func banner(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .symbolFont(22, weight: .bold)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(OcheFont.heading(20))
                Text(subtitle)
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
