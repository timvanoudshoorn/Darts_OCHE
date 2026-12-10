import SwiftUI

/// Shared sizing rules for the per-player cards on every game screen.
enum PlayerGridLayout {
    /// Cards switch to their compact style from this many players.
    static let compactThreshold = 3

    /// Phones with a home button (iPhone SE) have too little height for the
    /// player table; they get the grid of small cards instead.
    static var hasTallScreen: Bool { UIScreen.main.bounds.height >= 750 }

    static func columns(for count: Int) -> Int {
        count <= 4 ? max(count, 1) : 3
    }
}

/// Lays out one card per player so everyone is visible at once, never in a
/// sideways-scrolling row. Up to 4 players share one row; 5 or more wrap into
/// rows of 3 so the board and pad below keep their room.
struct PlayerGrid<Card: View>: View {
    let count: Int
    @ViewBuilder let card: (Int) -> Card

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: PlayerGridLayout.columns(for: count)),
            spacing: 8
        ) {
            ForEach(Array(0..<count), id: \.self) { index in
                card(index)
            }
        }
    }
}
