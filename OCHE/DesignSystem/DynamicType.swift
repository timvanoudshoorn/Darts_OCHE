import SwiftUI

// Helpers so layouts keep working at large text sizes (Settings > Accessibility
// > Larger Text). See typography.md > Supporting Dynamic Type.

/// Largest text size the app follows: the biggest standard size, not the
/// extra accessibility sizes. A design choice (Tim, 2026-12): at those sizes
/// the compact one-screen layouts lost their look. Text still grows a step
/// with the setting, and FitOrScroll covers small phones.
let appTextLimit = DynamicTypeSize.xxxLarge

/// Shows `content` as one screen when it fits, and only when it does not
/// (large text, small phone) puts it in a scroll view. Keeps the compact
/// one-screen design at normal sizes without ever cutting content off.
struct FitOrScroll<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content()
            ScrollView { content() }
        }
    }
}

/// Point-sized SF Symbol that still grows with the text size.
private struct ScaledSymbolFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight, relativeTo style: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

/// Square frame (for a disc with a letter or number in it) that grows with
/// the text inside it instead of clipping it.
private struct ScaledSquare: ViewModifier {
    @ScaledMetric private var side: CGFloat

    init(side: CGFloat, relativeTo style: Font.TextStyle) {
        _side = ScaledMetric(wrappedValue: side, relativeTo: style)
    }

    func body(content: Content) -> some View {
        content.frame(width: side, height: side)
    }
}

extension View {
    /// Use instead of `.font(.system(size:weight:))` on icons.
    func symbolFont(_ size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> some View {
        modifier(ScaledSymbolFont(size: size, weight: weight, relativeTo: style))
    }

    /// Use instead of `.frame(width: n, height: n)` when text sits inside.
    func scaledSquare(_ side: CGFloat, relativeTo style: Font.TextStyle = .body) -> some View {
        modifier(ScaledSquare(side: side, relativeTo: style))
    }
}
