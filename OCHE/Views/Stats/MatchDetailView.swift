import SwiftUI
import SwiftData

/// Turn-by-turn breakdown of a completed match, built purely from the
/// persisted dart log. There's no "remaining score" column — `DartLogEntry`
/// has no stored remaining-score field for any mode, so showing one would
/// require a full per-mode engine replay, which is out of scope here.
struct MatchDetailView: View {
    let match: MatchRecord

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    /// Deleting waits until this screen is gone: it still reads the match.
    @State private var deleteOnLeave = false

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    ForEach(match.playerNames.indices, id: \.self) { i in
                        playerBreakdown(i)
                    }
                }
                .padding(Spacing.xl)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .navigationTitle(match.mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { confirmDelete = true } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Delete this match")
            }
        }
        .confirmationDialog("Delete this match?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Match", role: .destructive) {
                deleteOnLeave = true
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It no longer counts in anyone's stats. This cannot be undone.")
        }
        .onDisappear {
            if deleteOnLeave { delete() }
        }
    }

    private func delete() {
        let keys = Set(match.playerNames.map(PlayerName.key))
        let id = match.id
        let remaining = ((try? modelContext.fetch(FetchDescriptor<MatchRecord>())) ?? [])
            .filter { $0.id != id }
        modelContext.delete(match)
        let profiles = (try? modelContext.fetch(FetchDescriptor<PlayerProfile>())) ?? []
        for profile in profiles where keys.contains(PlayerName.key(profile.name)) {
            profile.rebuild(from: remaining)
        }
        try? modelContext.save()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(match.playerNames.joined(separator: " vs "))
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
            Text(match.date.formatted(date: .abbreviated, time: .shortened))
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private func playerBreakdown(_ i: Int) -> some View {
        let name = match.playerNames[i]
        let isWinner = match.dartLog.winningSeats(winner: match.winnerIndex).contains(i)
        let log = match.dartLog
        let turns = log.groupedByTurn(playerIndex: i)
        let hasLegs = log.contains { ($0.leg ?? 0) > 0 }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(name.uppercased())
                    .font(OcheFont.heading(16))
                    .foregroundStyle(isWinner ? Theme.accent : Theme.textPrimary)
                if isWinner {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(Theme.scoreCheckout)
                }
                Spacer()
            }

            if turns.isEmpty {
                Text("No darts recorded for this match.")
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(turns.enumerated()), id: \.element.turnIndex) { index, turn in
                        let leg = turn.darts.first?.leg ?? 0
                        if hasLegs, index == 0 || (turns[index - 1].darts.first?.leg ?? 0) != leg {
                            Text("LEG \(leg + 1)")
                                .font(OcheFont.label(11))
                                .foregroundStyle(Theme.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 4)
                        }
                        turnRow(turn.turnIndex, turn.darts)
                    }
                }
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }

    private func turnRow(_ turnIndex: Int, _ darts: [DartLogEntry]) -> some View {
        let bust = darts.contains { $0.isBust }
        let checkout = darts.contains { $0.isCheckoutHit }
        let points = bust ? 0 : darts.reduce(0) { $0 + $1.dart.points }

        return HStack {
            Text("R\(turnIndex + 1)")
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .frame(width: 28, alignment: .leading)

            Text(darts.map { $0.dart.label }.joined(separator: "  "))
                .font(OcheFont.body(13))
                .foregroundStyle(Theme.textPrimary)

            Spacer()

            if bust {
                Text("BUST")
                    .font(OcheFont.label(11))
                    .foregroundStyle(Theme.bust)
            } else if checkout {
                Text("\(points) · OUT")
                    .font(OcheFont.bodyBold(13))
                    .foregroundStyle(Theme.scoreCheckout)
            } else {
                Text("\(points)")
                    .font(OcheFont.bodyBold(13))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.vertical, 4)
    }
}
