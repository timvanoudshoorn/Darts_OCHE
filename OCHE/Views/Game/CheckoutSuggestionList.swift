import SwiftUI

/// The checkout bar: the suggested route for the current score, one chip per
/// dart, with the finishing dart as a solid chip. Further routes with the
/// same number of darts (see `CheckoutTable.suggestions`) follow as "or" rows.
struct CheckoutSuggestionList: View {
    let suggestions: [CheckoutTable.Suggestion]
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            ForEach(suggestions.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    Text(i == 0 ? "CHECKOUT" : "OR")
                        .font(OcheFont.label(13))
                        .tracking(0.8)
                        .foregroundStyle(i == 0 ? color : Theme.textSecondary)
                    Spacer(minLength: 4)
                    ForEach(Array(suggestions[i].labels.enumerated()), id: \.offset) { index, label in
                        let isFinish = i == 0 && index == suggestions[i].labels.count - 1
                        Text(label)
                            .font(OcheFont.button(i == 0 ? 19 : 15))
                            .lineLimit(1)
                            .foregroundStyle(isFinish ? Theme.onAccent : chipColor(label))
                            .padding(.horizontal, 10)
                            .frame(minWidth: 40, minHeight: i == 0 ? 30 : 24)
                            .background(RoundedRectangle(cornerRadius: 9).fill(isFinish ? color : Theme.surfaceElevated))
                    }
                }
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 14).fill(color.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(color.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(suggestions.enumerated().map { ($0.offset == 0 ? "Checkout: " : "Or: ") + $0.element.labels.joined(separator: ", ") }.joined(separator: ". "))
    }

    /// Same meaning as everywhere else: double (and the 50 bull) green,
    /// triple red, single white.
    private func chipColor(_ label: String) -> Color {
        let l = label.uppercased()
        if l.contains("BULL") || l.hasPrefix("D") { return Theme.double }
        if l.hasPrefix("T") { return Theme.triple }
        return Theme.textPrimary
    }
}
