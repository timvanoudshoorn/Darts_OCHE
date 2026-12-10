import XCTest
@testable import OCHE

/// The photo crop must always be fully covered and show what was framed.
final class CropMathTests: XCTestCase {
    private let landscape = CGSize(width: 400, height: 200)

    func testShortEdgeFillsTheCropAtZoomOne() {
        XCTAssertEqual(CropMath.size(of: landscape, zoom: 1), CGSize(width: 2, height: 1))
    }

    func testOffsetStopsAtTheEdgeOfThePhoto() {
        let clamped = CropMath.clamp(CGSize(width: 3, height: 3), image: landscape, zoom: 1)
        XCTAssertEqual(clamped, CGSize(width: 0.5, height: 0))
    }

    func testCentredCropDrawsTheMiddleOfThePhoto() {
        let rect = CropMath.drawRect(image: landscape, zoom: 1, offset: .zero, side: 320)
        XCTAssertEqual(rect, CGRect(x: -160, y: 0, width: 640, height: 320))
    }
}
