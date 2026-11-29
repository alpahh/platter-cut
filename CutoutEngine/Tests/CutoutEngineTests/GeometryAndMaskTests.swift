import Foundation
import CoreGraphics
import Testing
@testable import CutoutEngine

@Suite("CardGeometry")
struct CardGeometryTests {
    @Test func radiusIsClampedToHalfTheShortSide() {
        let g = CardGeometry(rect: CGRect(x: 0, y: 0, width: 100, height: 40), cornerRadius: 80)
        #expect(g.effectiveCornerRadius == 20)
        #expect(CardGeometry(rect: g.rect, cornerRadius: -5).effectiveCornerRadius == 0)
    }

    @Test func pixelBoundsRoundOutward() {
        let g = CardGeometry(rect: CGRect(x: 10.4, y: 20.6, width: 50.2, height: 30), cornerRadius: 8)
        #expect(g.pixelBounds(inImageOfWidth: 200, height: 200) == CGRect(x: 10, y: 20, width: 51, height: 31))
    }

    @Test func pixelBoundsClipToImage() {
        let g = CardGeometry(rect: CGRect(x: -20, y: 150, width: 100, height: 100), cornerRadius: 8)
        #expect(g.pixelBounds(inImageOfWidth: 200, height: 200) == CGRect(x: 0, y: 150, width: 80, height: 50))
    }

    @Test func pixelBoundsNilWhenOutsideOrEmpty() {
        #expect(CardGeometry(rect: CGRect(x: 300, y: 0, width: 10, height: 10), cornerRadius: 0)
            .pixelBounds(inImageOfWidth: 200, height: 200) == nil)
        #expect(CardGeometry(rect: CGRect(x: 0, y: 0, width: 0, height: 10), cornerRadius: 0)
            .pixelBounds(inImageOfWidth: 200, height: 200) == nil)
    }

    @Test(arguments: [
        CGRect(x: CGFloat.nan, y: 0, width: 10, height: 10),
        CGRect(x: 0, y: 0, width: CGFloat.infinity, height: 10),
        CGRect(x: -CGFloat.infinity, y: -CGFloat.infinity, width: CGFloat.infinity, height: CGFloat.infinity),
    ])
    func nonFiniteFramesAreRejected(rect: CGRect) {
        #expect(CardGeometry(rect: rect, cornerRadius: 4).pixelBounds(inImageOfWidth: 200, height: 200) == nil)
    }

    @Test func nonFiniteRadiusIsRejected() {
        #expect(CardGeometry(rect: CGRect(x: 0, y: 0, width: 10, height: 10), cornerRadius: CGFloat.nan)
            .pixelBounds(inImageOfWidth: 200, height: 200) == nil)
    }

    @Test func codableRoundTrip() throws {
        let g = CardGeometry(rect: CGRect(x: 1.5, y: 2, width: 300, height: 120), cornerRadius: 33.5, cornerStyle: .circular)
        let data = try JSONEncoder().encode(g)
        #expect(try JSONDecoder().decode(CardGeometry.self, from: data) == g)
    }
}

@Suite("MaskRenderer")
struct MaskRendererTests {
    @Test func squareCornersOnWholePixelsHaveNoPartialPixels() {
        let g = CardGeometry(rect: CGRect(x: 10, y: 5, width: 30, height: 20), cornerRadius: 0)
        let m = MaskRenderer.render(g, width: 50, height: 40)
        for y in 0..<40 {
            for x in 0..<50 {
                let inside = (10..<40).contains(x) && (5..<25).contains(y)
                #expect(m[x, y] == (inside ? 255 : 0), "pixel (\(x), \(y))")
            }
        }
    }

    @Test func halfPixelEdgeGivesHalfCoverage() {
        let g = CardGeometry(rect: CGRect(x: 10.5, y: 5, width: 30, height: 20), cornerRadius: 0)
        let m = MaskRenderer.render(g, width: 50, height: 40)
        #expect(abs(Int(m[10, 12]) - 128) <= 4)
        #expect(m[11, 12] == 255)
        #expect(m[9, 12] == 0)
    }

    @Test func topLeftOriginMeansRowZeroIsTop() {
        let g = CardGeometry(rect: CGRect(x: 0, y: 0, width: 20, height: 5), cornerRadius: 0)
        let m = MaskRenderer.render(g, width: 20, height: 20)
        #expect(m[10, 0] == 255)
        #expect(m[10, 19] == 0)
    }

    @Test(arguments: CornerStyle.allCases)
    func maskIsMirrorSymmetric(style: CornerStyle) {
        let g = CardGeometry(rect: CGRect(x: 10, y: 10, width: 180, height: 80), cornerRadius: 30, cornerStyle: style)
        let m = MaskRenderer.render(g, width: 200, height: 100)
        for y in 0..<100 {
            for x in 0..<100 {
                #expect(abs(Int(m[x, y]) - Int(m[199 - x, y])) <= 1)
                #expect(abs(Int(m[x, y]) - Int(m[x, 99 - y])) <= 1)
            }
        }
    }

    @Test func circularAreaMatchesFormula() {
        let r: CGFloat = 40
        let g = CardGeometry(rect: CGRect(x: 10, y: 10, width: 300, height: 150), cornerRadius: r, cornerStyle: .circular)
        let m = MaskRenderer.render(g, width: 320, height: 170)
        let area = Double(m.values.reduce(0) { $0 + Int($1) }) / 255
        let expected = 300.0 * 150.0 - (4 - Double.pi) * Double(r * r)
        #expect(abs(area - expected) / expected < 0.002)
    }

    @Test func continuousDiffersFromCircular() {
        let rect = CGRect(x: 10, y: 10, width: 300, height: 150)
        let c = MaskRenderer.render(CardGeometry(rect: rect, cornerRadius: 40, cornerStyle: .continuous), width: 320, height: 170)
        let o = MaskRenderer.render(CardGeometry(rect: rect, cornerRadius: 40, cornerStyle: .circular), width: 320, height: 170)
        let diff = zip(c.values, o.values).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) } / 255
        #expect(diff > 50, "continuous and circular corners should not render the same")
    }

    @Test func originOffsetMatchesShiftedGeometry() {
        let g = CardGeometry(rect: CGRect(x: 40.25, y: 30.5, width: 100, height: 60), cornerRadius: 22)
        let shifted = MaskRenderer.render(g, width: 80, height: 60, origin: CGPoint(x: 30, y: 20))
        var moved = g
        moved.rect = g.rect.offsetBy(dx: -30, dy: -20)
        let direct = MaskRenderer.render(moved, width: 80, height: 60)
        #expect(shifted == direct)
    }
}
