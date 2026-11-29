import CoreGraphics
import CoreTransferable
import CutoutEngine
import Foundation
import UniformTypeIdentifiers

nonisolated struct CutoutPNG: Transferable, Sendable {
    let image: CGImage
    let color: PNGExport.ColorHandling
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            try PNGExport.data(for: item.image, color: item.color)
        }
        .suggestedFileName { "\($0.name).png" }
        FileRepresentation(exportedContentType: .png) { item in
            let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appending(path: "\(item.name).png")
            try PNGExport.write(item.image, to: url, color: item.color)
            return SentTransferredFile(url)
        }
        .suggestedFileName { "\($0.name).png" }
    }
}
