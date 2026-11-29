import CoreGraphics
import Testing
@testable import CutoutEngine

@Suite("Cutout and defringe")
struct CutoutTests {
    static let card = CardGeometry(rect: CGRect(x: 40.4, y: 50.7, width: 270.3, height: 140.6), cornerRadius: 34)

    static func band(_ img: RGBAImage) -> [(x: Int, y: Int, a: UInt8)] {
        var out: [(Int, Int, UInt8)] = []
        for y in 0..<img.height {
            for x in 0..<img.width {
                let a = img.alpha(x, y)
                if a > 0 && a < 255 { out.append((x, y, a)) }
            }
        }
        return out
    }

    @Test func outputCoversCardPixelBounds() throws {
        let shot = Synthetic.screenshot(wallpaper: .flat((0, 200, 0)), card: Self.card)
        let cut = try Cutout.make(from: shot, geometry: Self.card)
        let bounds = try #require(Self.card.pixelBounds(inImageOfWidth: shot.width, height: shot.height))
        #expect(cut.width == Int(bounds.width))
        #expect(cut.height == Int(bounds.height))
    }

    @Test func alphaEqualsMaskExactly() throws {
        let shot = Synthetic.screenshot(wallpaper: .noise(base: (90, 140, 200), amplitude: 60, seed: 7), card: Self.card)
        let cut = try Cutout.make(from: shot, geometry: Self.card)
        let bounds = try #require(Self.card.pixelBounds(inImageOfWidth: shot.width, height: shot.height))
        let mask = MaskRenderer.render(Self.card, width: cut.width, height: cut.height, origin: bounds.origin)
        for y in 0..<cut.height {
            for x in 0..<cut.width {
                #expect(cut.alpha(x, y) == mask[x, y])
            }
        }
    }

    @Test func interiorPixelsAreUntouched() throws {
        let shot = Synthetic.screenshot(wallpaper: .flat((255, 0, 255)), card: Self.card)
        let cut = try Cutout.make(from: shot, geometry: Self.card)
        let bounds = try #require(Self.card.pixelBounds(inImageOfWidth: shot.width, height: shot.height))
        for y in 0..<cut.height {
            for x in 0..<cut.width where cut.alpha(x, y) == 255 {
                let s = shot.rgb(x + Int(bounds.minX), y + Int(bounds.minY))
                #expect(colorDistance(cut.rgb(x, y), s) == 0)
            }
        }
    }

    @Test(arguments: [
        ("flat green", Synthetic.Wallpaper.flat((0, 220, 40))),
        ("flat white", Synthetic.Wallpaper.flat((255, 255, 255))),
        ("flat black", Synthetic.Wallpaper.flat((0, 0, 0))),
        ("gradient", Synthetic.Wallpaper.gradient((250, 40, 30), (20, 60, 250))),
    ])
    func edgeColourIsRimNotWallpaper(name: String, wallpaper: Synthetic.Wallpaper) throws {
        let shot = Synthetic.screenshot(wallpaper: wallpaper, card: Self.card)
        let clean = try Cutout.make(from: shot, geometry: Self.card)
        let naive = try Cutout.make(from: shot, geometry: Self.card, options: .init(defringe: false))

        let band = Self.band(clean)
        #expect(band.count > 100, "test card should have a real anti-aliased edge")
        var worstClean = 0, worstNaive = 0
        for p in band where p.a >= 32 {
            worstClean = max(worstClean, colorDistance(clean.rgb(p.x, p.y), Synthetic.rimColor))
            worstNaive = max(worstNaive, colorDistance(naive.rgb(p.x, p.y), Synthetic.rimColor))
        }
        #expect(worstClean <= 6, "\(name): worst edge error \(worstClean)")
        if case .flat(let c) = wallpaper, colorDistance(c, Synthetic.rimColor) > 100 {
            #expect(worstNaive > 40, "\(name): naive cutout should show fringe (\(worstNaive))")
        }
    }

