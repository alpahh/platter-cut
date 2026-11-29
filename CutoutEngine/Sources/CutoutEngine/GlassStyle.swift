import Accelerate
import CoreGraphics

public enum GlassStyle {
    public struct Options: Sendable, Equatable, Hashable {
        public var tintRed: Float = 15 / 255
        public var tintGreen: Float = 17 / 255
        public var tintBlue: Float = 26 / 255
        public var tintOpacity: Float = 117 / 255
        public var rimOpacity: Float = 0
        public var rimWidth: CGFloat?
        public var glyphGain: Float = 1
        public var glyphFloor: Float = 0.06
        public var keepArtwork = true

        public init() {}

        public static func recommended(for kind: CardKind) -> Options {
            var o = Options()
            switch kind {
            case .lockScreenPlayer:
                o.glyphGain = 1.15
                o.glyphFloor = 0.03
            case .shareCard:
                o.glyphGain = 1
                o.glyphFloor = 0.06
            }
            return o
        }
    }

    public static func render(source: RGBAImage, layout: CardLayout) throws -> RGBAImage {
        try render(source: source, layout: layout, options: .recommended(for: layout.kind))
    }

    public static func render(source: RGBAImage, layout: CardLayout, options: Options) throws -> RGBAImage {
        guard let bounds = layout.card.pixelBounds(inImageOfWidth: source.width, height: source.height) else {
            throw CutoutError.emptyCard
        }
        let region = source.cropped(to: bounds)
        let w = region.width, h = region.height
        let origin = bounds.origin
        let card = layout.card.standardized

        let rimWidth = options.rimWidth ?? max(1.5, card.rect.width / 1122 * 2.5)
        let cardMask = MaskRenderer.render(card, width: w, height: h, origin: origin).values
        let rimInner = MaskRenderer.render(inset(card, by: rimWidth), width: w, height: h, origin: origin).values
        let zone = MaskRenderer.render(inset(card, by: max(rimWidth * 2.5, card.rect.width / 1122 * 10)), width: w, height: h, origin: origin).values
        var art = [UInt8](repeating: 0, count: w * h)
        if options.keepArtwork, let artwork = layout.artwork {
            art = MaskRenderer.render(artwork, width: w, height: h, origin: origin).values
        }

        let glyphs = glyphAlpha(region: region, zone: zone, art: art, kernel: Int(card.rect.width * 0.058), options: options)
        let tint = tintComponents(options, in: region.colorSpace)

        var out = [UInt8](repeating: 0, count: w * h * 4)
        region.pixels.withUnsafeBufferPointer { src in
            for i in 0..<(w * h) {
                let m = Float(cardMask[i]) / 255
                guard m > 0 else { continue }
                var a = options.tintOpacity * m
                var r = tint.0 * a, g = tint.1 * a, b = tint.2 * a

                func over(_ cr: Float, _ cg: Float, _ cb: Float, _ ca: Float) {
                    guard ca > 0 else { return }
                    r = cr * ca + r * (1 - ca)
                    g = cg * ca + g * (1 - ca)
                    b = cb * ca + b * (1 - ca)
                    a = ca + a * (1 - ca)
                }

                over(1, 1, 1, glyphs[i] * m)
                let rim = max(0, Float(cardMask[i]) - Float(rimInner[i])) / 255
                over(1, 1, 1, options.rimOpacity * rim)
                let artCoverage = Float(art[i]) / 255
                if artCoverage > 0 {
                    let p = i * 4
                    over(Float(src[p]) / 255, Float(src[p + 1]) / 255, Float(src[p + 2]) / 255, artCoverage * m)
                }

                let p = i * 4
                out[p] = UInt8((min(1, r / a) * 255).rounded())
                out[p + 1] = UInt8((min(1, g / a) * 255).rounded())
                out[p + 2] = UInt8((min(1, b / a) * 255).rounded())
                out[p + 3] = UInt8((min(1, a) * 255).rounded())
            }
        }
        return RGBAImage(width: w, height: h, colorSpace: region.colorSpace, pixels: out)
    }

