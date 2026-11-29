import Accelerate
import CoreGraphics
import Foundation

public struct RGBAImage: Sendable {
    public let width: Int
    public let height: Int
    public let colorSpace: CGColorSpace
    public var pixels: [UInt8]

    public init(width: Int, height: Int, colorSpace: CGColorSpace, pixels: [UInt8]) {
        precondition(width > 0 && height > 0, "image must not be empty")
        precondition(pixels.count == width * height * 4, "pixel count mismatch")
        self.width = width
        self.height = height
        self.colorSpace = colorSpace
        self.pixels = pixels
    }

    public init(cgImage: CGImage) throws {
        let space = Self.workingSpace(for: cgImage.colorSpace)
        guard let format = vImage_CGImageFormat(
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            colorSpace: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            renderingIntent: .defaultIntent
        ) else { throw CutoutError.unsupportedImage }

        let buffer = try vImage_Buffer(cgImage: cgImage, format: format)
        defer { buffer.free() }

        let w = Int(buffer.width), h = Int(buffer.height)
        guard w > 0, h > 0 else { throw CutoutError.unsupportedImage }
        var out = [UInt8](repeating: 0, count: w * h * 4)
        let rowBytes = buffer.rowBytes
        let src = buffer.data.assumingMemoryBound(to: UInt8.self)
        out.withUnsafeMutableBufferPointer { dst in
            for y in 0..<h {
                (dst.baseAddress! + y * w * 4).update(from: src + y * rowBytes, count: w * 4)
            }
        }
        self.init(width: w, height: h, colorSpace: space, pixels: out)
    }

    static func workingSpace(for space: CGColorSpace?) -> CGColorSpace {
        guard let space, space.model == .rgb else { return CGColorSpace(name: CGColorSpace.sRGB)! }
        let name = (space.name as String?) ?? ""
        let linear = name.localizedCaseInsensitiveContains("linear") || CGColorSpaceUsesExtendedRange(space)
        guard linear else { return space }
        let p3 = name.localizedCaseInsensitiveContains("P3")
        return CGColorSpace(name: p3 ? CGColorSpace.displayP3 : CGColorSpace.sRGB)!
    }

    public func makeCGImage() throws -> CGImage {
        let data = Data(pixels) as CFData
        guard let provider = CGDataProvider(data: data),
              let image = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              )
        else { throw CutoutError.encodingFailed }
        return image
    }

    public func cropped(to rect: CGRect) -> RGBAImage {
        let x0 = Int(rect.minX), y0 = Int(rect.minY)
        let w = Int(rect.width), h = Int(rect.height)
        precondition(x0 >= 0 && y0 >= 0 && x0 + w <= width && y0 + h <= height, "crop out of bounds")
        var out = [UInt8](repeating: 0, count: w * h * 4)
        pixels.withUnsafeBufferPointer { src in
            out.withUnsafeMutableBufferPointer { dst in
                for y in 0..<h {
                    let s = ((y0 + y) * width + x0) * 4
                    (dst.baseAddress! + y * w * 4).update(from: src.baseAddress! + s, count: w * 4)
                }
            }
        }
        return RGBAImage(width: w, height: h, colorSpace: colorSpace, pixels: out)
    }
}
