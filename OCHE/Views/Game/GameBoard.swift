import SwiftUI

/// The dartboard on a game screen. It takes whatever height the score cards
/// and the pad leave over, and stays away when that is too little to read.
struct GameBoard: View {
    var hits: [Dart] = []
    var completedSegments: Set<Int> = []
    var targetSegment: Int? = nil
    var targetRing: Multiplier? = nil
    var segmentOwners: [Int: Color] = [:]
    var deadSegments: Set<Int> = []

    private static let smallest: CGFloat = 90

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            if side >= Self.smallest {
                Dartboard(
                    hits: hits,
                    completedSegments: completedSegments,
                    targetSegment: targetSegment,
                    targetRing: targetRing,
                    segmentOwners: segmentOwners,
                    deadSegments: deadSegments
                )
                .frame(width: side, height: side)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
    }
}
