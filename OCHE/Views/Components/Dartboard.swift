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
    /// Around the Clock: the active player's current target — highlighted
    /// with a gold ring. `25` represents Bull.
    var targetSegment: Int? = nil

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
                }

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
                            .font(.system(size: max(9, r * 0.115), weight: .bold, design: .default))
                            .foregroundStyle(owner == nil ? Color.white : Theme.background)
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

    private func drawBoard(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        // Thin outer edge, then the black number ring.
        context.fill(Path(ellipseIn: rect(center: center, radius: r)), with: .color(Theme.surfaceElevated))
        context.fill(Path(ellipseIn: rect(center: center, radius: r * rimOuter)), with: .color(Color(hex: 0x0A0A0A)))

        for index in 0..<20 {
            // 20 is a black wedge with red rings; neighbours alternate
            // white with green rings.
            let isLight = index % 2 != 0
            let singleColor: Color = isLight ? Color(hex: 0xF6F3EA) : Color(hex: 0x0E0E0E)
            let ringColor: Color = isLight ? Color(hex: 0x2E9B55) : Color(hex: 0xC63A35)
            let start = angle(for: index, offsetDeg: -9)
            let end = angle(for: index, offsetDeg: 9)

            context.fill(wedge(center: center, innerR: r * doubleInner, outerR: r * doubleOuter, start: start, end: end), with: .color(ringColor))
            context.fill(wedge(center: center, innerR: r * tripleOuter, outerR: r * doubleInner, start: start, end: end), with: .color(singleColor))
            context.fill(wedge(center: center, innerR: r * tripleInner, outerR: r * tripleOuter, start: start, end: end), with: .color(ringColor))
            context.fill(wedge(center: center, innerR: r * bullOuter, outerR: r * tripleInner, start: start, end: end), with: .color(singleColor))
        }

        context.fill(Path(ellipseIn: rect(center: center, radius: r * bullOuter)), with: .color(Color(hex: 0x2E9B55)))
        context.fill(Path(ellipseIn: rect(center: center, radius: r * bullInner)), with: .color(Color(hex: 0xC63A35)))

        for index in 0..<20 {
            let a = angle(for: index, offsetDeg: -9)
            var divider = Path()
            divider.move(to: point(center: center, radius: r * bullOuter, angle: a))
            divider.addLine(to: point(center: center, radius: r * doubleOuter, angle: a))
            context.stroke(divider, with: .color(.black.opacity(0.55)), lineWidth: max(0.5, r * 0.004))
        }
    }

    /// Draws Around the Clock highlight overlays: completed segments tinted
    /// green, and the active target ringed in gold (Theme.amber).
    private func drawAroundClockOverlays(context: GraphicsContext, center: CGPoint, r: CGFloat) {
        for value in completedSegments where value != 25 {
            guard let index = Self.segmentOrder.firstIndex(of: value) else { continue }
            let start = angle(for: index, offsetDeg: -9)
            let end = angle(for: index, offsetDeg: 9)
            context.fill(wedge(center: center, innerR: r * bullOuter, outerR: r * doubleOuter, start: start, end: end), with: .color(Theme.green.opacity(0.35)))
        }

        if let target = targetSegment, target != 25, let index = Self.segmentOrder.firstIndex(of: target) {
            let start = angle(for: index, offsetDeg: -9)
            let end = angle(for: index, offsetDeg: 9)
            let path = wedge(center: center, innerR: r * bullOuter, outerR: r * doubleOuter, start: start, end: end)
            context.stroke(path, with: .color(Theme.amber), lineWidth: max(2, r * 0.02))
        }

        if targetSegment == 25 {
            context.stroke(Path(ellipseIn: rect(center: center, radius: r * tripleInner)), with: .color(Theme.amber), lineWidth: max(2, r * 0.02))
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
            .frame(width: max(8, r * 0.07), height: max(8, r * 0.07))
            .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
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
