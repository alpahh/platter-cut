import CoreGraphics

public enum Defringe {
    public struct Options: Sendable, Equatable {
        public var searchRadius: Int = 3
        public var outsideSpread: Int = 5
        public var lowAlpha: Float = 0.25
        public var highAlpha: Float = 0.9
        public var bleedTransparentPixels: Bool = true

        public init() {}
    }

    public static func apply(mask: AlphaMask, to image: RGBAImage, defringe: Bool = true, options: Options = Options()) -> RGBAImage {
        precondition(mask.width == image.width && mask.height == image.height, "mask/image size mismatch")
        let w = image.width, h = image.height
        var out = image.pixels
        let src = image.pixels
        let m = mask.values
        let r = max(1, options.searchRadius)

        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                let mv = m[i]
                let p = i * 4
                let srcA = Float(src[p + 3]) / 255
                let a = Float(mv) / 255 * srcA
                out[p + 3] = UInt8((a * 255).rounded())

                if mv == 255 || !defringe {
                    continue
                }
                let n = neighbours(x: x, y: y, w: w, h: h, radius: r, outsideSpread: options.outsideSpread, mask: m, pixels: src)

                if mv == 0 {
                    if options.bleedTransparentPixels, let fin = n.inside {
                        out[p] = fin.0; out[p + 1] = fin.1; out[p + 2] = fin.2
                    } else {
                        out[p] = 0; out[p + 1] = 0; out[p + 2] = 0
                    }
                    continue
                }

                guard src[p + 3] >= 250 else { continue }
                let am = Float(mv) / 255
                let c = (Float(src[p]), Float(src[p + 1]), Float(src[p + 2]))
                var f = c
                if let b = n.outside {
                    let bf = (Float(b.0), Float(b.1), Float(b.2))
                    f = (
                        clamp((c.0 - (1 - am) * bf.0) / am),
                        clamp((c.1 - (1 - am) * bf.1) / am),
                        clamp((c.2 - (1 - am) * bf.2) / am)
                    )
                }
                if let fin = n.inside {
                    let t = smoothstep(options.lowAlpha, options.highAlpha, am)
                    let fi = (Float(fin.0), Float(fin.1), Float(fin.2))
                    f = (
                        t * f.0 + (1 - t) * fi.0,
                        t * f.1 + (1 - t) * fi.1,
                        t * f.2 + (1 - t) * fi.2
                    )
                }
                out[p] = UInt8(clamp(f.0).rounded())
                out[p + 1] = UInt8(clamp(f.1).rounded())
                out[p + 2] = UInt8(clamp(f.2).rounded())
            }
        }
        return RGBAImage(width: w, height: h, colorSpace: image.colorSpace, pixels: out)
    }

    private typealias RGB8 = (UInt8, UInt8, UInt8)

    private static func neighbours(x: Int, y: Int, w: Int, h: Int, radius r: Int, outsideSpread: Int, mask: [UInt8], pixels: [UInt8]) -> (inside: RGB8?, outside: RGB8?) {
        var minIn = Int.max, minOut = Int.max
        let y0 = max(0, y - r), y1 = min(h - 1, y + r)
        let x0 = max(0, x - r), x1 = min(w - 1, x + r)
        for yy in y0...y1 {
            for xx in x0...x1 {
                let j = yy * w + xx
                guard pixels[j * 4 + 3] >= 250 else { continue }
                let v = mask[j]
                let d2 = (xx - x) * (xx - x) + (yy - y) * (yy - y)
                if v == 255 { minIn = min(minIn, d2) } else if v == 0 { minOut = min(minOut, d2) }
            }
        }
        var sIn = (0, 0, 0, 0), sOut = (0, 0, 0, 0)
        for yy in y0...y1 {
            for xx in x0...x1 {
                let j = yy * w + xx
                let p = j * 4
                guard pixels[p + 3] >= 250 else { continue }
                let v = mask[j]
                let d2 = (xx - x) * (xx - x) + (yy - y) * (yy - y)
                if v == 255, d2 <= minIn + 1 {
                    sIn.0 += Int(pixels[p]); sIn.1 += Int(pixels[p + 1]); sIn.2 += Int(pixels[p + 2]); sIn.3 += 1
                } else if v == 0, d2 <= minOut + max(1, outsideSpread) {
                    sOut.0 += Int(pixels[p]); sOut.1 += Int(pixels[p + 1]); sOut.2 += Int(pixels[p + 2]); sOut.3 += 1
                }
            }
        }
        func avg(_ s: (Int, Int, Int, Int)) -> RGB8? {
            guard s.3 > 0 else { return nil }
            return (UInt8((s.0 + s.3 / 2) / s.3), UInt8((s.1 + s.3 / 2) / s.3), UInt8((s.2 + s.3 / 2) / s.3))
        }
        return (avg(sIn), avg(sOut))
    }

    private static func clamp(_ v: Float) -> Float { min(255, max(0, v)) }

    private static func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        guard e1 > e0 else { return x >= e1 ? 1 : 0 }
        let t = min(1, max(0, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)
    }
}
