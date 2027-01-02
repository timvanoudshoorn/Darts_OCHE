import SwiftUI

/// Before the match: each player with walk-on music comes on, one at a time.
struct WalkOnView: View {
    struct Entry {
        var name: String
        var file: String
        var start: Double
        var nickname: String = ""
    }

    let entries: [Entry]
    let onDone: () -> Void

    @State private var index = 0
    @State private var appeared = false
    @State private var player = WalkOnPlayer()

    var body: some View {
        let entry = entries[min(index, entries.count - 1)]
        ZStack {
            AmbientBackground()

            VStack(spacing: 14) {
                Spacer()
                Text("NOW WALKING ON")
                    .font(OcheFont.label(15))
                    .tracking(4)
                    .foregroundStyle(Theme.textSecondary)
                PlayerAvatar(name: entry.name, size: 168)
                    .scaleEffect(appeared ? 1 : 0.5)
                    .shadow(color: Theme.accent.opacity(0.5), radius: 40)
                Text(entry.name.uppercased())
                    .font(OcheFont.scoreDisplay(72))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal)
                    .offset(y: appeared ? 0 : 30)
                    .opacity(appeared ? 1 : 0)
                if !entry.nickname.isEmpty {
                    Text("\"\(entry.nickname)\"")
                        .font(OcheFont.heading(24))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer()

                Button(action: next) {
                    ActionKey(title: index + 1 < entries.count ? "NEXT PLAYER" : "GAME ON", systemImage: "chevron.right", height: 58)
                }
                .buttonStyle(SquashButtonStyle())
                Button("Skip") { finish() }
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
            }
            .padding(Spacing.xl)
        }
        .navigationBarBackButtonHidden(true)
        .task(id: index) {
            appeared = false
            player.play(entry.file, from: entry.start)
            withAnimation(Motion.bounce) { appeared = true }
            try? await Task.sleep(nanoseconds: UInt64(WalkOnStore.seconds * 1_000_000_000))
            if !Task.isCancelled { next() }
        }
        .onDisappear { player.stop() }
    }

    private func next() {
        if index + 1 < entries.count {
            index += 1
        } else {
            finish()
        }
    }

    private func finish() {
        player.stop()
        onDone()
    }
}
