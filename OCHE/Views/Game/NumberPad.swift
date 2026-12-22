import SwiftUI

/// Visual state for a single number pad button, decided by the game engine
/// for the *current* multiplier/target.
enum NumberPadCellState: Equatable {
    /// Plain scoring button.
    case normal
    /// Hitting this would score against the current target (Around the Clock /
    /// Cricket open number) — accent-colored ring.
    case target
    /// Hitting this lands in checkout range (but isn't the checkout itself) —
    /// teal "near-out" highlight with a → arrow.
    case near
    /// Hitting this is the *exact* checkout — glows/pulses with "OUT ✓".
    case checkout
    /// Hitting this would bust — dimmed red.
    case bust
}

/// The number pad — re-tints entirely based on the active multiplier
/// (Single = cream, Double = green, Triple = red) and surfaces per-button
/// state (checkout / bust / near-out / target) computed by the active engine.
///
/// Designed for one-handed reach: lives in the lower portion of the screen
/// with large, dense buttons so the whole board is reachable by thumb.
struct NumberPad: View {
    @Binding var multiplier: Multiplier
    var accent: Color

    /// Computes the visual state for a candidate dart. Engines that don't
    /// need a particular state (e.g. Cricket has no "bust") simply never
    /// return it.
    var stateFor: (Dart) -> NumberPadCellState

    /// Whether the bull button should allow Triple (it never does on a real
    /// board — handled automatically by `Dart.init`, this just controls the
    /// displayed multiplier).
    var onThrow: (Dart) -> Void

    /// Double and Triple apply to one dart; leaving them on is how a single
    /// gets entered as a triple by accident.
    private func throwDart(_ dart: Dart) {
        onThrow(dart)
        multiplier = .single
    }

    var body: some View {
        VStack(spacing: Spacing.sm) {
            MultiplierSelector(multiplier: $multiplier)

            // Individual keycaps in a tight grid.
            VStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(1...5, id: \.self) { column in
                            numberKey(row * 5 + column)
                        }
                    }
                }
                // 25 and the bull are their own keys, so neither depends on
                // the multiplier above.
                HStack(spacing: 6) {
                    bullKey(Dart(value: 25, multiplier: .single), label: "25")
                    bullKey(Dart(value: 25, multiplier: .double), label: "BULL")
                    NumberPadButton(dart: Dart.miss, state: .normal, accent: accent, customLabel: "MISS") {
                        throwDart(Dart.miss)
                    }
                }
            }
        }
    }

    private func numberKey(_ n: Int) -> some View {
        let dart = Dart(value: n, multiplier: multiplier)
        return NumberPadButton(dart: dart, state: stateFor(dart), accent: accent) {
            throwDart(dart)
        }
    }

    private func bullKey(_ dart: Dart, label: String) -> some View {
        NumberPadButton(dart: dart, state: stateFor(dart), accent: accent, customLabel: label) {
            throwDart(dart)
        }
    }
}

/// Single/Double/Triple as a segmented control. The labels carry the
/// multiplier colour (double green, triple red) and the keys below follow.
struct MultiplierSelector: View {
    @Binding var multiplier: Multiplier

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Multiplier.allCases) { mult in
                let isActive = multiplier == mult
                Button {
                    withAnimation(Motion.snap) {
                        multiplier = mult
                    }
                } label: {
                    Text(mult.fullName.uppercased())
                        .font(OcheFont.scoreDisplay(19))
                        .tracking(1.5)
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 11)
                                .fill(isActive
                                      ? AnyShapeStyle(LinearGradient(colors: [mult.color, mult.color.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                                      : AnyShapeStyle(Color.clear))
                        )
                        .foregroundStyle(isActive ? Theme.onAccent : mult.color)
                        .contentShape(Rectangle())
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.stroke, lineWidth: 1))
    }
}

/// One scoring button. Re-tints based on `dart.multiplier` and overlays the
/// `state` (checkout glow, bust dim, near-out arrow, target ring).
struct NumberPadButton: View {
    let dart: Dart
    let state: NumberPadCellState
    let accent: Color
    var customLabel: String? = nil
    /// Square, borderless key for use inside the pad's single block.
    var flat: Bool = false
    let action: () -> Void