    static func inset(_ g: CardGeometry, by d: CGFloat) -> CardGeometry {
        var out = g
        out.rect = g.rect.insetBy(dx: d, dy: d)
        out.cornerRadius = max(0, g.effectiveCornerRadius - d)
        return out
    }

    static func glyphAlpha(region: RGBAImage, zone: [UInt8], art: [UInt8], kernel: Int, options: Options) -> [Float] {
        let w = region.width, h = region.height, n = w * h
        var lum = [UInt8](repeating: 0, count: n)
        var histogram = [Int](repeating: 0, count: 256)
        region.pixels.withUnsafeBufferPointer { p in
            for i in 0..<n {
                let l = 0.2126 * Float(p[i * 4]) + 0.7152 * Float(p[i * 4 + 1]) + 0.0722 * Float(p[i * 4 + 2])
                lum[i] = UInt8(min(255, l.rounded()))
                if zone[i] == 255 && art[i] == 0 { histogram[Int(lum[i])] += 1 }
            }
        }
        let total = histogram.reduce(0, +)
        guard total > 0 else { return [Float](repeating: 0, count: n) }
        var running = 0, median = 0
        for (v, c) in histogram.enumerated() {
            running += c
            if running * 2 >= total { median = v; break }
        }
        let brightGlyphs = median < 140

        var plane = lum
        for i in 0..<n where zone[i] < 255 || art[i] > 0 { plane[i] = UInt8(median) }

        let k = max(9, kernel) | 1
        let background = morphology(plane, width: w, height: h, kernel: k, opening: brightGlyphs)

        var result = [Float](repeating: 0, count: n)
        let floor = options.glyphFloor
        for i in 0..<n where zone[i] > 0 && art[i] < 255 {
            let l = Float(lum[i]), bg = Float(background[i])
            let raw = brightGlyphs ? (l - bg) / max(1, 255 - bg) : (bg - l) / max(1, bg)
            let g = min(1, max(0, (raw - floor) / (1 - floor)) * options.glyphGain)
            result[i] = g * Float(zone[i]) / 255 * (1 - Float(art[i]) / 255)
        }
        return result
    }

    static func morphology(_ plane: [UInt8], width w: Int, height h: Int, kernel k: Int, opening: Bool) -> [UInt8] {
        var a = plane
        var b = [UInt8](repeating: 0, count: w * h)
        var c = [UInt8](repeating: 0, count: w * h)
        a.withUnsafeMutableBytes { pa in
            b.withUnsafeMutableBytes { pb in
                c.withUnsafeMutableBytes { pc in
                    var src = vImage_Buffer(data: pa.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
                    var mid = vImage_Buffer(data: pb.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
                    var dst = vImage_Buffer(data: pc.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
                    let kk = vImagePixelCount(k)
                    if opening {
                        vImageMin_Planar8(&src, &mid, nil, 0, 0, kk, kk, vImage_Flags(kvImageNoFlags))
                        vImageMax_Planar8(&mid, &dst, nil, 0, 0, kk, kk, vImage_Flags(kvImageNoFlags))
                    } else {
                        vImageMax_Planar8(&src, &mid, nil, 0, 0, kk, kk, vImage_Flags(kvImageNoFlags))
                        vImageMin_Planar8(&mid, &dst, nil, 0, 0, kk, kk, vImage_Flags(kvImageNoFlags))
                    }
                    let blur = UInt32(k) | 1
                    vImageBoxConvolve_Planar8(&dst, &src, nil, 0, 0, blur, blur, 0, vImage_Flags(kvImageEdgeExtend))
                }
            }
        }
        return a
    }

    static func tintComponents(_ options: Options, in space: CGColorSpace) -> (Float, Float, Float) {
        let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
        let color = CGColor(colorSpace: srgb, components: [CGFloat(options.tintRed), CGFloat(options.tintGreen), CGFloat(options.tintBlue), 1])!
        guard let converted = color.converted(to: space, intent: .defaultIntent, options: nil),
              let c = converted.components, c.count >= 3
        else { return (options.tintRed, options.tintGreen, options.tintBlue) }
        return (Float(c[0]), Float(c[1]), Float(c[2]))
    }
}
