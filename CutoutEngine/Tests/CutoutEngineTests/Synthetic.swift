import CoreGraphics
@testable import CutoutEngine

enum Synthetic {
    typealias RGB = (r: UInt8, g: UInt8, b: UInt8)

    enum Wallpaper {
        case flat(RGB)
        case gradient(RGB, RGB)
        case noise(base: RGB, amplitude: Int, seed: UInt64)
    }

    static let cardFill: RGB = (52, 54, 64)
    static let rimColor: RGB = (236, 238, 246)
    static let rimWidth: CGFloat = 2

    static func screenshot(
        width: Int = 360, height: Int = 260,
        wallpaper: Wallpaper,
        card geometry: CardGeometry,
        colorSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    ) -> RGBAImage {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        var rng = SplitMix64(seed: 1)
        if case .noise(_, _, let seed) = wallpaper { rng = SplitMix64(seed: seed) }
        for y in 0..<height {
            for x in 0..<width {
                let c = color(of: wallpaper, x: x, width: width, rng: &rng)
                let p = (y * width + x) * 4
                pixels[p] = c.r; pixels[p + 1] = c.g; pixels[p + 2] = c.b; pixels[p + 3] = 255
            }
        }
        pixels.withUnsafeMutableBytes { raw in
            let ctx = CGContext(
                data: raw.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            ctx.setFillColor(cgColor(rimColor, colorSpace))
            ctx.addPath(MaskRenderer.path(for: geometry))
            ctx.fillPath()
            var inner = geometry
            inner.rect = geometry.rect.insetBy(dx: rimWidth, dy: rimWidth)
            inner.cornerRadius = max(0, geometry.effectiveCornerRadius - rimWidth)
            ctx.setFillColor(cgColor(cardFill, colorSpace))
            ctx.addPath(MaskRenderer.path(for: inner))
            ctx.fillPath()
        }
        return RGBAImage(width: width, height: height, colorSpace: colorSpace, pixels: pixels)
    }

    static func color(of wallpaper: Wallpaper, x: Int, width: Int, rng: inout SplitMix64) -> RGB {
        switch wallpaper {
        case .flat(let c):
            return c
        case .gradient(let a, let b):
            let t = Double(x) / Double(max(1, width - 1))
            func mix(_ u: UInt8, _ v: UInt8) -> UInt8 { UInt8((Double(u) * (1 - t) + Double(v) * t).rounded()) }
            return (mix(a.r, b.r), mix(a.g, b.g), mix(a.b, b.b))
        case .noise(let base, let amp, _):
            func jitter(_ v: UInt8) -> UInt8 {
                let d = Int(rng.next() % UInt64(2 * amp + 1)) - amp
                return UInt8(clamping: Int(v) + d)
            }
            return (jitter(base.r), jitter(base.g), jitter(base.b))
        }
    }

    static func cgColor(_ c: RGB, _ space: CGColorSpace) -> CGColor {
        CGColor(colorSpace: space, components: [CGFloat(c.r) / 255, CGFloat(c.g) / 255, CGFloat(c.b) / 255, 1])!
    }
}

struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension RGBAImage {
    func rgb(_ x: Int, _ y: Int) -> Synthetic.RGB {
        let p = (y * width + x) * 4
        return (pixels[p], pixels[p + 1], pixels[p + 2])
    }

    func alpha(_ x: Int, _ y: Int) -> UInt8 { pixels[(y * width + x) * 4 + 3] }
}

func colorDistance(_ a: Synthetic.RGB, _ b: Synthetic.RGB) -> Int {
    max(abs(Int(a.r) - Int(b.r)), abs(Int(a.g) - Int(b.g)), abs(Int(a.b) - Int(b.b)))
}
