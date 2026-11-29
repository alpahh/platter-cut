import CoreGraphics
import Foundation
import Testing
@testable import CutoutEngine

struct FixtureSpec: Codable, CustomTestStringConvertible {
    var screenshot: String
    var expected: String?
    var type: String?
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var radius: Double
    var cornerStyle: CornerStyle?
    var iOS: String?
    var device: String?
    var minIoU: Double?

    var testDescription: String { screenshot }

    var geometry: CardGeometry {
        CardGeometry(rect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius, cornerStyle: cornerStyle ?? .continuous)
    }

    static var directory: URL? { Bundle.module.url(forResource: "Fixtures", withExtension: nil) }

    static func all() -> [FixtureSpec] {
        guard let dir = directory,
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else { return [] }
        return files.filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }.compactMap {
            try? JSONDecoder().decode(FixtureSpec.self, from: Data(contentsOf: $0))
        }
    }
}

@Suite("Real screenshot fixtures")
struct FixtureTests {
    @Test(arguments: FixtureSpec.all())
    func cutoutMatchesHandCut(spec: FixtureSpec) throws {
        let dir = try #require(FixtureSpec.directory)
        let shot = try RGBAImage(cgImage: ImageLoader.load(contentsOf: dir.appending(path: spec.screenshot)))
        let cut = try Cutout.make(from: shot, geometry: spec.geometry)
        #expect(cut.width > 0 && cut.height > 0)

        guard let expectedName = spec.expected else { return }
        let expected = try RGBAImage(cgImage: ImageLoader.load(contentsOf: dir.appending(path: expectedName)))
        let w = min(cut.width, expected.width), h = min(cut.height, expected.height)
        var inter = 0, union = 0
        for yy in 0..<h {
            for xx in 0..<w {
                let a = cut.alpha(xx, yy) >= 128, b = expected.alpha(xx, yy) >= 128
                if a && b { inter += 1 }
                if a || b { union += 1 }
            }
        }
        let iou = union == 0 ? 1 : Double(inter) / Double(union)
        #expect(iou >= (spec.minIoU ?? 0.99), "alpha IoU \(iou) for \(spec.screenshot)")
    }
}
