import AppKit
import CutoutEngine

enum Pasteboard {
    static let imageTypes: [NSPasteboard.PasteboardType] = [
        .png,
        NSPasteboard.PasteboardType("public.heic"),
        NSPasteboard.PasteboardType("public.jpeg"),
        .tiff,
    ]

    static func readImage(from pasteboard: NSPasteboard = .general) -> (image: CGImage, name: String)? {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            for url in urls {
                if let image = try? ImageLoader.load(contentsOf: url) {
                    return (image, url.deletingPathExtension().lastPathComponent)
                }
            }
            return nil
        }
        for type in imageTypes {
            if let data = pasteboard.data(forType: type), let image = try? ImageLoader.load(data: data) {
                return (image, "pasted")
            }
        }
        return nil
    }

    static var isEditingText: Bool {
        NSApp.keyWindow?.firstResponder is NSText
    }

    static func forward(_ action: Selector) {
        NSApp.sendAction(action, to: nil, from: nil)
    }
}
