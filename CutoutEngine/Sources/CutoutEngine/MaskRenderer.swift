import CoreGraphics
import SwiftUI

public struct AlphaMask: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public var values: [UInt8]

    public init(width: Int, height: Int, values: [UInt8]) {
        precondition(values.count == width * height, "mask size mismatch")
        self.width = width
        self.height = height
        self.values = values
    }

    public subscript(x: Int, y: Int) -> UInt8 { values[y * width + x] }
}

public enum MaskRenderer {
    public static func path(for geometry: CardGeometry) -> CGPath {
        let g = geometry.standardized
        let style: RoundedCornerStyle = g.cornerStyle == .continuous ? .continuous : .circular
        return Path(roundedRect: g.rect, cornerRadius: g.effectiveCornerRadius, style: style).cgPath
    }

    public static func render(_ geometry: CardGeometry, width: Int, height: Int, origin: CGPoint = .zero) -> AlphaMask {
        precondition(width > 0 && height > 0, "mask must not be empty")
        var values = [UInt8](repeating: 0, count: width * height)
        values.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            ctx.setShouldAntialias(true)
            ctx.setAllowsAntialiasing(true)
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            ctx.translateBy(x: -origin.x, y: -origin.y)
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.addPath(path(for: geometry))
            ctx.fillPath()
        }
        return AlphaMask(width: width, height: height, values: values)
    }
}
