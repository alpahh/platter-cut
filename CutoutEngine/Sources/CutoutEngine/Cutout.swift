import CoreGraphics

public enum Cutout {
    public struct Options: Sendable, Equatable {
        public var defringe: Bool = true
        public var defringeOptions = Defringe.Options()

        public init(defringe: Bool = true) {
            self.defringe = defringe
        }
    }

    static let padding = 4

    public static func make(from source: RGBAImage, geometry: CardGeometry, options: Options = Options()) throws -> RGBAImage {
        guard let bounds = geometry.pixelBounds(inImageOfWidth: source.width, height: source.height) else {
            throw CutoutError.emptyCard
        }
        let padded = bounds
            .insetBy(dx: -CGFloat(padding), dy: -CGFloat(padding))
            .intersection(CGRect(x: 0, y: 0, width: source.width, height: source.height))
        let region = source.cropped(to: padded)
        let mask = MaskRenderer.render(geometry, width: region.width, height: region.height, origin: padded.origin)
        let applied = Defringe.apply(mask: mask, to: region, defringe: options.defringe, options: options.defringeOptions)
        let inner = CGRect(
            x: bounds.minX - padded.minX, y: bounds.minY - padded.minY,
            width: bounds.width, height: bounds.height
        )
        return applied.cropped(to: inner)
    }

    public static func make(from source: CGImage, geometry: CardGeometry, options: Options = Options()) throws -> CGImage {
        try make(from: RGBAImage(cgImage: source), geometry: geometry, options: options).makeCGImage()
    }
}
