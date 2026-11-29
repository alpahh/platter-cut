import CoreGraphics

public enum CornerStyle: String, Codable, Sendable, CaseIterable {
    case continuous
    case circular
}

public struct CardGeometry: Codable, Sendable, Equatable, Hashable {
    public var rect: CGRect
    public var cornerRadius: CGFloat
    public var cornerStyle: CornerStyle

    public init(rect: CGRect, cornerRadius: CGFloat, cornerStyle: CornerStyle = .continuous) {
        self.rect = rect
        self.cornerRadius = cornerRadius
        self.cornerStyle = cornerStyle
    }

    public var maximumCornerRadius: CGFloat {
        max(0, min(rect.width, rect.height) / 2)
    }

    public var effectiveCornerRadius: CGFloat {
        min(max(0, cornerRadius), maximumCornerRadius)
    }

    public var standardized: CardGeometry {
        CardGeometry(rect: rect.standardized, cornerRadius: cornerRadius, cornerStyle: cornerStyle)
    }

    public func pixelBounds(inImageOfWidth width: Int, height: Int) -> CGRect? {
        let r = rect.standardized
        guard [r.minX, r.minY, r.width, r.height, cornerRadius].allSatisfy(\.isFinite),
              r.width > 0, r.height > 0
        else { return nil }
        let integral = CGRect(
            x: floor(r.minX), y: floor(r.minY),
            width: ceil(r.maxX) - floor(r.minX), height: ceil(r.maxY) - floor(r.minY)
        )
        let clipped = integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard !clipped.isNull, clipped.width >= 1, clipped.height >= 1 else { return nil }
        return clipped
    }
}
