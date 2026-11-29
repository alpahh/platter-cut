import CoreGraphics
import Foundation
import ImageIO

public enum ImageLoader {
    public static func load(contentsOf url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw CutoutError.unsupportedImage
        }
        return try firstImage(of: source)
    }

    public static func load(data: Data) throws -> CGImage {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw CutoutError.unsupportedImage
        }
        return try firstImage(of: source)
    }

    private static func firstImage(of source: CGImageSource) throws -> CGImage {
        guard CGImageSourceGetCount(source) > 0 else { throw CutoutError.unsupportedImage }
        if isRotated(source) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize(of: source),
            ]
            if let oriented = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                return oriented
            }
        }
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw CutoutError.unsupportedImage
        }
        return image
    }

    private static func properties(of source: CGImageSource) -> [CFString: Any] {
        (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
    }

    private static func isRotated(_ source: CGImageSource) -> Bool {
        let orientation = (properties(of: source)[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        return orientation != 1
    }

    private static func maxPixelSize(of source: CGImageSource) -> Int {
        let p = properties(of: source)
        let w = (p[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let h = (p[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        return max(w, h, 1)
    }
}
