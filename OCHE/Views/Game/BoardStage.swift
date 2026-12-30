import SwiftUI

/// The middle of a game screen: the dartboard as large as the leftover height
/// allows, with the number to aim at and the darts of this visit around it.
/// A short stage puts them beside the board, a tall one underneath.
struct BoardStage<Info: View>: View {
    var darts: [Dart]
    var completedSegments: Set<Int> = []
    var targetSegment: Int? = nil
    var targetRing: Multiplier? = nil
    var segmentOwners: [Int: Color] = [:]
    var deadSegments: Set<Int> = []
    @ViewBuilder var info: () -> Info

    /// Room a column beside the board needs.
    private var gutter: CGFloat { 68 }

    var body: some View {
        GeometryReader { geo in
            if geo.size.width - geo.size.height >= gutter * 2 {
                HStack(spacing: 0) {
                    info()
                        .frame(maxWidth: .infinity)
                    board
                        .frame(width: geo.size.height)
                    VStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { i in
                            DartSlot(index: i, dart: i < darts.count ? darts[i] : nil, height: min(40, (geo.size.height - 12) / 3))
                                .frame(width: 58)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxHeight: .infinity)
            } else {
                VStack(spacing: 8) {
                    board
                    HStack(spacing: 12) {
                        info()
                        DartsThisTurnView(darts: darts)
                    }
                    .frame(height: 46)
                }
            }
        }
        // Three slots stacked, the least the stage can do with.
        .frame(minHeight: 108, maxHeight: .infinity)
    }

    private var board: some View {
        GameBoard(
            hits: darts,
            completedSegments: completedSegments,
            targetSegment: targetSegment,
            targetRing: targetRing,
            segmentOwners: segmentOwners,
            deadSegments: deadSegments
        )
    }
}

extension BoardStage where Info == EmptyView {
    init(darts: [Dart], targetSegment: Int? = nil, segmentOwners: [Int: Color] = [:], deadSegments: Set<Int> = []) {
        self.init(darts: darts, targetSegment: targetSegment, segmentOwners: segmentOwners, deadSegments: deadSegments) { EmptyView() }
    }
}

/// A labelled number beside the board: the target, the score left, the round.
struct StageStat: View {
    var label: String
    var value: String
    var color: Color = Theme.accent

    var body: some View {
        VStack(spacing: 0) {
            Text(label.uppercased())
                .font(OcheFont.label(11))
                .tracking(1)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(value)
                .font(OcheFont.scoreDisplay(36))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
        }
        .frame(minWidth: 56)
        .animation(.default, value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }
}
