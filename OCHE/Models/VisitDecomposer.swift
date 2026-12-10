import Foundation

/// Turns a typed-in visit total ("I scored 100") into a plausible set of darts.
///
/// Manual entry only gives us a total, but the engines and stats work on
/// individual darts. The decomposer finds `count` real board darts that add up
/// to the total, trying high-scoring darts first so 180 becomes T20 T20 T20.
/// The darts are a stand-in: the *total* is exactly what the player typed, the
/// exact segments are not known.
enum VisitDecomposer {

    /// Every dart that can be thrown, best first (triples before doubles
    /// before singles at equal points), misses last.
    static let pool: [Dart] = {
        var all: [Dart] = []
        for n in 1...20 {
            for m in Multiplier.allCases { all.append(Dart(value: n, multiplier: m)) }
        }
        all.append(Dart(value: 25, multiplier: .single))
        all.append(Dart(value: 25, multiplier: .double))
        all.append(Dart.miss)
        return all.sorted {
            if $0.points != $1.points { return $0.points > $1.points }
            return $0.multiplier.rawValue > $1.multiplier.rawValue
        }
    }()

    /// Highest score one dart can make.
    private static let maxDart = 60

    /// Finds `count` darts adding up to `total`.
    /// - Parameters:
    ///   - lastMustBeDouble: the final dart has to be a double (a checkout).
    ///   - allowed: restricts which darts may be used (e.g. only the round's
    ///     target in Halve-It). Misses are always allowed.
    ///   - accept: lets the caller reject a whole candidate sequence.
    static func darts(
        total: Int,
        count: Int,
        lastMustBeDouble: Bool = false,
        allowed: (Dart) -> Bool = { _ in true },
        accept: ([Dart]) -> Bool = { _ in true }
    ) -> [Dart]? {
        guard total >= 0, count >= 1, total <= count * maxDart else { return nil }
        let usable = pool.filter { $0.isMiss || allowed($0) }
        var prefix: [Dart] = []

        func search(_ left: Int, _ slots: Int) -> [Dart]? {
            if slots == 0 { return left == 0 && accept(prefix) ? prefix : nil }
            if left > slots * maxDart { return nil }
            for dart in usable {
                if dart.points > left { continue }
                if slots == 1, lastMustBeDouble, !dart.isDouble { continue }
                prefix.append(dart)
                if let found = search(left - dart.points, slots - 1) { return found }
                prefix.removeLast()
            }
            return nil
        }
        return search(total, count)
    }

    /// Whether three darts can make this total at all (179 cannot, for example).
    static func isPossible(total: Int) -> Bool {
        darts(total: total, count: 3) != nil
    }
}
