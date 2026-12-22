import SwiftUI

/// Keypad for typing in the total of a three-dart visit instead of tapping
/// every dart. Shows what was typed, says right away when the total cannot be
/// thrown with three darts, and offers the common totals as one-tap chips.
struct ManualVisitPad: View {
    var accent: Color
    /// Label above the number, e.g. "Visit total" or "Round score".
    var title: String = "Visit total"
    /// The score before this visit. When set, the player can also type what
    /// is left on the board instead of what they scored.
    var remaining: Int? = nil
    /// Whether a total can be made with three darts in the current situation.
    var isValid: (Int) -> Bool
    /// Common totals offered as chips.
    var quickTotals: [Int] = [0, 26, 41, 45, 60, 85, 100, 140, 180]
    /// What the dartboard next to the typed number shows.
    var boardHits: [Dart] = []
    var boardTarget: Int? = nil
    var onSubmit: (Int) -> Void

    @State private var text = ""
    @AppStorage("input.typeRemaining") private var wantsRemaining = false

    private var typingLeft: Bool { wantsRemaining && remaining != nil }
    private var value: Int? { text.isEmpty ? nil : Int(text) }
    /// The visit total that goes with what was typed.
    private var total: Int? {
        guard let value else { return nil }
        guard typingLeft, let remaining else { return value }
        return remaining - value
    }
    private var valid: Bool { total.map { $0 >= 0 && isValid($0) } ?? false }

    private let keys: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["⌫", "0", "OK"]]

    var body: some View {
        VStack(spacing: 8) {
            // Side by side, so the board still fits above the keys. It takes
            // all the height the rest of the screen leaves over.
            HStack(spacing: 8) {
                GameBoard(hits: boardHits, targetSegment: boardTarget)
                display
            }
            .frame(minHeight: 96, maxHeight: .infinity)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickTotals.filter(isValid), id: \.self) { total in
                        Button { onSubmit(total); text = "" } label: {
                            Text("\(total)")
                                .font(OcheFont.button(16))
                                .padding(.horizontal, 14)
                                .frame(minWidth: 44, minHeight: 44)
                                .background(Capsule().fill(accent.opacity(0.14)))
                                .overlay(Capsule().strokeBorder(accent.opacity(0.5), lineWidth: 1))
                                .foregroundStyle(accent)
                        }
                        .buttonStyle(SquashButtonStyle())
                        .accessibilityLabel("Score \(total)")
                    }
                }
            }

            VStack(spacing: 6) {
                ForEach(keys, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self) { key in keyButton(key) }
                    }
                }
            }
        }
    }

    /// The number being typed, with what it means underneath.
    private var display: some View {
        VStack(spacing: 2) {
            if remaining == nil {
                Text(title.uppercased())
                    .font(OcheFont.label(12))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Button {
                    wantsRemaining.toggle()
                    text = ""
                } label: {
                    Label(typingLeft ? "SCORE LEFT" : title.uppercased(), systemImage: "arrow.left.arrow.right")
                        .font(OcheFont.label(12))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(accent.opacity(0.14)))
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityHint("Switches between typing what you scored and what you have left")
            }
            Text(text.isEmpty ? "–" : text)
                .font(OcheFont.scoreDisplay(52))
                .lineLimit(1)
                .foregroundStyle(text.isEmpty ? Theme.textTertiary : (valid ? Theme.textPrimary : Theme.bust))
            Text(hint)
                .font(OcheFont.body(13))
                .foregroundStyle(hintIsError ? Theme.bust : Theme.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .frame(minHeight: 18)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private var hint: String {
        guard let v = total else {
            return typingLeft ? "Type what you have left" : "Type the total of your three darts"
        }
        if typingLeft {
            if v < 0 { return "That is more than you had" }
            return valid ? "Scored \(v). Tap OK to confirm" : "You can't score \(v) with three darts"
        }
        if v > 180 { return "180 is the most three darts can score" }
        return valid ? "Tap OK to confirm" : "\(v) can't be scored with three darts"
    }

    private var hintIsError: Bool { value != nil && !valid }

    @ViewBuilder
    private func keyButton(_ key: String) -> some View {
        let isOK = key == "OK"
        Button {
            press(key)
        } label: {
            Group {
                if key == "⌫" {
                    Image(systemName: "delete.left.fill").font(.title3)
                } else {
                    Text(key)
                        .font(OcheFont.scoreDisplay(isOK ? 24 : 30))
                        .tracking(isOK ? 2 : 0)
                        .shadow(color: isOK ? Color.white.opacity(0.3) : Color.black.opacity(0.55), radius: 0, y: isOK ? 1 : 1.5)
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(
                RoundedRectangle(cornerRadius: Corner.md)
                    .fill(isOK ? AnyShapeStyle(LinearGradient(colors: [valid ? accent : accent.opacity(0.25), (valid ? accent : accent.opacity(0.25)).opacity(0.8)], startPoint: .top, endPoint: .bottom))
                               : AnyShapeStyle(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom)))
            )
            .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(Color.white.opacity(isOK ? 0.3 : 0.11), lineWidth: 1))
            .padding(.bottom, 3)
            .background(RoundedRectangle(cornerRadius: Corner.md).fill(Color.black.opacity(0.5)))
            .foregroundStyle(isOK ? Theme.onAccent : Theme.textPrimary)
        }
        .buttonStyle(SquashButtonStyle())
        .disabled(isOK && !valid)
        .accessibilityLabel(key == "⌫" ? "Delete" : (isOK ? "Confirm total" : key))
    }

    private func press(_ key: String) {
        switch key {
        case "⌫": if !text.isEmpty { text.removeLast() }
        case "OK":
            if valid, let total { onSubmit(total); text = "" }
        default:
            if text == "0" { text = key } else if text.count < 3 { text += key }
        }
    }
}
