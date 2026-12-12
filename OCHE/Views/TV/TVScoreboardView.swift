import SwiftUI

/// The scoreboard on a TV: readable from across the room. Laid out on a
/// 1280 x 720 canvas and scaled to whatever the screen is.
struct TVScoreboardView: View {
    @ObservedObject private var display = TVDisplay.shared

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / 1280, geo.size.height / 720)
            Group {
                if let score = display.score {
                    match(score)
                } else {
                    waiting
                }
            }
            .frame(width: 1280, height: 720)
            .scaleEffect(scale)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(Theme.background)
        .ignoresSafeArea()
    }

    private var waiting: some View {
        VStack(spacing: 24) {
            Image("Logo")
                .resizable()
                .frame(width: 220, height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 50))
            Text("OCHE")
                .font(font(120))
                .tracking(10)
                .foregroundStyle(Color.white)
            Text("Start a game on the iPhone")
                .font(font(38))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private func match(_ score: TVScore) -> some View {
        VStack(spacing: 24) {
            HStack {
                Text("OCHE")
                    .font(font(40))
                    .tracking(4)
                    .foregroundStyle(Theme.accent)
                Spacer()
                Text(score.winner.map { "\(score.rows[$0].name) wins!" } ?? score.title)
                    .font(font(40))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
            }

            HStack(spacing: 36) {
                // Two columns from five players on, so every row stays big.
                let columns = score.rows.count > 4 ? 2 : 1
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: columns), spacing: 16) {
                    ForEach(score.rows.indices, id: \.self) { i in
                        row(score.rows[i], highlighted: i == (score.winner ?? score.active), small: columns == 2)
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 20) {
                    Dartboard(hits: score.darts)
                        .frame(width: 380, height: 380)
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { i in
                            Text(i < score.darts.count ? score.darts[i].label : "–")
                                .font(font(34))
                                .foregroundStyle(Color.white)
                                .frame(width: 118, height: 66)
                                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surfaceElevated))
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(48)
    }

    private func row(_ row: TVScore.Row, highlighted: Bool, small: Bool) -> some View {
        HStack(spacing: small ? 12 : 24) {
            AvatarCircle(name: row.name, colorHex: row.colorHex, photo: row.photo, size: small ? 54 : 82)
            VStack(alignment: .leading, spacing: 0) {
                Text(row.name)
                    .font(font(small ? 30 : 48))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !row.note.isEmpty {
                    Text(row.note)
                        .font(font(small ? 18 : 24))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(row.value)
                .font(font(small ? 56 : 100))
                .foregroundStyle(highlighted ? Theme.accent : Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, small ? 16 : 28)
        .frame(height: 128)
        .background(RoundedRectangle(cornerRadius: 24).fill(highlighted ? Theme.rowHighlight : Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(highlighted ? Theme.accent : Color.clear, lineWidth: 4))
    }

    /// Fixed sizes: the phone's text size setting must not change the TV.
    private func font(_ size: CGFloat) -> Font {
        .custom("Rajdhani-Bold", fixedSize: size)
    }
}
