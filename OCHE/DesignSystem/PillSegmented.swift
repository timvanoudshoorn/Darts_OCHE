import SwiftUI

/// A segmented control in the app's own look: a dark track with a solid
/// brand-colour pill under the chosen option.
struct PillSegmented<Value: Hashable>: View {
    @Binding var selection: Value
    var options: [(label: String, value: Value)]

    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let on = option.value == selection
                Button {
                    withAnimation(Motion.settle) { selection = option.value }
                } label: {
                    Text(option.label.uppercased())
                        .font(OcheFont.button(15))
                        .tracking(1)
                        .foregroundStyle(on ? Theme.onAccent : Theme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(Theme.accent)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Theme.surface))
        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
    }
}
