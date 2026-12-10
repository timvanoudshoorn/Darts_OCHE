import SwiftUI

/// "Throw for the bull" — before a match, each player taps the board near the
/// bullseye to mark where their dart landed. Whoever lands closest to center
/// throws first; the player order is reordered accordingly before the match
/// begins.
struct ThrowForBullView: View {
    let mode: GameMode
    @State var config: GameLaunchConfig

    @EnvironmentObject private var router: AppRouter

    @State private var currentIndex = 0
    @State private var tapFraction: CGPoint? = nil
    @State private var pendingDistance: CGFloat? = nil
    @State private var distances: [CGFloat] = []
    /// Where each confirmed dart landed, relative to the centre in units of
    /// the board radius, so the results show the real spots at any size.
    @State private var offsets: [CGVector] = []
    @State private var pendingOffset: CGVector? = nil
    @State private var showResults = false

    private var players: [GamePlayer] { config.players }
    private var isLastPlayer: Bool { currentIndex == players.count - 1 }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 20) {
                VStack(spacing: 4) {
                    Text("THROW FOR THE BULL")
                        .font(OcheFont.heading(26))
                        .foregroundStyle(Theme.accent)

                    if showResults {
                        Text("Closest to the bull throws first")
                            .font(OcheFont.body(14))
                            .foregroundStyle(Theme.textSecondary)
                    } else if pendingDistance != nil {
                        Text("Tap again to adjust, or confirm below")
                            .font(OcheFont.body(15))
                            .foregroundStyle(Theme.textSecondary)
                    } else {
                        Text("\(players[currentIndex].name): tap where your dart landed")
                            .font(OcheFont.body(15))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(.top, 24)

                GeometryReader { geo in
                    let size = min(geo.size.width, geo.size.height)
                    let r = size / 2
                    let center = CGPoint(x: r, y: r)

                    ZStack {
                        Dartboard()
                            .frame(width: size, height: size)

                        if showResults {
                            ForEach(players.indices, id: \.self) { i in
                                ResultMarker(
                                    label: "\(i + 1)",
                                    color: i == orderedIndices.first ? Theme.scoreCheckout : Theme.textSecondary
                                )
                                .position(x: center.x + offsets[i].dx * r, y: center.y + offsets[i].dy * r)
                                .accessibilityLabel("\(players[i].name)\(i == orderedIndices.first ? ", closest" : "")")
                            }
                        } else if let tapFraction {
                            ResultMarker(label: "\(currentIndex + 1)", color: Theme.accent)
                                .position(tapFraction)
                        }
                    }
                    .frame(width: size, height: size)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onEnded { value in
                                guard !showResults else { return }
                                mark(location: value.location, center: center, r: r, fullSize: geo.size)
                            }
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: 360)
                .padding(.horizontal, 24)

                if showResults {
                    // Scrolls only when the list is taller than the room left
                    // (many players or large text); START stays visible.
                    ScrollView {
                    VStack(spacing: 10) {
                        ForEach(orderedIndices, id: \.self) { i in
                            HStack {
                                Image(systemName: i == orderedIndices.first ? "scope" : "circle")
                                    .foregroundStyle(i == orderedIndices.first ? Theme.accent : Theme.textTertiary)
                                    .frame(width: 24)
                                Text(players[i].name.uppercased())
                                    .font(OcheFont.heading(18))
                                    .foregroundStyle(i == orderedIndices.first ? Theme.accent : Theme.textPrimary)
                                Spacer()
                                // Distance from the bullseye as a share of the board radius.
                                Text(i == orderedIndices.first
                                     ? "Closest"
                                     : String(format: "%.0f%% out", distances[i] * 100))
                                    .font(OcheFont.body(12))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .padding(Spacing.md)
                            .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surface))
                            .woodFrame(cornerRadius: Corner.md, lineWidth: 1.5)
                        }
                    }
                    .padding(.horizontal, 20)
                    }
                    .scrollBounceBehavior(.basedOnSize)

                    Button {
                        config.players = orderedIndices.map { players[$0] }
                        router.path.removeLast()
                        router.path.append(Route.play(mode, config))
                    } label: {
                        Text("START MATCH")
                            .font(OcheFont.heading(20))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.lg)
                            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                            .foregroundStyle(Color.black)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                } else {
                    Spacer(minLength: 0)

                    if pendingDistance != nil {
                        Button {
                            confirmThrow()
                        } label: {
                            Text("CONFIRM")
                                .font(OcheFont.heading(18))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, Spacing.lg)
                                .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                                .foregroundStyle(Color.black)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .padding(.horizontal, Spacing.xl)
                        .padding(.bottom, Spacing.xxxl)
                    } else {
                        Text("Player \(currentIndex + 1) of \(players.count)")
                            .font(OcheFont.label(13))
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.bottom, 32)
                    }
                }
            }
        }
        // The system back button stays: going back to fix a name or the
        // options must always be possible before the match starts.
    }

    private var orderedIndices: [Int] {
        players.indices.sorted { distances[$0] < distances[$1] }
    }

    /// Places (or moves) the tap marker without committing it — the player
    /// can tap again to adjust before confirming, so an accidental tap
    /// doesn't lock in a wrong throw.
    private func mark(location: CGPoint, center: CGPoint, r: CGFloat, fullSize: CGSize) {
        // `location` is relative to the GeometryReader, which may be larger
        // than the square board — translate into board-local coordinates.
        let boardOrigin = CGPoint(x: (fullSize.width - r * 2) / 2, y: (fullSize.height - r * 2) / 2)
        let local = CGPoint(x: location.x - boardOrigin.x, y: location.y - boardOrigin.y)
        let dx = local.x - center.x
        let dy = local.y - center.y
        let distance = min(1, sqrt(dx * dx + dy * dy) / r)

        tapFraction = local
        pendingDistance = distance
        // A tap beside the board counts as the board's edge.
        let raw = sqrt(dx * dx + dy * dy) / r
        let scale = raw > 1 ? 1 / raw : 1
        pendingOffset = CGVector(dx: dx / r * scale, dy: dy / r * scale)
        HapticManager.shared.dartThrown()
        SoundManager.shared.play(.dartHit)
    }

    /// Commits the currently-marked tap as this player's throw and advances.
    private func confirmThrow() {
        guard let pendingDistance else { return }
        distances.append(pendingDistance)
        offsets.append(pendingOffset ?? .zero)
        self.pendingDistance = nil
        pendingOffset = nil

        if isLastPlayer {
            withAnimation(Motion.settle) {
                showResults = true
            }
        } else {
            currentIndex += 1
            tapFraction = nil
        }
    }
}

/// A small numbered marker dot dropped onto the board.
private struct ResultMarker: View {
    let label: String
    let color: Color

    @State private var appeared = false

    var body: some View {
        ZStack {
            Circle().fill(color)
            Text(label)
                .font(OcheFont.bodyBold(11))
                .minimumScaleFactor(0.5)
                .foregroundStyle(Color.black)
        }
        .frame(width: 22, height: 22)
        .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
        .scaleEffect(appeared ? 1 : 2.4)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(Motion.tap) {
                appeared = true
            }
        }
    }
}
