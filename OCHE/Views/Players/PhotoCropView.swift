import SwiftUI
import UIKit

/// Where a photo sits inside the square crop. Everything is measured in
/// "crop sides" (1 = the width of the crop), so it does not depend on how
/// large the crop is on screen.
enum CropMath {
    static let zoomRange: ClosedRange<CGFloat> = 1...5

    /// The photo's size at this zoom. At zoom 1 its short edge exactly fills
    /// the crop.
    static func size(of image: CGSize, zoom: CGFloat) -> CGSize {
        let short = max(min(image.width, image.height), 1)
        return CGSize(width: image.width / short * zoom, height: image.height / short * zoom)
    }

    /// Keeps the offset from the centre small enough that the photo still
    /// covers the whole crop.
    static func clamp(_ offset: CGSize, image: CGSize, zoom: CGFloat) -> CGSize {
        let size = size(of: image, zoom: zoom)
        let maxX = max(0, (size.width - 1) / 2)
        let maxY = max(0, (size.height - 1) / 2)
        return CGSize(
            width: min(max(offset.width, -maxX), maxX),
            height: min(max(offset.height, -maxY), maxY)
        )
    }

    /// Where to draw the photo so that a `side` x `side` canvas shows the crop.
    static func drawRect(image: CGSize, zoom: CGFloat, offset: CGSize, side: CGFloat) -> CGRect {
        let size = size(of: image, zoom: zoom)
        return CGRect(
            x: ((1 - size.width) / 2 + offset.width) * side,
            y: ((1 - size.height) / 2 + offset.height) * side,
            width: size.width * side,
            height: size.height * side
        )
    }
}

/// Lets the player drag and zoom a picked photo inside a circle before it
/// becomes their profile picture.
struct PhotoCropView: View {
    let image: UIImage
    let onCancel: () -> Void
    let onDone: (Data) -> Void

    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    /// Zoom and offset when the running gesture started.
    @State private var zoomStart: CGFloat? = nil
    @State private var offsetStart: CGSize? = nil

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Button("Cancel", action: onCancel)
                        .font(OcheFont.bodyBold(16))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(minHeight: 44)
                    Spacer()
                    Text("Move and Zoom")
                        .font(OcheFont.heading(20))
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Done") {
                        if let data = render() { onDone(data) }
                    }
                    .font(OcheFont.heading(18))
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
                }
                .padding(.horizontal, 20)

                GeometryReader { geo in
                    cropArea(side: max(1, min(geo.size.width, geo.size.height) - 32))
                        .frame(width: geo.size.width, height: geo.size.height)
                }

                Text("Drag to move. Pinch or use the slider to zoom.")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)

                HStack(spacing: 12) {
                    Image(systemName: "minus.magnifyingglass")
                    Slider(value: zoomBinding, in: CropMath.zoomRange)
                        .tint(Theme.accent)
                        .accessibilityLabel("Zoom")
                    Image(systemName: "plus.magnifyingglass")
                }
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .padding(.top, 8)
        }
        .preferredColorScheme(.dark)
    }

    private func cropArea(side: CGFloat) -> some View {
        let size = CropMath.size(of: image.size, zoom: zoom)
        return ZStack {
            Image(uiImage: image)
                .resizable()
                .frame(width: size.width * side, height: size.height * side)
                .offset(x: offset.width * side, y: offset.height * side)

            // Everything outside the circle is dimmed.
            Color.black.opacity(0.65)
                .mask {
                    ZStack {
                        Rectangle()
                        Circle()
                            .frame(width: side, height: side)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
                .allowsHitTesting(false)

            Circle()
                .strokeBorder(Theme.accent, lineWidth: 2)
                .frame(width: side, height: side)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { value in
                    let start = offsetStart ?? offset
                    offsetStart = start
                    let moved = CGSize(
                        width: start.width + value.translation.width / side,
                        height: start.height + value.translation.height / side
                    )
                    offset = CropMath.clamp(moved, image: image.size, zoom: zoom)
                }
                .onEnded { _ in offsetStart = nil }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    let start = zoomStart ?? zoom
                    zoomStart = start
                    setZoom(start * value.magnification)
                }
                .onEnded { _ in zoomStart = nil }
        )
        .accessibilityElement()
        .accessibilityLabel("Photo preview")
    }

    private var zoomBinding: Binding<CGFloat> {
        Binding(get: { zoom }, set: { setZoom($0) })
    }

    private func setZoom(_ value: CGFloat) {
        zoom = min(max(value, CropMath.zoomRange.lowerBound), CropMath.zoomRange.upperBound)
        offset = CropMath.clamp(offset, image: image.size, zoom: zoom)
    }

    /// The part inside the crop as a 320 px square: sharp enough for every
    /// avatar and small enough to store with the profile.
    private func render() -> Data? {
        let side: CGFloat = 320
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
            .jpegData(withCompressionQuality: 0.85) { _ in
                image.draw(in: CropMath.drawRect(image: image.size, zoom: zoom, offset: offset, side: side))
            }
    }
}