    @Test func noisyWallpaperFringeIsMuchLowerThanNaive() throws {
        let shot = Synthetic.screenshot(wallpaper: .noise(base: (40, 200, 60), amplitude: 50, seed: 42), card: Self.card)
        let clean = try Cutout.make(from: shot, geometry: Self.card)
        let naive = try Cutout.make(from: shot, geometry: Self.card, options: .init(defringe: false))
        var sumClean = 0, sumNaive = 0, n = 0
        for p in Self.band(clean) where p.a >= 32 {
            sumClean += colorDistance(clean.rgb(p.x, p.y), Synthetic.rimColor)
            sumNaive += colorDistance(naive.rgb(p.x, p.y), Synthetic.rimColor)
            n += 1
        }
        let meanClean = Double(sumClean) / Double(n), meanNaive = Double(sumNaive) / Double(n)
        #expect(meanClean < 12, "mean edge error \(meanClean)")
        #expect(meanClean * 3 < meanNaive, "defringe \(meanClean) vs naive \(meanNaive)")
    }

    @Test func compositeShowsNoWallpaperHue() throws {
        let shot = Synthetic.screenshot(wallpaper: .flat((0, 255, 0)), card: Self.card)
        let cut = try Cutout.make(from: shot, geometry: Self.card)
        for bg in [0.0, 255.0] {
            for p in Self.band(cut) {
                let a = Double(p.a) / 255
                let c = cut.rgb(p.x, p.y)
                let r = Double(c.r) * a + bg * (1 - a)
                let g = Double(c.g) * a + bg * (1 - a)
                let b = Double(c.b) * a + bg * (1 - a)
                #expect(g - (r + b) / 2 < 6, "green cast at (\(p.x), \(p.y)) over \(bg)")
            }
        }
    }

    @Test func transparentSourceGetsNoHalo() throws {
        let g = CardGeometry(rect: CGRect(x: 50, y: 50, width: 200, height: 200), cornerRadius: 30, cornerStyle: .circular)
        var shot = Synthetic.screenshot(width: 300, height: 300, wallpaper: .flat((128, 128, 128)), card: g)
        let mask = MaskRenderer.render(g, width: 300, height: 300)
        for i in 0..<(300 * 300) where mask.values[i] == 0 {
            shot.pixels[i * 4] = 0; shot.pixels[i * 4 + 1] = 0; shot.pixels[i * 4 + 2] = 0; shot.pixels[i * 4 + 3] = 0
        }
        let cut = try Cutout.make(from: shot, geometry: g)
        for y in 0..<cut.height {
            for x in 0..<cut.width where cut.alpha(x, y) > 0 && cut.alpha(x, y) < 255 {
                let c = cut.rgb(x, y)
                #expect(Int(c.r) <= 245, "halo at \(x),\(y): \(c)")
            }
        }
    }

    @Test func cardPartlyOffScreenIsClipped() throws {
        let g = CardGeometry(rect: CGRect(x: -30, y: 200, width: 200, height: 120), cornerRadius: 30)
        let shot = Synthetic.screenshot(wallpaper: .flat((10, 10, 10)), card: g)
        let cut = try Cutout.make(from: shot, geometry: g)
        #expect(cut.width == 170)
        #expect(cut.height == 60)
    }

    @Test func emptyCardThrows() {
        let shot = Synthetic.screenshot(wallpaper: .flat((10, 10, 10)), card: Self.card)
        #expect(throws: CutoutError.emptyCard) {
            try Cutout.make(from: shot, geometry: CardGeometry(rect: CGRect(x: 500, y: 0, width: 10, height: 10), cornerRadius: 0))
        }
    }

    @Test func displayP3IsPreserved() throws {
        let p3 = CGColorSpace(name: CGColorSpace.displayP3)!
        let shot = Synthetic.screenshot(wallpaper: .flat((0, 200, 0)), card: Self.card, colorSpace: p3)
        let cut = try Cutout.make(from: try shot.makeCGImage(), geometry: Self.card)
        #expect(cut.colorSpace?.name == CGColorSpace.displayP3)
        #expect(cut.alphaInfo == .last)
    }
}
