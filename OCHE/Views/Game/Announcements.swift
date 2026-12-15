import SwiftUI

extension View {
    /// Says "You require …" when a turn starts on a score that can be
    /// finished. `turn` is anything that differs from one turn to the next.
    func callsRequirement<Turn: Equatable>(_ turn: Turn, remaining: @escaping () -> Int) -> some View {
        self
            .onAppear { SpeechCaller.shared.callRequire(remaining()) }
            .onChange(of: turn) { _ in SpeechCaller.shared.callRequire(remaining()) }
    }

    /// The big moment for a 180: raise `trigger` to show it.
    func oneEighty(_ trigger: Int) -> some View {
        modifier(OneEightyModifier(trigger: trigger))
    }
}

private struct OneEightyModifier: ViewModifier {
    let trigger: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if shown {
                    OneEightyOverlay()
                        .transition(.opacity)
                }
            }
            .onChange(of: trigger) { _ in
                withAnimation(.easeOut(duration: 0.15)) { shown = true }
                HapticManager.shared.checkout()
                let mine = trigger
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    if mine == trigger { withAnimation(.easeIn(duration: 0.25)) { shown = false } }
                }
            }
    }
}

/// Full screen "180" with confetti. Never blocks the pad.
private struct OneEightyOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.82)
            if !reduceMotion {
                ConfettiBurst()
            }
            VStack(spacing: 0) {
                Text("180")
                    .font(OcheFont.scoreDisplay(190))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .shadow(color: Theme.accent.opacity(0.8), radius: 40)
                Text("ONE HUNDRED AND EIGHTY")
                    .font(OcheFont.heading(20))
                    .tracking(2)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(Spacing.xl)
            .scaleEffect(landed || reduceMotion ? 1 : 2.4)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityLabel("One hundred and eighty")
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { landed = true }
        }
    }
}
