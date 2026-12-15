import Foundation

/// Double-out checkout advice.
///
/// The routes come from six published outshot charts (brockdesign.de,
/// dartist-app.com, cleverdarts.com, mydartfinder.com, darts501.com and
/// William Hill). Every route on them was rated with a model of where darts
/// land on a real board, and per score the most printed route among the best
/// rated ones was taken.
///
/// - `chartText`: the standard advice, meant for a pub player: the bull is
///   never used to set up a finish.
/// - `twoDartText`: two darts in hand, where that differs.
/// - `strongText`: three darts in hand for a player with a high average, where
///   that differs. These may go via the bull.
/// - `bullText`: the route through the bull, always shown as a second option.
/// - `setupText`: no finish with the darts in hand, so what to throw to leave
///   a good number next time.
/// - 2 to 40, even: the double itself.
/// - Bogey numbers (159, 162, 163, 165, 166, 168, 169) and anything outside
///   2...170 have no finish.
enum CheckoutTable {

    /// A single suggested dart in a checkout sequence.
    struct Suggestion: Equatable, Hashable {
        let labels: [String]
        var dartCount: Int { labels.count }
    }

    private static let bogeyNumbers: Set<Int> = [159, 162, 163, 165, 166, 168, 169]

    /// "score dart dart dart", one entry per score; "DB" is the double bull
    /// and "25" the outer bull.
    private static let chartText = """
    170 T20 T20 DB|167 T20 T19 DB|164 T20 T18 DB|161 T20 T17 DB|160 T20 T20 D20|158 T20 T20 D19|157 T20 T19 D20|156 T20 T20 D18
    155 T20 T19 D19|154 T20 T18 D20|153 T20 T19 D18|152 T20 T20 D16|151 T20 T17 D20|150 T20 T18 D18|149 T20 T19 D16|148 T20 T16 D20
    147 T20 T17 D18|146 T20 T18 D16|145 T20 T15 D20|144 T20 T20 D12|143 T20 T17 D16|142 T20 T14 D20|141 T20 T19 D12|140 T20 T20 D10
    139 T19 T14 D20|138 T20 T18 D12|137 T20 T19 D10|136 T20 T20 D8|135 T20 T17 D12|134 T20 T14 D16|133 T20 T19 D8|132 T20 T16 D12
    131 T20 T13 D16|130 T20 T18 D8|129 T19 T16 D12|128 T18 T14 D16|127 T20 T17 D8|126 T19 T19 D6|125 T20 T19 D4|124 T20 T16 D8
    123 T19 T16 D9|122 T20 T14 D10|121 T20 T11 D14|120 T20 S20 D20|119 T19 T10 D16|118 T20 S18 D20|117 T20 S17 D20|116 T20 S16 D20
    115 T20 S15 D20|114 T20 S14 D20|113 T20 S13 D20|112 T20 S12 D20|111 T20 S19 D16|110 T20 S10 D20|109 T20 S17 D16|108 T20 S16 D16
    107 T19 DB|106 T20 S14 D16|105 T19 S16 D16|104 T18 S18 D16|103 T19 S6 D20|102 T20 S10 D16|101 T20 S9 D16|100 T20 D20
    99 T19 S10 D16|98 T20 D19|97 T19 D20|96 T20 D18|95 T19 D19|94 T18 D20|93 T19 D18|92 T20 D16
    91 T17 D20|90 T18 D18|89 T19 D16|88 T16 D20|87 T17 D18|86 T18 D16|85 T15 D20|84 T16 D18
    83 T17 D16|82 T14 D20|81 T19 D12|80 T20 D10|79 T19 D11|78 T18 D12|77 T19 D10|76 T20 D8
    75 T17 D12|74 T14 D16|73 T19 D8|72 T16 D12|71 T13 D16|70 T10 D20|69 T19 D6|68 T20 D4
    67 T17 D8|66 T10 D18|65 T19 D4|64 T16 D8|63 T13 D12|62 T10 D16|61 T15 D8|60 S20 D20
    59 S19 D20|58 S18 D20|57 S17 D20|56 S16 D20|55 S15 D20|54 S14 D20|53 S13 D20|52 S20 D16
    51 S19 D16|50 S18 D16|49 S17 D16|48 S16 D16|47 S15 D16|46 S14 D16|45 S13 D16|44 S12 D16
    43 S11 D16|42 S10 D16|41 S9 D16|39 S7 D16|37 S5 D16|35 S3 D16|33 S1 D16|31 S15 D8
    29 S13 D8|27 S11 D8|25 S9 D8|23 S7 D8|21 S5 D8|19 S3 D8|17 S1 D8|15 S7 D4
    13 S5 D4|11 S3 D4|9 S1 D4|7 S3 D2|5 S1 D2|3 S1 D1
    """

    private static let twoDartText = """
    110 T20 DB|104 T18 DB|101 T17 DB|88 T20 D14|84 T20 D12|70 T18 D8|43 S3 D20|27 S19 D4
    """

