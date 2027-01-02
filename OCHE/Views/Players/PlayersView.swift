import SwiftUI
import SwiftData

/// The Players tab: everyone who plays on this phone, each with a name, a
/// colour and optionally a photo.
struct PlayersView: View {
    @Query(sort: \PlayerProfile.name) private var profiles: [PlayerProfile]
    @State private var editing: EditTarget? = nil

    /// What the editor sheet is open for; no profile means a new player.
    private struct EditTarget: Identifiable {
        let id = UUID()
        let profile: PlayerProfile?
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("PLAYERS")
                        .font(OcheFont.heading(32))
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    if profiles.isEmpty {
                        Text("Add everyone who plays, with their own colour and photo. Then pick them with one tap when you start a game.")
                            .font(OcheFont.body(15))
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.bottom, Spacing.sm)
                    }

                    ForEach(profiles, id: \.id) { profile in
                        Button { editing = EditTarget(profile: profile) } label: {
                            row(profile)
                        }
                        .buttonStyle(SquashButtonStyle())
                    }

                    Button { editing = EditTarget(profile: nil) } label: {
                        Label("Add Player", systemImage: "plus")
                            .font(OcheFont.heading(20))
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(RoundedRectangle(cornerRadius: Corner.lg).fill(Theme.accent))
                            .foregroundStyle(Theme.onAccent)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .padding(.top, Spacing.sm)
                }
                .padding(Spacing.xl)
            }
        }
        .sheet(item: $editing) { target in
            PlayerEditorView(profile: target.profile)
        }
    }

    private func row(_ profile: PlayerProfile) -> some View {
        let color = profiles.color(for: profile.name)
        return HStack(spacing: 14) {
            PlayerAvatar(name: profile.name, size: 52)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(profile.name)
                        .font(OcheFont.heading(21))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    if isChampion(profile) {
                        Image(systemName: "crown.fill")
                            .symbolFont(13)
                            .foregroundStyle(Theme.accent)
                            .accessibilityLabel("Champion")
                    }
                }
                if !profile.nickname.isEmpty {
                    Text("\"\(profile.nickname)\"")
                        .font(OcheFont.bodyBold(14))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                }
                Text(summary(profile))
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: Spacing.sm)

            Capsule()
                .fill(color)
                .frame(width: 4, height: 34)
            Image(systemName: "chevron.right")
                .symbolFont(13, weight: .bold)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(profile.name)\(isChampion(profile) ? ", champion" : ""). \(profile.nickname). \(summary(profile))")
        .accessibilityHint("Edit player")
    }

    private func isChampion(_ profile: PlayerProfile) -> Bool {
        PastSession.champion(in: PastSession.load()).map { PlayerName.key($0.name) == PlayerName.key(profile.name) } ?? false
    }

    private func summary(_ profile: PlayerProfile) -> String {
        let played = profile.totalMatchesPlayed
        guard played > 0 else { return "No matches yet" }
        let matches = played == 1 ? "1 match" : "\(played) matches"
        return "\(matches) · \(profile.totalMatchesWon) won"
    }
}
