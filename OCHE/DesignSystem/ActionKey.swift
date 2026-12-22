import SwiftUI

/// The label of the big call-to-action buttons (NEW GAME, START, PLAY, ...):
/// a lime key with a gloss on the top half, a darker lip underneath, slanted
/// scoreboard lettering and board rings fading out on the right. Put it inside
/// a `Button` or `NavigationLink` with `SquashButtonStyle`.
struct ActionKey: View {
    var title: String
    /// Optional trailing symbol, e.g. an arrow.
    var systemImage: String? = nil
    var height: CGFloat = 58
    var tint: Color = Theme.accent

    private let lip: CGFloat = 4

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(OcheFont.scoreDisplay(height >= 56 ? 30 : 26))
                .tracking(2.5)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .shadow(color: Color.white.opacity(0.3), radius: 0, y: 1)
                .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 4, ty: 0))
            if let systemImage {
                Image(systemName: systemImage)
                    .symbolFont(18, weight: .black)
                    .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
            }
        }
        .foregroundStyle(Theme.onAccent)
        .frame(maxWidth: .infinity, minHeight: height)
        .background { face }
        .padding(.bottom, lip)
        .background {
            RoundedRectangle(cornerRadius: Corner.xl, style: .continuous)
                .fill(tint)
                .overlay(RoundedRectangle(cornerRadius: Corner.xl, style: .continuous).fill(Color.black.opacity(0.5)))
        }
        .shadow(color: tint.opacity(0.28), radius: 14, y: 6)
    }

    private var face: some View {
        let shape = RoundedRectangle(cornerRadius: Corner.xl, style: .continuous)
        return shape
            .fill(LinearGradient(colors: [tint, tint.opacity(0.8)], startPoint: .top, endPoint: .bottom))
            .overlay {
                shape
                    .fill(LinearGradient(colors: [Color.white.opacity(0.3), Color.white.opacity(0)], startPoint: .top, endPoint: .center))
            }
            .overlay(alignment: .trailing) {
                // Board rings cut off by the right edge.
                ZStack {
                    Circle().strokeBorder(Theme.onAccent.opacity(0.10), lineWidth: 5).frame(width: height * 1.7)
                    Circle().strokeBorder(Theme.onAccent.opacity(0.10), lineWidth: 5).frame(width: height * 1.05)
                }
                .offset(x: height * 0.55)
            }
            .overlay(shape.strokeBorder(Color.white.opacity(0.3), lineWidth: 1).padding(0.5))
            .clipShape(shape)
    }
}

/// The quiet sibling of `ActionKey`: a dark glass key with slanted lettering
/// or a symbol, for secondary actions (HOME, share).
struct GhostKey: View {
    var title: String? = nil
    var systemImage: String? = nil
    var width: CGFloat? = nil
    var height: CGFloat = 54

    var body: some View {
        Group {
            if let title {
                Text(title)
                    .font(OcheFont.scoreDisplay(22))
                    .tracking(2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
            } else if let systemImage {
                Image(systemName: systemImage).symbolFont(19, weight: .bold)
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .frame(width: width)
        .frame(maxWidth: width == nil ? .infinity : nil, minHeight: height)
        .background(
            RoundedRectangle(cornerRadius: Corner.xl, style: .continuous)
                .fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: Corner.xl, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .padding(.bottom, 3)
        .background(RoundedRectangle(cornerRadius: Corner.xl, style: .continuous).fill(Color.black.opacity(0.5)))
    }
}
