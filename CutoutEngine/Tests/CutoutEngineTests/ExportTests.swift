import CoreGraphics
import Foundation
import Testing
@testable import CutoutEngine

@Suite("PNG export and image loading")
struct ExportTests {
    static let card = CardGeometry(rect: CGRect(x: 20.5, y: 30.5, width: 200, height: 100), cornerRadius: 28)

    static func cutout(_ space: CGColorSpace) throws -> RGBAImage {
        let shot = Synthetic.screenshot(wallpaper: .gradient((200, 30, 30), (30, 30, 200)), card: card, colorSpace: space)
        return try Cutout.make(from: shot, geometry: card)
    }

    @Test func pngRoundTripKeepsAlphaAndColourExactly() throws {
        let cut = try Self.cutout(CGColorSpace(name: CGColorSpace.sRGB)!)
        let data = try PNGExport.data(for: cut)
        let back = try RGBAImage(cgImage: ImageLoader.load(data: data))
        #expect(back.width == cut.width && back.height == cut.height)
        for y in 0..<cut.height {
            for x in 0..<cut.width {
                #expect(back.alpha(x, y) == cut.alpha(x, y))
                if cut.alpha(x, y) > 0 {
                    #expect(colorDistance(back.rgb(x, y), cut.rgb(x, y)) == 0)
                }
            }
        }
    }

    @Test func displayP3ProfileIsEmbedded() throws {
        let cut = try Self.cutout(CGColorSpace(name: CGColorSpace.displayP3)!)
        let back = try ImageLoader.load(data: PNGExport.data(for: cut))
        #expect(back.colorSpace?.name == CGColorSpace.displayP3)
    }

    @Test func sRGBOptionConvertsAndKeepsAlpha() throws {
        let cut = try Self.cutout(CGColorSpace(name: CGColorSpace.displayP3)!)
        let back = try RGBAImage(cgImage: ImageLoader.load(data: PNGExport.data(for: cut, color: .sRGB)))
        #expect(back.colorSpace.name == CGColorSpace.sRGB)
        for y in 0..<cut.height {
            for x in 0..<cut.width {
                #expect(back.alpha(x, y) == cut.alpha(x, y))
            }
        }
    }

    @Test func pngSignature() throws {
        let data = try PNGExport.data(for: Self.cutout(CGColorSpace(name: CGColorSpace.sRGB)!))
        #expect(Array(data.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    }

    @Test func linearSourcesAreWorkedOnInAGammaSpace() {
        #expect(RGBAImage.workingSpace(for: CGColorSpace(name: CGColorSpace.linearSRGB)).name == CGColorSpace.sRGB)
        #expect(RGBAImage.workingSpace(for: CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)).name == CGColorSpace.displayP3)
        #expect(RGBAImage.workingSpace(for: CGColorSpace(name: CGColorSpace.displayP3)).name == CGColorSpace.displayP3)
        #expect(RGBAImage.workingSpace(for: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)).name == CGColorSpace.sRGB)
    }

    @Test func garbageDataIsRejected() {
        #expect(throws: CutoutError.unsupportedImage) {
            try ImageLoader.load(data: Data("not an image".utf8))
        }
    }
}
