import SwiftUI

/// A reactive, authentically-colored dartboard graphic. Pass the darts thrown
/// this turn as `hits` to drop animated markers where they landed, and set
/// `flashDart` to briefly glow the segment that was just hit.
///
/// Geometry is computed once per draw from the available size, so the same
/// view works as a small home-screen hero or a large in-game centerpiece.
struct Dartboard: View {
    var hits: [Dart] = []
    var flashDart: Dart? = nil

    /// Around the Clock: segments already completed by the active player,
    /// dimmed/highlighted in green. `25` represents Bull.
    var completedSegments: Set<Int> = []
    /// The number to aim at: lit up while the rest of the face is shaded.
    /// `25` represents Bull.
    var targetSegment: Int? = nil
    /// Narrows the target to its double or triple ring. Without a target
    /// number the whole ring lights up ("any double").
    var targetRing: Multiplier? = nil

    /// Killer: segments claimed by a player, tinted in that player's colour.
    var segmentOwners: [Int: Color] = [:]
    /// Killer: claimed segments whose owner is out (drawn grey).
    var deadSegments: Set<Int> = []

    /// Standard board order, clockwise starting from the top (12 o'clock).
    static let segmentOrder = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]

    // Radii as fractions of the board radius `r`.
    // Tournament proportions: the scoring area ends at the outer double
    // (0.73 r); a wide black ring outside it carries the numbers. The single
    // bull is a touch larger than regulation so it reads clearly when small.
    private let bullInner: CGFloat = 0.036
    private let bullOuter: CGFloat = 0.085
    private let tripleInner: CGFloat = 0.42
    private let tripleOuter: CGFloat = 0.47
    private let doubleInner: CGFloat = 0.68
    private let doubleOuter: CGFloat = 0.73
    private let rimOuter: CGFloat = 0.975
    private let numberRadius: CGFloat = 0.855

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let r = size / 2
            let center = CGPoint(x: r, y: r)

            ZStack {
                Canvas { context, _ in
                    drawBoard(context: context, center: center, r: r)
                    drawAroundClockOverlays(context: context, center: center, r: r)
                    drawOwnerOverlays(context: context, center: center, r: r)
                    drawSisal(context: context, center: center, r: r)
                    drawWires(context: context, center: center, r: r)
                    drawTarget(context: context, center: center, r: r)
                }
                // Lifts the board off the screen.
                .shadow(color: .black.opacity(0.55), radius: r * 0.07, y: r * 0.05)

                ForEach(Array(Self.segmentOrder.enumerated()), id: \.offset) { index, value in
                    // Fixed-size (not Dynamic Type): these are board geometry.
                    let owner = segmentOwners[value]
                    ZStack {
                        if let owner {
                            Circle()
                                .fill(deadSegments.contains(value) ? Theme.textTertiary : owner)
                                .frame(width: r * 0.19, height: r * 0.19)
                        }
                        Text("\(value)")
                            .font(.custom("Rajdhani-Bold", fixedSize: max(10, r * 0.14)))
                            .foregroundStyle(owner != nil ? Theme.background : (value == targetSegment ? Theme.accent : Color(hex: 0xD9D6CC)))
                    }
                    .position(point(center: center, radius: r * numberRadius, angle: angle(for: index, offsetDeg: 0)))
                    .accessibilityHidden(true)
                }

                if let flashDart {
                    FlashHighlight(dart: flashDart, r: r)
                        .id(flashDart.id)
                }

                ForEach(hits) { hit in
                    DartMarker(dart: hit, center: center, r: r)
                }
            }
            .frame(width: size, height: size)
            .animation(.easeOut(duration: 0.25), value: hits)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hits.isEmpty ? "Dartboard" : "Dartboard. Darts: " + hits.map(\.fullLabel).joined(separator: ", "))
    }

    // MARK: Drawing

    /// The bezel, the number ring and the coloured sisal.
    private func drawBoard(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        // Steel bezel, lit from the top left.
        let bezel = Gradient(colors: [Color(hex: 0x8D929C), Color(hex: 0x2A2D34), Color(hex: 0x55595F), Color(hex: 0x17191E)])
        context.fill(
            Path(ellipseIn: rect(center: center, radius: r)),
            with: .linearGradient(bezel,
                                  startPoint: CGPoint(x: center.x - r * 0.7, y: center.y - r * 0.7),
                                  endPoint: CGPoint(x: center.x + r * 0.7, y: center.y + r * 0.7))
        )
        context.fill(Path(ellipseIn: rect(center: center, radius: r * rimOuter)), with: .color(Color(hex: 0x0C0C0D)))

        for index in 0..<20 {
            // 20 is a black wedge with red rings; neighbours alternate
            // cream with green rings.
            let isLight = index % 2 != 0
            let singleColor: Color = isLight ? Color(hex: 0xE8DEC3) : Color(hex: 0x171614)
            let ringColor: Color = isLight ? Color(hex: 0x1F8F58) : Color(hex: 0xC93B31)
            let start = angle(for: index, offsetDeg: -9)
            let end = angle(for: index, offsetDeg: 9)

            context.fill(wedge(center: center, innerR: r * doubleInner, outerR: r * doubleOuter, start: start, end: end), with: .color(ringColor))
            context.fill(wedge(center: center, innerR: r * tripleOuter, outerR: r * doubleInner, start: start, end: end), with: .color(singleColor))
            context.fill(wedge(center: center, innerR: r * tripleInner, outerR: r * tripleOuter, start: start, end: end), with: .color(ringColor))
            context.fill(wedge(center: center, innerR: r * bullOuter, outerR: r * tripleInner, start: start, end: end), with: .color(singleColor))
        }

        context.fill(Path(ellipseIn: rect(center: center, radius: r * bullOuter)), with: .color(Color(hex: 0x1F8F58)))
        context.fill(Path(ellipseIn: rect(center: center, radius: r * bullInner)), with: .color(Color(hex: 0xC93B31)))
    }

    /// Bristle grain and a soft light from the top left, so the face reads as
    /// sisal and not as flat paint.
    private func drawSisal(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        let face: CGFloat = r * doubleOuter
        if r > 70 {
            var rng = SeededGenerator(seed: 180)
            let dot: CGFloat = max(0.7, r * 0.006)
            var dark = Path()
            var light = Path()
            for i in 0..<900 {
                let radius: CGFloat = face * CGFloat(Double.random(in: 0...1, using: &rng).squareRoot())
                let a: CGFloat = CGFloat(Double.random(in: 0..<(2 * Double.pi), using: &rng))
                let box = CGRect(x: center.x + radius * cos(a), y: center.y + radius * sin(a), width: dot, height: dot)
                if i % 2 == 0 {
                    dark.addEllipse(in: box)
                } else {
                    light.addEllipse(in: box)
                }
            }
            context.fill(dark, with: .color(Color.black.opacity(0.22)))
            context.fill(light, with: .color(Color.white.opacity(0.10)))
        }

        let lamp = Gradient(colors: [Color.white.opacity(0.14), Color.clear, Color.black.opacity(0.32)])
        context.fill(
            Path(ellipseIn: rect(center: center, radius: face)),
            with: .radialGradient(lamp,
                                  center: CGPoint(x: center.x - r * 0.28, y: center.y - r * 0.34),
                                  startRadius: 0, endRadius: r * 1.15)
        )
    }

    /// The steel spider: every ring and spoke, with a shadow under the wire.
    private func drawWires(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        var spider = Path()
        for f in [bullInner, bullOuter, tripleInner, tripleOuter, doubleInner, doubleOuter] {
            spider.addEllipse(in: rect(center: center, radius: r * f))
        }
        for index in 0..<20 {
            let a = angle(for: index, offsetDeg: -9)
            spider.move(to: point(center: center, radius: r * bullOuter, angle: a))
            spider.addLine(to: point(center: center, radius: r * doubleOuter, angle: a))
        }
        let width: CGFloat = max(0.6, r * 0.007)
        let under = spider.applying(CGAffineTransform(translationX: width * 0.6, y: width * 0.8))
        context.stroke(under, with: .color(Color.black.opacity(0.55)), lineWidth: width)
        context.stroke(spider, with: .color(Color(hex: 0xC4C8CE).opacity(0.85)), lineWidth: width)

        // The wire ring that carries the numbers.
        context.stroke(Path(ellipseIn: rect(center: center, radius: r * 0.785)),
                       with: .color(Color.white.opacity(0.16)), lineWidth: width)
    }

    /// What to aim at: everything else steps back and the target gets a lime
    /// edge. A whole wedge, one ring of it, or a ring all the way round.
    private func drawTarget(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        guard targetSegment != nil || targetRing != nil else { return }
        let ring: (inner: CGFloat, outer: CGFloat)
        switch targetRing {
        case .double: ring = (doubleInner, doubleOuter)
        case .triple: ring = (tripleInner, tripleOuter)
        default: ring = (bullOuter, doubleOuter)
        }
        var shape: Path
        if targetSegment == 25 {
            // The double of the bull is its red centre.
            shape = Path(ellipseIn: rect(center: center, radius: r * (targetRing == .double ? bullInner : bullOuter)))
        } else if let target = targetSegment {
            guard let index = Self.segmentOrder.firstIndex(of: target) else { return }
            shape = wedge(center: center, innerR: r * ring.inner, outerR: r * ring.outer,
                          start: angle(for: index, offsetDeg: -9), end: angle(for: index, offsetDeg: 9))
        } else {
            shape = Path(ellipseIn: rect(center: center, radius: r * ring.outer))
            shape.addEllipse(in: rect(center: center, radius: r * ring.inner))
        }
        var shade = Path(ellipseIn: rect(center: center, radius: r * doubleOuter))
        shade.addPath(shape)
        context.fill(shade, with: .color(Color.black.opacity(0.45)), style: FillStyle(eoFill: true))
        context.stroke(shape, with: .color(Theme.accent), lineWidth: max(2, r * 0.018))
    }

    /// Around the Clock: completed segments tinted green.
    private func drawAroundClockOverlays(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        for value in completedSegments where value != 25 {
            guard let index = Self.segmentOrder.firstIndex(of: value) else { continue }
            let start = angle(for: index, offsetDeg: -9)
            let end = angle(for: index, offsetDeg: 9)
            context.fill(wedge(center: center, innerR: r * bullOuter, outerR: r * doubleOuter, start: start, end: end), with: .color(Theme.green.opacity(0.35)))
        }

        if completedSegments.contains(25) {
            context.fill(Path(ellipseIn: rect(center: center, radius: r * bullOuter)), with: .color(Theme.green.opacity(0.35)))
        }
    }

    /// Killer: a claimed number lights its whole wedge in the owner's colour.
    private func drawOwnerOverlays(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        for (value, color) in segmentOwners {
            guard let index = Self.segmentOrder.firstIndex(of: value) else { continue }
            let dead = deadSegments.contains(value)
            context.fill(
                wedge(center: center, innerR: r * bullOuter, outerR: r * doubleOuter,
                      start: angle(for: index, offsetDeg: -9), end: angle(for: index, offsetDeg: 9)),
                with: .color((dead ? Theme.textTertiary : color).opacity(dead ? 0.55 : 0.62))
            )
        }
    }

    // MARK: Geometry helpers

    private func angle(for index: Int, offsetDeg: Double) -> Angle {
        .degrees(-90 + Double(index) * 18 + offsetDeg)
    }

    private func point(center: CGPoint, radius: CGFloat, angle: Angle) -> CGPoint {
        CGPoint(x: center.x + radius * CGFloat(cos(angle.radians)), y: center.y + radius * CGFloat(sin(angle.radians)))
    }

    private func rect(center: CGPoint, radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private func wedge(center: CGPoint, innerR: CGFloat, outerR: CGFloat, start: Angle, end: Angle) -> Path {
        var path = Path()
        path.move(to: point(center: center, radius: innerR, angle: start))
        path.addLine(to: point(center: center, radius: outerR, angle: start))
        path.addArc(center: center, radius: outerR, startAngle: start, endAngle: end, clockwise: false)
        path.addLine(to: point(center: center, radius: innerR, angle: end))
        path.addArc(center: center, radius: innerR, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// An annular wedge (one board segment, at one ring) as a `Shape`, used so
/// the checkout/hit flash can be drawn with SwiftUI fill + animatable opacity.
private struct WedgeShape: Shape {
    var index: Int
    var innerFrac: CGFloat
    var outerFrac: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let start = Angle.degrees(-90 + Double(index) * 18 - 9)
        let end = Angle.degrees(-90 + Double(index) * 18 + 9)

        func pt(_ radius: CGFloat, _ angle: Angle) -> CGPoint {
            CGPoint(x: center.x + radius * CGFloat(cos(angle.radians)), y: center.y + radius * CGFloat(sin(angle.radians)))
        }

        var path = Path()
        path.move(to: pt(r * innerFrac, start))
        path.addLine(to: pt(r * outerFrac, start))
        path.addArc(center: center, radius: r * outerFrac, startAngle: start, endAngle: end, clockwise: false)
        path.addLine(to: pt(r * innerFrac, end))
        path.addArc(center: center, radius: r * innerFrac, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// A brief glowing highlight over the segment/ring (or bull) that was just
/// hit — flashes in, then fades out on its own.
private struct FlashHighlight: View {
    let dart: Dart
    let r: CGFloat

    @State private var glow = false

    var body: some View {
        Group {
            if dart.isBull {
                let frac: CGFloat = dart.multiplier == .double ? 0.036 : 0.085
                Circle()
                    .fill(dart.multiplier.color.opacity(glow ? 0.6 : 0))
                    .frame(width: r * frac * 2.4, height: r * frac * 2.4)
            } else if !dart.isMiss, let index = Dartboard.segmentOrder.firstIndex(of: dart.value) {
                let fracs = ringFractions(for: dart.multiplier)
                WedgeShape(index: index, innerFrac: fracs.0, outerFrac: fracs.1)
                    .fill(dart.multiplier.color.opacity(glow ? 0.55 : 0))
                    .frame(width: r * 2, height: r * 2)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeOut(duration: 0.18)) { glow = true }
            withAnimation(.easeIn(duration: 0.55).delay(0.25)) { glow = false }
        }
    }

    private func ringFractions(for multiplier: Multiplier) -> (CGFloat, CGFloat) {
        switch multiplier {
        case .single: return (0.085, 0.68)
        case .double: return (0.68, 0.73)
        case .triple: return (0.42, 0.47)
        }
    }
}

/// A small dot marking where a thrown dart landed, dropping in with a spring.
/// Position is deterministic per-dart (seeded by its UUID) so re-renders
/// don't jitter the marker around.
struct DartMarker: View {
    let dart: Dart
    let center: CGPoint
    let r: CGFloat

    @State private var appeared = false

    var body: some View {
        Circle()
            .fill(dart.isMiss ? Theme.textTertiary : dart.multiplier.color)
            .frame(width: max(9, r * 0.085), height: max(9, r * 0.085))
            .overlay(Circle().stroke(Color.black.opacity(0.75), lineWidth: 2))
            .overlay(Circle().fill(Color.white).frame(width: max(3, r * 0.028), height: max(3, r * 0.028)))
            .shadow(color: .black.opacity(0.6), radius: 2, x: 2, y: 3)
            .scaleEffect(appeared ? 1 : 2.6)
            .opacity(appeared ? 1 : 0)
            .position(position())
            .onAppear {
                withAnimation(Motion.tap) {
                    appeared = true
                }
            }
    }

    private func position() -> CGPoint {
        var rng = SeededGenerator(seed: UInt64(bitPattern: Int64(dart.id.hashValue)))

        if dart.isMiss {
            let angle = Angle.degrees(Double.random(in: 0..<360, using: &rng))
            let radius = r * 0.92
            return CGPoint(x: center.x + radius * CGFloat(cos(angle.radians)), y: center.y + radius * CGFloat(sin(angle.radians)))
        }

        if dart.isBull {
            let radius = r * (dart.multiplier == .double ? 0.012 : 0.06)
            let angle = Angle.degrees(Double.random(in: 0..<360, using: &rng))
            return CGPoint(x: center.x + radius * CGFloat(cos(angle.radians)), y: center.y + radius * CGFloat(sin(angle.radians)))
        }

        let index = Dartboard.segmentOrder.firstIndex(of: dart.value) ?? 0
        let baseAngle = -90.0 + Double(index) * 18.0
        let angleDeg = baseAngle + Double.random(in: -7...7, using: &rng)

        let radiusFrac: Double
        switch dart.multiplier {
        case .single: radiusFrac = Double.random(in: 0.52...0.64, using: &rng)
        case .double: radiusFrac = 0.705
        case .triple: radiusFrac = 0.445
        }

        let angle = Angle.degrees(angleDeg)
        let radius = r * radiusFrac
        return CGPoint(x: center.x + radius * CGFloat(cos(angle.radians)), y: center.y + radius * CGFloat(sin(angle.radians)))
    }
}
