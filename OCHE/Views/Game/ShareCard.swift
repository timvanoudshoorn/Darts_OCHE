import SwiftUI

/// The picture of a match result that can be shared. It is rendered to an
/// image, outside the app's environment, so everything it shows is passed in.
struct ShareCard: View {
    struct Line: Identifiable {
        let id: Int
        let name: String
        let detail: String
        let isWinner: Bool
    }

    let title: String
    let headline: String
    /// Colour and photo of the winner; no avatar for a draw.
    var winnerColor: Int? = nil
    var winnerPhoto: Data? = nil
    let lines: [Line]
    let date: Date

    /// Renders the card at 1080 x 1350, the shape chat apps show in full.
    @MainActor
    func render() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        return renderer.uiImage
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image("Logo")
                    .resizable()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                Text("OCHE")
                    .font(.custom("Rajdhani-Bold", fixedSize: 24))
                    .tracking(2)
                Spacer()
                Text(date.formatted(date: .abbreviated, time: .omitted))
                    .font(.custom("Rajdhani-Medium", fixedSize: 15))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer(minLength: 0)

            Text(title.uppercased())
                .font(.custom("Rajdhani-SemiBold", fixedSize: 16))
                .tracking(3)
                .foregroundStyle(Theme.textSecondary)
            if let winnerColor {
                AvatarCircle(name: headline, colorHex: winnerColor, photo: winnerPhoto, size: 92)
            }
            Text(headline.uppercased())
                .font(.custom("Rajdhani-Bold", fixedSize: 60))
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            Spacer(minLength: 0)

            VStack(spacing: 6) {
                ForEach(lines.prefix(5)) { line in
                    HStack {
                        Text(line.name)
                            .font(.custom("Rajdhani-Bold", fixedSize: 19))
                            .lineLimit(1)
                        Spacer()
                        Text(line.detail)
                            .font(.custom("Rajdhani-SemiBold", fixedSize: 17))
                            .foregroundStyle(line.isWinner ? Theme.accent : Theme.textSecondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surfaceElevated))
                }
            }
        }
        .foregroundStyle(Color.white)
        .padding(22)
        .frame(width: 360, height: 450)
        .background {
            ZStack {
                Theme.background
                RadialGradient(colors: [Theme.accent.opacity(0.2), .clear], center: .center, startRadius: 10, endRadius: 280)
            }
        }
    }
}
