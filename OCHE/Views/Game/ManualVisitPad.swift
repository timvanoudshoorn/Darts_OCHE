import SwiftUI

/// Keypad for typing in the total of a three-dart visit instead of tapping
/// every dart. Shows what was typed, says right away when the total cannot be
/// thrown with three darts, and offers the common totals as one-tap chips.
struct ManualVisitPad: View {
    var accent: Color
    /// Label above the number, e.g. "Visit total" or "Round score".
    var title: String = "Visit total"
    /// Whether a total can be made with three darts in the current situation.
    var isValid: (Int) -> Bool
    /// Common totals offered as chips.
    var quickTotals: [Int] = [0, 26, 41, 45, 60, 85, 100, 140, 180]
    var onSubmit: (Int) -> Void

    @State private var text = ""

    private var value: Int? { text.isEmpty ? nil : Int(text) }
    private var valid: Bool { value.map(isValid) ?? false }

    private let keys: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["⌫", "0", "OK"]]

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 2) {
                Text(title.uppercased())
                    .font(OcheFont.label(12))
                    .foregroundStyle(Theme.textSecondary)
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
            .accessibilityElement(children: .combine)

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

            VStack(spacing: 8) {
                ForEach(keys, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(row, id: \.self) { key in keyButton(key) }
                    }
                }
            }
        }
    }

    private var hint: String {
        guard let v = value else { return "Type the total of your three darts" }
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
                    Text(key).font(OcheFont.button(isOK ? 22 : 26))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: Corner.md)
                    .fill(isOK ? AnyShapeStyle(valid ? accent : accent.opacity(0.25))
                               : AnyShapeStyle(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom)))
            )
            .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .foregroundStyle(isOK ? Color.black : Theme.textPrimary)
        }
        .buttonStyle(SquashButtonStyle())
        .disabled(isOK && !valid)
        .accessibilityLabel(key == "⌫" ? "Delete" : (isOK ? "Confirm total" : key))
    }

    private func press(_ key: String) {
        switch key {
        case "⌫": if !text.isEmpty { text.removeLast() }
        case "OK":
            if let v = value, isValid(v) { onSubmit(v); text = "" }
        default:
            if text == "0" { text = key } else if text.count < 3 { text += key }
        }
    }
}
