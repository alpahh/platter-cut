import CoreGraphics

public enum Detector {
    public static func detect(_ image: RGBAImage) -> CardLayout? {
        detect(image, kind: .shareCard) ?? detect(image, kind: .lockScreenPlayer)
    }

    public static func detect(_ image: RGBAImage, kind: CardKind) -> CardLayout? {
        switch kind {
        case .lockScreenPlayer:
            guard let rect = findPlayer(in: image) else { return nil }
            let cover = miniCoverContrast(in: image, card: rect) >= 24
            return CardLayout.preset(kind: kind, card: rect, imageWidth: image.width, miniCover: cover)
        case .shareCard:
            return findShareCard(in: image).map { CardLayout.preset(kind: kind, card: $0, imageWidth: image.width) }
        }
    }

    public static func miniCoverContrast(in image: RGBAImage, card: CGRect) -> Float {
        guard let art = CardLayout.preset(kind: .lockScreenPlayer, card: card, imageWidth: image.width, miniCover: true).artwork?.rect else { return 0 }
        let s = CardLayout.pixelsPerPoint(forImageWidth: image.width)
        let offset = max(1, Int((2 * s).rounded()))
        let skip = art.width * 0.2
        func lum(_ x: Int, _ y: Int) -> Float? {
            guard x >= 0, y >= 0, x < image.width, y < image.height else { return nil }
            let p = (y * image.width + x) * 4
            return 0.2126 * Float(image.pixels[p]) + 0.7152 * Float(image.pixels[p + 1]) + 0.0722 * Float(image.pixels[p + 2])
        }
        var total: Float = 0, count: Float = 0
        func sample(_ inside: (Int, Int), _ outside: (Int, Int)) {
            guard let a = lum(inside.0, inside.1), let b = lum(outside.0, outside.1) else { return }
            total += abs(a - b)
            count += 1
        }
        for t in stride(from: art.minX + skip, to: art.maxX - skip, by: 1) {
            let x = Int(t)
            sample((x, Int(art.minY) + offset), (x, Int(art.minY) - offset - 1))
            sample((x, Int(art.maxY) - offset - 1), (x, Int(art.maxY) + offset))
        }
        for t in stride(from: art.minY + skip, to: art.maxY - skip, by: 1) {
            let y = Int(t)
            sample((Int(art.minX) + offset, y), (Int(art.minX) - offset - 1, y))
            sample((Int(art.maxX) - offset - 1, y), (Int(art.maxX) + offset, y))
        }
        return count > 0 ? total / count : 0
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
        let minH = Int(nominal * 0.6), maxH = Int(nominal * 1.25)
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

        let sorted = vertical.sorted()
        let weakLimit = 0.35 * sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.9))]
        var weakPrefix = [Int](repeating: 0, count: h + 1)
        for y in 0..<h { weakPrefix[y + 1] = weakPrefix[y] + (vertical[y] < weakLimit ? 1 : 0) }
        func weakFraction(_ a: Int, _ b: Int) -> Float {
            let lo = max(0, a), hi = min(h, b)
            return hi > lo ? Float(weakPrefix[hi] - weakPrefix[lo]) / Float(hi - lo) : 1
        }

        let straight = Int(Double(radius) * 1.6)
        var gradient = [Float](repeating: 0, count: w * h)
        for y in 1..<(h - 1) {
            for x in max(1, xl - 4)..<min(w - 1, xr + 4) {
                let i = y * w + x
                let c = lum[i]
                gradient[i] = max(abs(c - lum[i - 1]), abs(lum[i + 1] - c), abs(c - lum[i - w]), abs(lum[i + w] - c))
            }
        }
        let cornerOffsets = cornerPoints(width: CGFloat(xr - xl), radius: CGFloat(radius), reach: CGFloat(straight))
        var cornerTop = [Float](repeating: 0, count: h)
        var cornerBottom = [Float](repeating: 0, count: h)
        for y in 0..<h {
            var top: Float = 0, bottom: Float = 0, n: Float = 0
            for (dx, dy) in cornerOffsets {
                let yt = y + dy, yb = y - 1 - dy
                let xa = xl + dx, xb = xr - 1 - dx
                guard xa > 0, xb < w - 1 else { continue }
                n += 2
                if yt > 0 && yt < h - 1 { top += gradient[yt * w + xa] + gradient[yt * w + xb] }
                if yb > 0 && yb < h - 1 { bottom += gradient[yb * w + xa] + gradient[yb * w + xb] }
            }
            cornerTop[y] = n > 0 ? top / n : 0
            cornerBottom[y] = n > 0 ? bottom / n : 0
        }

        var best: (score: Float, top: Int, height: Int, inside: Float) = (-.infinity, 0, 0, 0)
        let topStart = Int(Double(h) * 0.2)
        for top in topStart..<(h - minH) {
            for height in minH...maxH where top + height < h {
                let bottom = top + height
                guard weakFraction(top + straight, bottom - straight) <= 0.1 else { continue }
                let inside = meanV(top + straight, bottom - straight)
                let score = inside + 2 * (cornerTop[top] + cornerBottom[bottom]) + 0.5 * (horizontal[top] + horizontal[bottom])
                if score > best.score { best = (score, top, height, inside) }
            }
        }
        guard best.score.isFinite, best.inside > 4,
              cornerTop[best.top] > best.inside * 0.3, cornerBottom[best.top + best.height] > best.inside * 0.3
        else { return nil }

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

    static func cornerPoints(width: CGFloat, radius: CGFloat, reach: CGFloat) -> [(Int, Int)] {
        let shape = CardGeometry(rect: CGRect(x: 0, y: 0, width: width, height: reach * 4), cornerRadius: radius)
        var points = Set<[Int]>()
        var last: CGPoint?
        func add(_ p: CGPoint) {
            guard p.x < reach, p.y < reach else { return }
            points.insert([Int(p.x.rounded(.down)), Int(p.y.rounded(.down))])
        }
        MaskRenderer.path(for: shape).flattened(threshold: 0.25).applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint:
                last = e.points[0]
            case .addLineToPoint:
                if let a = last {
                    let b = e.points[0]
                    let steps = max(1, Int((hypot(b.x - a.x, b.y - a.y)).rounded(.up)))
                    for k in 0...steps {
                        let t = CGFloat(k) / CGFloat(steps)
                        add(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
                    }
                }
                last = e.points[0]
            default:
                break
            }
        }
        return points.map { ($0[0], $0[1]) }
    }

    static func outermost(_ boundary: Int, step: Int, _ strength: (Int) -> Float) -> Int {
        let reference = strength(boundary)
        var result = boundary
        for d in 1...4 {
            let candidate = boundary + d * step
            if strength(candidate) >= reference * 0.5 { result = candidate }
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
