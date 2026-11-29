import CoreGraphics
import Foundation
import Testing
@testable import CutoutEngine

enum LocalFixtures {
    static var directory: URL? {
        guard let base = Bundle.module.url(forResource: "Fixtures", withExtension: nil) else { return nil }
        let dir = base.appending(path: "local")
        return FileManager.default.fileExists(atPath: dir.appending(path: "IMG_8437.png").path) ? dir : nil
    }

    static var available: Bool { directory != nil }

    static func withRim(_ kind: CardKind) -> GlassStyle.Options {
        var o = GlassStyle.Options.recommended(for: kind)
        o.rimOpacity = 0.38
        return o
    }

    static func has(_ name: String) -> Bool {
        guard let dir = directory else { return false }
        return FileManager.default.fileExists(atPath: dir.appending(path: name).path)
    }

    static func image(_ name: String) throws -> RGBAImage {
        let dir = try #require(directory)
        return try RGBAImage(cgImage: ImageLoader.load(contentsOf: dir.appending(path: name)))
    }

    static func compare(_ ours: RGBAImage, _ reference: RGBAImage, dx: Int, dy: Int) -> (mae: Double, glyphMAE: Double, iou: Double) {
        var sum = 0.0, n = 0, glyph = 0.0, glyphN = 0, inter = 0, union = 0
        for y in 0..<ours.height {
            for x in 0..<ours.width {
                let rx = x + dx, ry = y + dy
                guard rx >= 0, ry >= 0, rx < reference.width, ry < reference.height else { continue }
                let a = Int(ours.alpha(x, y)), b = Int(reference.alpha(rx, ry))
                sum += Double(abs(a - b))
                n += 1
                if b > 125 && b < 250 { glyph += Double(abs(a - b)); glyphN += 1 }
                if a >= 128 && b >= 128 { inter += 1 }
                if a >= 128 || b >= 128 { union += 1 }
            }
        }
        return (sum / Double(max(1, n)), glyph / Double(max(1, glyphN)), Double(inter) / Double(max(1, union)))
    }
}

@Suite("Your real screenshots", .enabled(if: LocalFixtures.available, "put the screenshots in Fixtures/local"))
struct RealScreenshotTests {
    @Test func detectsThePlayer() throws {
        let layout = try #require(Detector.detect(LocalFixtures.image("IMG_8437.png")))
        #expect(layout.kind == .lockScreenPlayer)
        #expect(DetectionTests.close(layout.card.rect, CGRect(x: 42, y: 1645, width: 1122, height: 594), tolerance: 1))
    }

    @Test(.enabled(if: LocalFixtures.has("IMG_8574.png")))
    func detectsTheCompactPlayerUnderABigCover() throws {
        let shot = try LocalFixtures.image("IMG_8574.png")
        let layout = try #require(Detector.detect(shot))
        #expect(layout.kind == .lockScreenPlayer)
        #expect(DetectionTests.close(layout.card.rect, CGRect(x: 42, y: 1803, width: 1122, height: 435), tolerance: 1))
        #expect(layout.artwork == nil)
        let glass = try GlassStyle.render(source: shot, layout: layout)
        #expect(abs(Int(glass.alpha(127, 127)) - 117) <= 6, "empty mini-cover spot should be plain glass")
    }

    @Test(.enabled(if: LocalFixtures.has("notification.jpeg")))
    func detectsThePlayerAboveANotificationInAShrunkScreenshot() throws {
        let layout = try #require(Detector.detect(LocalFixtures.image("notification.jpeg")))
        #expect(layout.kind == .lockScreenPlayer)
        #expect(DetectionTests.close(layout.card.rect, CGRect(x: 10, y: 353, width: 261, height: 118), tolerance: 2), "\(layout.card.rect)")
        #expect(layout.artwork != nil)
    }

    struct Expected: Sendable, CustomTestStringConvertible {
        var file: String
        var rect: CGRect
        var cover: Bool
        var testDescription: String { file }
    }

    static let moreScreenshots: [Expected] = [
        Expected(file: "full-player.png", rect: CGRect(x: 42, y: 1737, width: 1122, height: 501), cover: true),
        Expected(file: "big-cover.png", rect: CGRect(x: 42, y: 1803, width: 1122, height: 435), cover: false),
        Expected(file: "full-player-notification.png", rect: CGRect(x: 42, y: 1515, width: 1122, height: 501), cover: true),
        Expected(file: "big-cover-overlap.png", rect: CGRect(x: 42, y: 1581, width: 1122, height: 435), cover: false),
        Expected(file: "big-cover-small.jpeg", rect: CGRect(x: 10, y: 420, width: 261, height: 103), cover: false),
    ]

    @Test(arguments: moreScreenshots)
    func detectsMoreScreenshots(_ e: Expected) throws {
        guard LocalFixtures.has(e.file) else { return }
        let layout = try #require(Detector.detect(LocalFixtures.image(e.file)))
        #expect(layout.kind == .lockScreenPlayer)
        #expect(DetectionTests.close(layout.card.rect, e.rect, tolerance: 1), "\(e.file): \(layout.card.rect)")
        #expect((layout.artwork != nil) == e.cover)
    }

    @Test func detectsTheShareCard() throws {
        let layout = try #require(Detector.detect(LocalFixtures.image("share-story.jpeg")))
        #expect(layout.kind == .shareCard)
        #expect(DetectionTests.close(layout.card.rect, CGRect(x: 198, y: 521, width: 810, height: 1102), tolerance: 2))
    }

    @Test func exactCutoutMatchesTheHandCut() throws {
        let shot = try LocalFixtures.image("IMG_8437.png")
        let layout = try #require(Detector.detect(shot))
        let cut = try Cutout.make(from: shot, geometry: layout.card)
        let result = LocalFixtures.compare(cut, try LocalFixtures.image("IMG_8571.png"), dx: 0, dy: 1)
        #expect(result.iou >= 0.99, "IoU \(result.iou)")
    }

    @Test func playerGlassMatchesTheHandMadeOne() throws {
        let shot = try LocalFixtures.image("IMG_8437.png")
        let glass = try GlassStyle.render(source: shot, layout: try #require(Detector.detect(shot)), options: LocalFixtures.withRim(.lockScreenPlayer))
        let result = LocalFixtures.compare(glass, try LocalFixtures.image("IMG_8570.png"), dx: 0, dy: 1)
        #expect(result.mae < 2, "alpha MAE \(result.mae)")
        #expect(result.glyphMAE < 8, "text alpha MAE \(result.glyphMAE)")
    }

    @Test func shareGlassMatchesTheHandMadeOne() throws {
        let shot = try LocalFixtures.image("share-story.jpeg")
        let glass = try GlassStyle.render(source: shot, layout: try #require(Detector.detect(shot)), options: LocalFixtures.withRim(.shareCard))
        let result = LocalFixtures.compare(glass, try LocalFixtures.image("IMG_8443.png"), dx: 1, dy: 0)
        #expect(result.mae < 2, "alpha MAE \(result.mae)")
        #expect(result.glyphMAE < 18, "text alpha MAE \(result.glyphMAE)")
    }
}
