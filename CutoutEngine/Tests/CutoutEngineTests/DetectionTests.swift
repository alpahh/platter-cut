import CoreGraphics
import Testing
@testable import CutoutEngine

enum Canvas {
    static func make(width: Int, height: Int, draw: (CGContext) -> Void) -> RGBAImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        pixels.withUnsafeMutableBytes { raw in
            let ctx = CGContext(
                data: raw.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            draw(ctx)
        }
        return RGBAImage(width: width, height: height, colorSpace: space, pixels: pixels)
    }

    static func scaled(_ image: RGBAImage, to width: Int) throws -> CGImage {
        let source = try image.makeCGImage()
        let height = Int((Double(image.height) * Double(width) / Double(image.width)).rounded())
        let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.interpolationQuality = .high
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()!
    }

    static func gray(_ v: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(gray: v / 255, alpha: a) }
    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1) }

    static func fill(_ ctx: CGContext, _ g: CardGeometry, _ color: CGColor) {
        ctx.setFillColor(color)
        ctx.addPath(MaskRenderer.path(for: g))
        ctx.fillPath()
    }

    static func wallpaper(_ ctx: CGContext, width: Int, height: Int) {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let colors = [rgb(70, 110, 170), rgb(150, 110, 60), rgb(20, 25, 35)] as CFArray
        let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.55, 1])!
        ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: height), options: [])
        ctx.setFillColor(rgb(200, 210, 225))
        ctx.fill(CGRect(x: 0, y: 1450, width: width, height: 4))
    }

    static func lockScreen(card: CGRect, notifications: [CGRect] = [], cover: Bool = false) -> RGBAImage {
        make(width: 1206, height: 2622) { ctx in
            wallpaper(ctx, width: 1206, height: 2622)
            let g = CardGeometry(rect: card, cornerRadius: 72)
            fill(ctx, g, gray(235))
            fill(ctx, GlassStyle.inset(g, by: 2), gray(70))
            if cover, let art = CardLayout.preset(kind: .lockScreenPlayer, card: card, imageWidth: 1206, miniCover: true).artwork {
                fill(ctx, art, rgb(20, 20, 30))
            }
            ctx.setFillColor(gray(255))
            ctx.fill(CGRect(x: card.minX + 240, y: card.minY + 60, width: 600, height: 40))
            ctx.fill(CGRect(x: card.minX + 60, y: card.minY + 230, width: 1000, height: 14))
            for n in notifications {
                let ng = CardGeometry(rect: n, cornerRadius: 69)
                fill(ctx, ng, gray(225))
                fill(ctx, GlassStyle.inset(ng, by: 2), gray(75))
                ctx.setFillColor(gray(255))
                ctx.fill(CGRect(x: n.minX + 160, y: n.minY + 50, width: 500, height: 30))
                ctx.setFillColor(gray(190))
                ctx.fill(CGRect(x: n.minX + 160, y: n.minY + 110, width: 700, height: 26))
            }
        }
    }

    static func notificationStack(from top: CGFloat, count: Int, height: CGFloat = 216, gap: CGFloat = 24, margin: CGFloat = 42) -> [CGRect] {
        (0..<count).map { i in
            CGRect(x: margin, y: top + CGFloat(i) * (height + gap), width: 1206 - 2 * margin, height: height)
        }
    }

    static func shareStory(card: CGRect) -> RGBAImage {
        make(width: 1206, height: 2144) { ctx in
            ctx.setFillColor(rgb(25, 32, 70))
            ctx.fill(CGRect(x: 0, y: 0, width: 1206, height: 2144))
            let layout = CardLayout.preset(kind: .shareCard, card: card, imageWidth: 1206)
            fill(ctx, layout.card, gray(254))
            if let art = layout.artwork { fill(ctx, art, rgb(20, 20, 120)) }
            ctx.setFillColor(gray(30))
            for row in 0..<3 {
                ctx.fill(CGRect(x: card.minX + 55, y: card.minY + 800 + CGFloat(row) * 40, width: 420, height: 12))
            }
        }
    }
}