    private static let strongText = """
    125 25 T20 D20|122 T18 T20 D4|119 T20 S19 D20|107 T19 S18 D16|105 T20 S13 D16|103 T20 S3 D20|88 T20 D14|84 T20 D12
    82 DB D16|70 T18 D8|69 T15 D12|65 25 D20|61 25 D18
    """

    private static let bullText = """
    135 DB T15 D20|132 DB DB D16|130 T20 S20 DB|126 T19 S19 DB|125 25 T20 D20|124 T20 S14 DB|123 T19 S16 DB|121 T20 S11 DB|50 DB
    119 T19 S12 DB|110 T20 DB|104 T18 DB|101 T17 DB|82 DB D16|65 25 D20|61 25 D18
    """

    private static let setupText: [Int: String] = [
        1: """
    3 S1|5 S1|7 S3|9 S1|11 S3|13 S5|15 S7|17 S1|19 S3|21 S5
    23 S19|25 S17|27 S19|29 S13|31 S15|33 S17|35 S3|37 S5|39 S7|41 S9
    42 S10|43 S11|44 S12|45 S13|46 S14|47 S15|48 S16|49 S17|51 S19|52 S20
    53 S17|54 S14|55 S19|56 S16|57 S17|58 S18|59 S19|60 S20|61 T15|62 S14
    63 T11|64 T16|65 T14|66 T14|67 S19|68 S16|69 S19|70 T14|71 S19|72 S20
    73 T19|74 T14|75 S19|76 S20|77 T19|78 S19|79 S19|80 S20|81 T19|82 T14
    83 T19|84 T16|85 T19|86 T14|87 T19|88 T16|89 T19|90 T14|91 T19|92 T20
    93 T19|94 T20|95 T19|96 T20|97 T19|98 T20|99 T19|100 T20|101 T19|102 T19
    103 T19|104 T16|105 T19|106 T19|107 T19|108 T19|109 T20|110 T19|111 T19|112 T19
    113 T19|114 T19|115 T19|116 T19|117 T20|118 T19|119 T19|120 T20|121 T19|122 T19
    123 T19|124 T19|125 T19|126 T19|127 T19|128 T19|129 T19|130 T19|131 T19|132 T19
    133 T19|134 T19|135 T19|136 T19|137 T19|138 T19|139 T19|140 T20|141 T19|142 T19
    143 T19|144 T19|145 T19|146 T19|147 T19|148 T19|149 T19|150 T19|151 T19|152 T19
    153 T19|154 T19|155 T19|156 T19|157 T19|158 T19|159 T19|160 T19|161 T19|162 T19
    163 T19|164 T19|165 T19|166 T19|167 T19|168 T19|169 T19|170 T19
    """,
        2: """
    99 T19|102 T19|103 T19|105 T19|106 T19|108 T19|109 T20|111 T19|112 T19|113 T19
    114 T19|115 T19|116 T19|117 T19|118 T19|119 T19|120 T20|121 T19|122 T19|123 T19
    124 T19|125 T19|126 T19|127 T19|128 T19|129 T19|130 T19|131 T19|132 T19|133 T19
    134 T19|135 T19|136 T19|137 T19|138 T19|139 T19|140 T20|141 T19|142 T19|143 T19
    144 T19|145 T19|146 T19|147 T19|148 T19|149 T19|150 T19|151 T19|152 T19|153 T19
    154 T19|155 T19|156 T19|157 T19|158 T19|159 T19|160 T20|161 T19|162 T19|163 T19
    164 T19|165 T19|166 T19|167 T19|168 T19|169 T19|170 T19
    """,
        3: """
    159 T19|162 T19|163 T19|165 T19|166 T19|168 T19|169 T19
    """
    ]

    private static func parse(_ text: String) -> [Int: [String]] {
        var routes: [Int: [String]] = [:]
        for entry in text.split(whereSeparator: { $0 == "|" || $0 == "\n" }) {
            let parts = entry.split(separator: " ").map(String.init)
            guard parts.count > 1, let score = Int(parts[0]) else { continue }
            routes[score] = parts.dropFirst().map { $0 == "DB" ? "D Bull" : ($0 == "25" ? "Bull" : $0) }
        }
        return routes
    }

    private static let chart: [Int: [String]] = {
        var routes = parse(chartText)
        for n in 1...20 { routes[n * 2] = ["D\(n)"] }
        return routes
    }()

    private static let twoDartChart = parse(twoDartText)
    private static let strongChart = parse(strongText)
    private static let bullChart = parse(bullText)
    private static let setups: [Int: [Int: [String]]] = setupText.mapValues(parse)

    /// Every dart that can set up a finish, with how hard it is to hit: a
    /// single is easy, a treble harder, and nobody sets up on a double.
    private static let setupDarts: [(points: Int, label: String, cost: Int)] = {
        var darts: [(Int, String, Int)] = []
        for n in (1...20).reversed() {
            darts.append((n, "S\(n)", 1))
            darts.append((n * 3, "T\(n)", 3))
        }
        darts.append((25, "Bull", 5))
        return darts
    }()

    private static func finishLabel(_ double: Int) -> String {
        double == 25 ? "D Bull" : "D\(double)"
    }

