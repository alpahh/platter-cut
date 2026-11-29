import CoreGraphics

public enum Detector {
    public static func detect(_ image: RGBAImage) -> CardLayout? {
        detect(image, kind: .shareCard) ?? detect(image, kind: .lockScreenPlayer)
    }

    public static func detect(_ image: RGBAImage, kind: CardKind) -> CardLayout? {
        let rect: CGRect?
        switch kind {
        case .lockScreenPlayer: rect = findPlayer(in: image)
        case .shareCard: rect = findShareCard(in: image)
        }
        return rect.map { CardLayout.preset(kind: kind, card: $0, imageWidth: image.width) }
    }

    static func luminance(_ image: RGBAImage) -> [Float] {
        var out = [Float](repeating: 0, count: image.width * image.height)
        image.pixels.withUnsafeBufferPointer { p in
            for i in 0..<out.count {
                out[i] = 0.2126 * Float(p[i * 4]) + 0.7152 * Float(p[i * 4 + 1]) + 0.0722 * Float(p[i * 4 + 2])
            }
        }
        return out
    }

    static func findPlayer(in image: RGBAImage) -> CGRect? {
        let w = image.width, h = image.height
        let s = CardLayout.pixelsPerPoint(forImageWidth: w)
        let margin = Int((14 * s).rounded())
        let radius = Int((24 * s).rounded())
        let nominal = 596.0 / 3 * Double(s)
        let minH = Int(nominal * 0.75), maxH = Int(nominal * 1.25)
        guard w > 2 * (margin + radius) + 20, h > maxH + 4 * radius else { return nil }
        let lum = luminance(image)

        let xl = margin, xr = w - margin
        var vertical = [Float](repeating: 0, count: h)
        for y in 0..<h {
            let row = y * w
            var best: Float = 0, bestR: Float = 0
            for dx in -1...1 {
                let a = xl + dx, b = xr + dx
                if a > 0 && a < w { best = max(best, abs(lum[row + a] - lum[row + a - 1])) }
                if b > 0 && b < w { bestR = max(bestR, abs(lum[row + b] - lum[row + b - 1])) }
            }
            vertical[y] = min(best, bestR)
        }
        var prefix = [Float](repeating: 0, count: h + 1)
        for y in 0..<h { prefix[y + 1] = prefix[y] + vertical[y] }
        func meanV(_ a: Int, _ b: Int) -> Float {
            let lo = max(0, a), hi = min(h, b)
            return hi > lo ? (prefix[hi] - prefix[lo]) / Float(hi - lo) : 0
        }

        let x0 = xl + radius, x1 = xr - radius
        var horizontal = [Float](repeating: 0, count: h)
        for y in 1..<h {
            var sum: Float = 0
            let row = y * w, prev = (y - 1) * w
            for x in stride(from: x0, to: x1, by: 2) { sum += abs(lum[row + x] - lum[prev + x]) }
            horizontal[y] = sum / Float((x1 - x0) / 2)
        }

        var best: (score: Float, top: Int, height: Int, inside: Float, outside: Float) = (-.infinity, 0, 0, 0, 0)
        let topStart = Int(Double(h) * 0.2)
        for top in topStart..<(h - minH) {
            for height in minH...maxH where top + height < h {
                let inside = meanV(top + radius, top + height - radius)
                let outside = 0.5 * (meanV(top - 2 * radius, top - 2) + meanV(top + height + 2, top + height + 2 * radius))
                let score = inside - outside + 0.5 * (horizontal[top] + horizontal[top + height])
                if score > best.score { best = (score, top, height, inside, outside) }
            }
        }
        guard best.score.isFinite, best.inside > 4, best.inside > best.outside * 2 else { return nil }

        let rows = (best.top + radius)..<(best.top + best.height - radius)
        func columnStrength(_ x: Int) -> Float {
            guard x > 0 && x < w else { return 0 }
            var sum: Float = 0
            for y in rows { sum += abs(lum[y * w + x] - lum[y * w + x - 1]) }
            return sum
        }
        let left = ((xl - 10)...(xl + 10)).max { columnStrength($0) < columnStrength($1) } ?? xl
        let right = ((xr - 10)...(xr + 10)).max { columnStrength($0) < columnStrength($1) } ?? xr
        guard right - left > w / 2 else { return nil }
        let rowStrength: (Int) -> Float = { $0 > 0 && $0 < h ? horizontal[$0] : 0 }
        let top = outermost(best.top, step: -1, rowStrength)
        let bottom = outermost(best.top + best.height, step: 1, rowStrength)
        let leftEdge = outermost(left, step: -1, columnStrength)
        let rightEdge = outermost(right, step: 1, columnStrength)
        return CGRect(x: leftEdge, y: top, width: rightEdge - leftEdge, height: bottom - top)
    }

    static func outermost(_ boundary: Int, step: Int, _ strength: (Int) -> Float) -> Int {
        let reference = strength(boundary)
        var result = boundary
        for d in 1...4 {
            let candidate = boundary + d * step
            if strength(candidate) >= reference * 0.4 { result = candidate }
        }
        return result
    }

    static func findShareCard(in image: RGBAImage) -> CGRect? {
        let w = image.width, h = image.height
        var rowCount = [Int](repeating: 0, count: h)
        var colCount = [Int](repeating: 0, count: w)
        image.pixels.withUnsafeBufferPointer { p in
            for y in 0..<h {
                for x in 0..<w {
                    let i = (y * w + x) * 4
                    let r = Int(p[i]), g = Int(p[i + 1]), b = Int(p[i + 2])
                    if min(r, g, b) > 228 && max(r, g, b) - min(r, g, b) < 24 {
                        rowCount[y] += 1
                        colCount[x] += 1
                    }
                }
            }
        }
        func longestRun(_ counts: [Int], threshold: Int) -> Range<Int>? {
            var best: Range<Int>?
            var start: Int?
            for i in 0...counts.count {
                let on = i < counts.count && counts[i] >= threshold
                if on, start == nil { start = i }
                if !on, let s = start {
                    if best == nil || (i - s) > best!.count { best = s..<i }
                    start = nil
                }
            }
            return best
        }
        guard let rows = longestRun(rowCount, threshold: max(8, w / 40)),
              let cols = longestRun(colCount, threshold: max(8, h / 40))
        else { return nil }
        let width = cols.count, height = rows.count
        guard width > w / 3, height > h / 5 else { return nil }
        let aspect = Double(height) / Double(width)
        guard aspect > 1.1, aspect < 1.7 else { return nil }
        let rect = CGRect(x: cols.lowerBound - 1, y: rows.lowerBound - 1, width: width + 2, height: height + 2)
        return rect.intersection(CGRect(x: 0, y: 0, width: w, height: h))
    }
}