@Suite("Detection")
struct DetectionTests {
    static func close(_ a: CGRect, _ b: CGRect, tolerance: CGFloat) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.maxX - b.maxX) <= tolerance && abs(a.maxY - b.maxY) <= tolerance
    }

    @Test(arguments: [1645.0, 1200.0, 1900.0])
    func findsLockScreenPlayer(top: Double) throws {
        let expected = CGRect(x: 42, y: top, width: 1122, height: 594)
        let layout = try #require(Detector.detect(Canvas.lockScreen(card: expected)))
        #expect(layout.kind == .lockScreenPlayer)
        #expect(Self.close(layout.card.rect, expected, tolerance: 1), "\(layout.card.rect)")
        #expect(layout.card.cornerStyle == .continuous)
        #expect(layout.card.cornerRadius == 72)
    }

    struct NotificationCase: Sendable, CustomTestStringConvertible {
        var name: String
        var player: CGRect
        var notifications: [CGRect]
        var testDescription: String { name }
    }

    static let notificationCases: [NotificationCase] = [
        NotificationCase(
            name: "stack below",
            player: CGRect(x: 42, y: 900, width: 1122, height: 594),
            notifications: Canvas.notificationStack(from: 900 + 594 + 24, count: 4)
        ),
        NotificationCase(
            name: "stack above",
            player: CGRect(x: 42, y: 1900, width: 1122, height: 594),
            notifications: Canvas.notificationStack(from: 1900 - 24 - 3 * 216 - 2 * 24, count: 3)
        ),
        NotificationCase(
            name: "above and below",
            player: CGRect(x: 42, y: 1200, width: 1122, height: 594),
            notifications: Canvas.notificationStack(from: 1200 - 24 - 2 * 216 - 24, count: 2)
                + Canvas.notificationStack(from: 1200 + 594 + 24, count: 2)
        ),
        NotificationCase(
            name: "tight gap",
            player: CGRect(x: 42, y: 1200, width: 1122, height: 594),
            notifications: Canvas.notificationStack(from: 1200 - 12 - 2 * 216 - 12, count: 2, gap: 12)
                + Canvas.notificationStack(from: 1200 + 594 + 12, count: 2, gap: 12)
        ),
        NotificationCase(
            name: "compact player with stack",
            player: CGRect(x: 42, y: 1300, width: 1122, height: 435),
            notifications: Canvas.notificationStack(from: 1300 + 435 + 24, count: 3)
        ),
        NotificationCase(
            name: "narrower notifications",
            player: CGRect(x: 42, y: 1200, width: 1122, height: 594),
            notifications: Canvas.notificationStack(from: 1200 + 594 + 24, count: 3, margin: 54)
        ),
    ]

    @Test(arguments: notificationCases)
    func playerIsFoundAmongNotifications(_ c: NotificationCase) throws {
        let image = Canvas.lockScreen(card: c.player, notifications: c.notifications)
        let layout = try #require(Detector.detect(image), "\(c.name): nothing found")
        #expect(layout.kind == .lockScreenPlayer)
        #expect(Self.close(layout.card.rect, c.player, tolerance: 1), "\(c.name): got \(layout.card.rect)")
    }

    @Test func compactPlayerHasNoMiniCover() throws {
        let expected = CGRect(x: 42, y: 1803, width: 1122, height: 435)
        let layout = try #require(Detector.detect(Canvas.lockScreen(card: expected)))
        #expect(layout.kind == .lockScreenPlayer)
        #expect(Self.close(layout.card.rect, expected, tolerance: 1), "\(layout.card.rect)")
        #expect(layout.artwork == nil)
    }

    @Test(arguments: [594.0, 495.0])
    func miniCoverIsSeenWhenItIsThere(height: Double) throws {
        let card = CGRect(x: 42, y: 1300, width: 1122, height: height)
        let with = try #require(Detector.detect(Canvas.lockScreen(card: card, cover: true)))
        #expect(with.artwork != nil)
        let without = try #require(Detector.detect(Canvas.lockScreen(card: card, cover: false)))
        #expect(without.artwork == nil)
    }

    @Test func miniCoverCanBeForced() {
        let compact = CGRect(x: 42, y: 0, width: 1122, height: 435)
        #expect(CardLayout.preset(kind: .lockScreenPlayer, card: compact, imageWidth: 1206).artwork == nil)
        #expect(CardLayout.preset(kind: .lockScreenPlayer, card: compact, imageWidth: 1206, miniCover: true).artwork != nil)
        let full = CGRect(x: 42, y: 0, width: 1122, height: 594)
        #expect(CardLayout.preset(kind: .lockScreenPlayer, card: full, imageWidth: 1206, miniCover: false).artwork == nil)
    }

    @Test func findsShareCard() throws {
        let expected = CGRect(x: 199, y: 521, width: 808, height: 1101)
        let layout = try #require(Detector.detect(Canvas.shareStory(card: expected)))
        #expect(layout.kind == .shareCard)
        #expect(Self.close(layout.card.rect, expected, tolerance: 2), "\(layout.card.rect)")
        let art = try #require(layout.artwork)
        #expect(art.rect.width > 690 && art.rect.width < 720)
    }

    @Test func findsNothingOnABareWallpaper() {
        let image = Canvas.make(width: 1206, height: 2622) { Canvas.wallpaper($0, width: 1206, height: 2622) }
        #expect(Detector.detect(image) == nil)
    }

    @Test func forcedKindStillWorks() throws {
        let expected = CGRect(x: 42, y: 1645, width: 1122, height: 594)
        let image = Canvas.lockScreen(card: expected)
        #expect(Detector.detect(image, kind: .shareCard) == nil)
        #expect(Detector.detect(image, kind: .lockScreenPlayer) != nil)
    }

    @Test func scaleComesFromScreenWidth() {
        #expect(CardLayout.pixelsPerPoint(forImageWidth: 1206) == 3)
        #expect(CardLayout.pixelsPerPoint(forImageWidth: 1179) == 3)
        #expect(CardLayout.pixelsPerPoint(forImageWidth: 750) == 2)
        #expect(abs(CardLayout.pixelsPerPoint(forImageWidth: 603) - 1.5) < 0.001)
    }

    @Test func findsAPlayerInAShrunkScreenshot() throws {
        let full = Canvas.lockScreen(card: CGRect(x: 42, y: 1200, width: 1122, height: 594), notifications: Canvas.notificationStack(from: 1200 + 594 + 24, count: 2))
        let small = try RGBAImage(cgImage: Canvas.scaled(full, to: 603))
        let layout = try #require(Detector.detect(small))
        #expect(Self.close(layout.card.rect, CGRect(x: 21, y: 600, width: 561, height: 297), tolerance: 2), "\(layout.card.rect)")
    }

    @Test func presetScalesWithDevice() {
        let three = CardLayout.preset(kind: .lockScreenPlayer, card: CGRect(x: 42, y: 0, width: 1122, height: 594), imageWidth: 1206)
        let two = CardLayout.preset(kind: .lockScreenPlayer, card: CGRect(x: 28, y: 0, width: 692, height: 396), imageWidth: 750)
        #expect(three.artwork?.rect == CGRect(x: 84, y: 42, width: 171, height: 171))
        #expect(two.artwork?.rect == CGRect(x: 56, y: 28, width: 114, height: 114))
        #expect(two.card.cornerRadius == 48)
    }
}
