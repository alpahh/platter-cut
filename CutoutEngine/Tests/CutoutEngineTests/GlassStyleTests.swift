import CoreGraphics
import Testing
@testable import CutoutEngine

@Suite("Glass style")
struct GlassStyleTests {
    static let card = CGRect(x: 40, y: 40, width: 600, height: 300)
    static let art = CGRect(x: 70, y: 70, width: 100, height: 100)
    static let white = CGRect(x: 250, y: 90, width: 300, height: 30)
    static let half = CGRect(x: 250, y: 200, width: 300, height: 30)

    static func playerLayout() -> CardLayout {
        CardLayout(
            kind: .lockScreenPlayer,
            card: CardGeometry(rect: card, cornerRadius: 40),
            artwork: CardGeometry(rect: art, cornerRadius: 12)
        )
    }

    static func source() -> RGBAImage {
        Canvas.make(width: 680, height: 380) { ctx in
            ctx.setFillColor(Canvas.rgb(30, 160, 60))
            ctx.fill(CGRect(x: 0, y: 0, width: 680, height: 380))
            Canvas.fill(ctx, CardGeometry(rect: card, cornerRadius: 40), Canvas.gray(60))
            Canvas.fill(ctx, CardGeometry(rect: art, cornerRadius: 12), Canvas.rgb(220, 30, 40))
            ctx.setFillColor(Canvas.gray(255))
            ctx.fill(white)
            ctx.setFillColor(Canvas.gray(157.5))
            ctx.fill(half)
        }
    }

    static func exact() -> GlassStyle.Options {
        var o = GlassStyle.Options()
        o.glyphGain = 1
        o.glyphFloor = 0
        return o
    }

    static func at(_ img: RGBAImage, _ p: CGPoint) -> (rgb: Synthetic.RGB, a: UInt8) {
        let x = Int(p.x - card.minX), y = Int(p.y - card.minY)
        return (img.rgb(x, y), img.alpha(x, y))
    }

    @Test func outputCoversTheCard() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        #expect(glass.width == 600 && glass.height == 300)
    }

    @Test func plainBodyIsTheTint() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        let p = Self.at(glass, CGPoint(x: 400, y: 290))
        #expect(abs(Int(p.a) - 117) <= 2)
        #expect(colorDistance(p.rgb, (15, 17, 26)) <= 2)
    }

    @Test func whiteTextBecomesOpaqueWhite() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        let p = Self.at(glass, CGPoint(x: Self.white.midX, y: Self.white.midY))
        #expect(p.a >= 250)
        #expect(colorDistance(p.rgb, (255, 255, 255)) <= 3)
    }

    @Test func greyTextBecomesHalfWhite() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        let p = Self.at(glass, CGPoint(x: Self.half.midX, y: Self.half.midY))
        let expected = (0.5 + 117.0 / 255 * 0.5) * 255
        #expect(abs(Double(p.a) - expected) <= 8, "alpha \(p.a), expected about \(expected)")
    }

    @Test func artworkStaysSolid() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        let source = Self.source()
        let p = Self.at(glass, CGPoint(x: Self.art.midX, y: Self.art.midY))
        #expect(p.a == 255)
        #expect(colorDistance(p.rgb, source.rgb(Int(Self.art.midX), Int(Self.art.midY))) <= 1)
    }

    @Test func noRimByDefault() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        #expect(glass.alpha(0, 0) == 0)
        for y in 0..<4 {
            #expect(abs(Int(glass.alpha(300, y)) - 117) <= 2, "row \(y): \(glass.alpha(300, y))")
            #expect(colorDistance(glass.rgb(300, y), (15, 17, 26)) <= 3)
        }
    }

    @Test func rimCanBeTurnedOn() throws {
        var o = Self.exact()
        o.rimOpacity = 0.38
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: o)
        #expect(glass.alpha(0, 0) == 0)
        #expect(glass.alpha(300, 0) > 140)
        #expect(glass.alpha(300, 1) > 117)
    }

    @Test func noWallpaperGreenLeaks() throws {
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: Self.exact())
        for y in 0..<glass.height {
            for x in 0..<glass.width where glass.alpha(x, y) > 0 {
                let c = glass.rgb(x, y)
                #expect(Int(c.g) - Int(c.r) < 20, "green at \(x),\(y)")
            }
        }
    }

    @Test func darkTextOnAWhiteShareCardTurnsWhite() throws {
        let rect = CGRect(x: 199, y: 521, width: 808, height: 1101)
        let image = Canvas.shareStory(card: rect)
        let layout = CardLayout.preset(kind: .shareCard, card: rect, imageWidth: image.width)
        let glass = try GlassStyle.render(source: image, layout: layout)
        let text = (x: 55 + 200, y: 800 + 6)
        #expect((222...242).contains(glass.alpha(text.x, text.y)), "alpha \(glass.alpha(text.x, text.y))")
        let c = glass.rgb(text.x, text.y)
        #expect(min(c.r, c.g, c.b) >= 228 && Int(max(c.r, c.g, c.b)) - Int(min(c.r, c.g, c.b)) <= 4)
        #expect(abs(Int(glass.alpha(700, 1000)) - 117) <= 3)
    }

    @Test func tintCanChange() throws {
        var o = Self.exact()
        o.tintOpacity = 0.8
        let glass = try GlassStyle.render(source: Self.source(), layout: Self.playerLayout(), options: o)
        #expect(abs(Int(Self.at(glass, CGPoint(x: 400, y: 290)).a) - 204) <= 2)
    }
}
