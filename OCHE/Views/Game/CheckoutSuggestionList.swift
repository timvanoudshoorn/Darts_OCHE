import SwiftUI

/// Displays one or more checkout suggestions for the current remaining score.
/// The first is labeled "CHECKOUT:"; any further same-dart-count alternatives
/// (see `CheckoutTable.suggestions`) are listed below as dimmer "or" rows.
struct CheckoutSuggestionList: View {
    let suggestions: [CheckoutTable.Suggestion]
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(suggestions.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    Text(i == 0 ? "CHECKOUT" : "OR")
                        .font(OcheFont.label(12))
                        .foregroundStyle(Theme.textTertiary)
                    // One chip per dart, coloured like the number pad:
                    // double green, triple red, single white.
                    ForEach(Array(suggestions[i].labels.enumerated()), id: \.offset) { _, label in
                        let c = chipColor(label)
                        Text(label)
                            .font(OcheFont.bodyBold(i == 0 ? 15 : 13))
                            .foregroundStyle(c)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(c.opacity(0.14)))
                            .overlay(Capsule().strokeBorder(c.opacity(0.5), lineWidth: 1))
                    }
                }
                .opacity(i == 0 ? 1 : 0.8)
            }
        }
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