    private static func cost(of labels: [String]) -> Int {
        labels.dropLast().reduce(0) { sum, label in
            sum + (setupDarts.first { $0.label == label }?.cost ?? 10)
        }
    }

    /// Routes with exactly `darts` darts that end on one of `doubles`, without
    /// doubles as setup darts, easiest first.
    private static func alternatives(for remaining: Int, darts: Int, doubles: [Int]) -> [[String]] {
        var found: [(labels: [String], cost: Int)] = []
        for double in doubles where double == 25 || (1...20).contains(double) {
            let left = remaining - (double == 25 ? 50 : double * 2)
            let finish = finishLabel(double)
            switch darts {
            case 1:
                if left == 0 { found.append(([finish], 0)) }
            case 2:
                for a in setupDarts where a.points == left {
                    found.append(([a.label, finish], a.cost))
                }
            case 3:
                for a in setupDarts where a.points < left {
                    // Bigger dart first, so each pair appears once.
                    for b in setupDarts where b.points == left - a.points && b.points <= a.points {
                        found.append(([a.label, b.label, finish], a.cost + b.cost))
                    }
                }
            default:
                break
            }
        }
        // Stable: among equally easy routes the first listed (higher) one wins.
        return found.enumerated()
            .sorted { ($0.element.cost, $0.offset) < ($1.element.cost, $1.offset) }
            .map { $0.element.labels }
    }

    /// The standard route for `remaining`, or `nil` if it cannot be finished.
    static func suggestion(for remaining: Int) -> Suggestion? {
        guard remaining >= 2, remaining <= 170, !bogeyNumbers.contains(remaining),
              let labels = chart[remaining] else { return nil }
        return Suggestion(labels: labels)
    }

    /// The standard route followed by other routes with as many darts.
    static func suggestions(for remaining: Int, limit: Int = 3) -> [Suggestion] {
        guard let best = suggestion(for: remaining) else { return [] }
        guard best.dartCount > 1 else { return [best] }
        let others = alternatives(for: remaining, darts: best.dartCount, doubles: Array((1...20).reversed()) + [25])
            .map { Suggestion(labels: $0) }
            .filter { $0 != best }
        return Array(([best] + others).prefix(limit))
    }

    /// The routes to show a player who has `dartsLeft` darts in hand, the
    /// advised one first. Empty when no finish fits in the turn; see
    /// `setup(for:dartsLeft:)`.
    ///
    /// `strong` is for a player with a high average. A route through the bull
    /// is added as a second option when there is one. A favourite double
    /// (1-20, or 25 for the bull) only counts lightly: it comes first when
    /// ending on it is no harder than the advised route.
    static func routes(for remaining: Int, dartsLeft: Int = 3, favourites: [Int] = [], strong: Bool = false) -> [Suggestion] {
        guard dartsLeft > 0, let standard = chart[remaining], !bogeyNumbers.contains(remaining) else { return [] }
        var best = standard
        if dartsLeft >= 3, strong, let route = strongChart[remaining] {
            best = route
        } else if dartsLeft == 2, let route = twoDartChart[remaining] {
            best = route
        } else if best.count > dartsLeft, isOneDartFinish(remaining) {
            best = [finishLabel(remaining == 50 ? 25 : remaining / 2)]
        }

        var result: [[String]] = []
        if best.count <= dartsLeft { result.append(best) }
        if best.count > 1, best.count <= dartsLeft, !favourites.isEmpty,
           !favourites.contains(where: { best.last == finishLabel($0) }),
           let mine = alternatives(for: remaining, darts: best.count, doubles: favourites).first,
           cost(of: mine) <= cost(of: best) {
            result.insert(mine, at: 0)
        }

        // The bull route beside it; for a strong player going via the bull,
        // the route without it.
        for other in [bullChart[remaining], strong && best != standard ? standard : nil] {
            if let other, other.count <= dartsLeft, !result.contains(other) {
                if result.count > 1 { result.removeLast() }
                result.append(other)
            }
        }
        return result.map { Suggestion(labels: $0) }
    }

    /// A dart that does not finish but leaves a good number.
    struct Setup: Equatable {
        let label: String
        let leaves: Int
    }

    /// What to throw when `remaining` cannot be finished with the darts left.
    static func setup(for remaining: Int, dartsLeft: Int) -> Setup? {
        guard routes(for: remaining, dartsLeft: dartsLeft).isEmpty,
              let label = setups[dartsLeft]?[remaining]?.first,
              let value = Int(label.dropFirst()) else { return nil }
        return Setup(label: label, leaves: remaining - (label.hasPrefix("T") ? 3 * value : value))
    }

    /// Convenience: whether `remaining` can be finished at all (used to drive the
    /// "checkout range" UI highlighting).
    static func isCheckoutPossible(_ remaining: Int) -> Bool {
        suggestion(for: remaining) != nil
    }

    /// Whether `remaining` can be finished with one dart (a double, or 50 on
    /// the bull). A dart thrown from such a score is a "dart at a double",
    /// the usual basis for checkout percentage.
    static func isOneDartFinish(_ remaining: Int) -> Bool {
        remaining == 50 || (remaining >= 2 && remaining <= 40 && remaining % 2 == 0)
    }
}