    @State private var pulse = false
    @State private var ripple = false

    private var baseColor: Color {
        dart.isMiss ? Theme.textSecondary : dart.multiplier.color
    }

    private var radius: CGFloat { flat ? 0 : 13 }

    var body: some View {
        Button {
            ripple = false
            DispatchQueue.main.async { ripple = true }
            action()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: radius)
                    .fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: radius)
                    .fill(stateTint)
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(flat && state == .normal ? Color.clear : borderColor, lineWidth: borderWidth)

                if ripple {
                    RippleBurst(color: baseColor)
                        .clipShape(RoundedRectangle(cornerRadius: radius))
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.46) { ripple = false }
                        }
                }

                // Rings behind the number, like the double and triple rings
                // on the board: one for a double, two for a triple.
                if customLabel == nil, !dart.isMiss, dart.multiplier != .single {
                    Circle()
                        .strokeBorder(baseColor.opacity(0.40), lineWidth: 1.5)
                        .frame(width: 46, height: 46)
                    if dart.multiplier == .triple {
                        Circle()
                            .strokeBorder(baseColor.opacity(0.40), lineWidth: 1.5)
                            .frame(width: 36, height: 36)
                    }
                }

                VStack(spacing: 2) {
                    Text(customLabel ?? "\(dart.value)")
                        .font(OcheFont.scoreDisplay((customLabel?.count ?? 0) > 2 ? 21 : 31))
                        .tracking((customLabel?.count ?? 0) > 2 ? 1.5 : 0)
                        .foregroundStyle(LinearGradient(colors: [textColor, textColor.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                        .shadow(color: .black.opacity(0.55), radius: 0, y: 1.5)
                        // Leaning forward, like numbers on a scoreboard.
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    if state == .checkout {
                        Label("OUT", systemImage: "checkmark")
                            .font(OcheFont.label(11))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(Color.black.opacity(0.65))
                    } else if state == .near {
                        Image(systemName: "arrow.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Theme.near)
                    }
                }
            }
            .frame(height: 54)
            // The edge of the key below it.
            .background(
                RoundedRectangle(cornerRadius: radius)
                    .fill(Color.black.opacity(0.5))
                    .offset(y: 3)
            )
        }
        .buttonStyle(SquashButtonStyle())
        .scaleEffect(state == .checkout && pulse && !flat ? 1.06 : 1.0)
        .brightness(state == .checkout && pulse && flat ? 0.12 : 0)
        .onAppear {
            if state == .checkout {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
        }
        .onChange(of: state) { newValue in
            pulse = (newValue == .checkout)
        }
        .opacity(state == .bust ? 0.45 : 1.0)
        .accessibilityLabel(accessibilityLabel)
    }

    /// The exact-checkout button gets a confident *solid* fill (not just a
    /// tint) — it's the one button on the pad that should visually shout;
    /// everything else stays a light tint at most.
    private var stateTint: Color {
        switch state {
        case .checkout: return baseColor
        case .bust: return Theme.bust.opacity(0.10)
        case .near: return Theme.near.opacity(0.14)
        case .target: return accent.opacity(0.16)
        case .normal: return .clear
        }
    }

    private var borderColor: Color {
        switch state {
        case .checkout: return Color.clear
        case .bust: return Theme.bust.opacity(0.45)
        case .near: return Theme.near
        case .target: return accent
        case .normal: return Color.white.opacity(0.11)
        }
    }

    private var borderWidth: CGFloat {
        switch state {
        case .target: return 2
        case .near: return 1.5
        default: return 1
        }
    }

    private var textColor: Color {
        if dart.isMiss { return Theme.textSecondary }
        if state == .checkout { return Color.black }
        return baseColor
    }

    private var accessibilityLabel: String {
        var label = dart.fullLabel
        switch state {
        case .checkout: label += ", checkout available"
        case .bust: label += ", would bust"
        case .near: label += ", checkout range"
        case .target: label += ", target number"
        case .normal: break
        }
        return label
    }
}
