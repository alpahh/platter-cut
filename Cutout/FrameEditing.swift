import CoreGraphics

enum FrameEdge: Hashable, CaseIterable {
    case left, right, top, bottom
}

enum FrameHandle: CaseIterable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

    var edges: Set<FrameEdge> {
        switch self {
        case .topLeft: [.top, .left]
        case .top: [.top]
        case .topRight: [.top, .right]
        case .right: [.right]
        case .bottomRight: [.bottom, .right]
        case .bottom: [.bottom]
        case .bottomLeft: [.bottom, .left]
        case .left: [.left]
        }
    }

    func point(in r: CGRect) -> CGPoint {
        switch self {
        case .topLeft: CGPoint(x: r.minX, y: r.minY)
        case .top: CGPoint(x: r.midX, y: r.minY)
        case .topRight: CGPoint(x: r.maxX, y: r.minY)
        case .right: CGPoint(x: r.maxX, y: r.midY)
        case .bottomRight: CGPoint(x: r.maxX, y: r.maxY)
        case .bottom: CGPoint(x: r.midX, y: r.maxY)
        case .bottomLeft: CGPoint(x: r.minX, y: r.maxY)
        case .left: CGPoint(x: r.minX, y: r.midY)
        }
    }
}

enum FrameDrag {
    case create
    case move(CGRect)
    case resize(Set<FrameEdge>, CGRect)
}

enum FrameEditing {
    static func moving(_ edges: Set<FrameEdge>, of rect: CGRect, by d: CGSize) -> CGRect {
        guard !edges.isEmpty else { return rect.offsetBy(dx: d.width, dy: d.height) }
        var minX = rect.minX, maxX = rect.maxX, minY = rect.minY, maxY = rect.maxY
        if edges.contains(.left) { minX += d.width }
        if edges.contains(.right) { maxX += d.width }
        if edges.contains(.top) { minY += d.height }
        if edges.contains(.bottom) { maxY += d.height }
        return CGRect(x: min(minX, maxX), y: min(minY, maxY), width: abs(maxX - minX), height: abs(maxY - minY))
    }

    static func flipped(_ edges: Set<FrameEdge>, of rect: CGRect, by d: CGSize) -> Set<FrameEdge> {
        var out = edges
        func swap(_ a: FrameEdge, _ b: FrameEdge) {
            if out.contains(a) { out.remove(a); out.insert(b) }
        }
        if edges.contains(.left), rect.minX + d.width > rect.maxX { swap(.left, .right) }
        if edges.contains(.right), rect.maxX + d.width < rect.minX { swap(.right, .left) }
        if edges.contains(.top), rect.minY + d.height > rect.maxY { swap(.top, .bottom) }
        if edges.contains(.bottom), rect.maxY + d.height < rect.minY { swap(.bottom, .top) }
        return out
    }

    static func keepingInside(_ rect: CGRect, size: CGSize) -> CGRect {
        var r = rect
        r.size.width = min(r.width, size.width)
        r.size.height = min(r.height, size.height)
        r.origin.x = min(max(0, r.minX), size.width - r.width)
        r.origin.y = min(max(0, r.minY), size.height - r.height)
        return r
    }

    static func clippedEdges(_ rect: CGRect, size: CGSize) -> CGRect {
        let minX = max(0, rect.minX), minY = max(0, rect.minY)
        let maxX = min(size.width, rect.maxX), maxY = min(size.height, rect.maxY)
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    static func hitTest(_ point: CGPoint, rect: CGRect, tolerance: CGFloat) -> FrameDrag {
        for handle in FrameHandle.allCases {
            let p = handle.point(in: rect)
            if abs(p.x - point.x) <= tolerance && abs(p.y - point.y) <= tolerance {
                return .resize(handle.edges, rect)
            }
        }
        let inY = point.y >= rect.minY && point.y <= rect.maxY
        let inX = point.x >= rect.minX && point.x <= rect.maxX
        if inY && abs(point.x - rect.minX) <= tolerance / 2 { return .resize([.left], rect) }
        if inY && abs(point.x - rect.maxX) <= tolerance / 2 { return .resize([.right], rect) }
        if inX && abs(point.y - rect.minY) <= tolerance / 2 { return .resize([.top], rect) }
        if inX && abs(point.y - rect.maxY) <= tolerance / 2 { return .resize([.bottom], rect) }
        if rect.contains(point) { return .move(rect) }
        return .create
    }
}
