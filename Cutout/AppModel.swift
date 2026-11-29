import AppKit
import CutoutEngine
import SwiftUI
import UniformTypeIdentifiers

@Observable
final class AppModel {
    var source: CGImage?
    var sourcePixels: RGBAImage?
    var sourceName = "screenshot"
    var geometry: CardGeometry?
    var errorMessage: String?

    var imageSize: CGSize {
        guard let source else { return .zero }
        return CGSize(width: source.width, height: source.height)
    }

    func load(url: URL) {
        do {
            let image = try ImageLoader.load(contentsOf: url)
            load(image: image, name: url.deletingPathExtension().lastPathComponent)
        } catch {
            errorMessage = "couldn't open \(url.lastPathComponent) as an image"
        }
    }

    func load(data: Data, name: String) {
        do {
            load(image: try ImageLoader.load(data: data), name: name)
        } catch {
            errorMessage = "that doesn't look like an image"
        }
    }

    func load(image: CGImage, name: String) {
        do {
            sourcePixels = try RGBAImage(cgImage: image)
        } catch {
            errorMessage = "that image format isn't supported"
            return
        }
        source = image
        sourceName = name
        geometry = Self.startingGeometry(for: CGSize(width: image.width, height: image.height))
    }

    static func startingGeometry(for size: CGSize) -> CardGeometry {
        let margin = (size.width * 0.04).rounded()
        let width = size.width - margin * 2
        let height = (min(size.height * 0.22, width * 0.55)).rounded()
        let y = (size.height * 0.62).rounded()
        return CardGeometry(
            rect: CGRect(x: margin, y: min(y, size.height - height), width: width, height: height),
            cornerRadius: (size.width * 0.056).rounded(),
            cornerStyle: .continuous
        )
    }

    func pasteScreenshot() {
        guard let pasted = Pasteboard.readImage() else {
            errorMessage = "nothing image-shaped on the clipboard"
            return
        }
        load(image: pasted.image, name: pasted.name)
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            load(url: url)
        }
    }

    func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in self.load(url: url) }
            }
            return true
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                guard let data else { return }
                Task { @MainActor in self.load(data: data, name: "dropped") }
            }
            return true
        }
        return false
    }
}
