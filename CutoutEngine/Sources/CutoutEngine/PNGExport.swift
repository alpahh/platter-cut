import Accelerate
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum PNGExport {
    public enum ColorHandling: String, Sendable, CaseIterable, Codable {
        case preserve
        case sRGB
    }

    public static func data(for image: CGImage, color: ColorHandling = .preserve) throws -> Data {
        let output = try convertIfNeeded(image, color: color)
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
            throw CutoutError.encodingFailed
        }
        CGImageDestinationAddImage(dest, output, nil)
        guard CGImageDestinationFinalize(dest) else { throw CutoutError.encodingFailed }
        return data as Data
    }

    public static func write(_ image: CGImage, to url: URL, color: ColorHandling = .preserve) throws {
        try data(for: image, color: color).write(to: url, options: .atomic)
    }

    public static func data(for image: RGBAImage, color: ColorHandling = .preserve) throws -> Data {
        try data(for: image.makeCGImage(), color: color)
    }

    static func convertIfNeeded(_ image: CGImage, color: ColorHandling) throws -> CGImage {
        guard color == .sRGB else { return image }
        let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
        if let name = image.colorSpace?.name, name == CGColorSpace.sRGB { return image }
        guard let format = vImage_CGImageFormat(
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            colorSpace: srgb,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            renderingIntent: .defaultIntent
        ) else { throw CutoutError.encodingFailed }
        let buffer = try vImage_Buffer(cgImage: image, format: format)
        defer { buffer.free() }
        return try buffer.createCGImage(format: format)
    }
}
