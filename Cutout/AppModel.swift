import AppKit
import CutoutEngine
import SwiftUI
import UniformTypeIdentifiers

enum OutputStyle: String, CaseIterable, Identifiable {
    case glass, exact
    var id: Self { self }
    var fileSuffix: String { self == .glass ? "glass" : "cutout" }
}

@Observable
final class AppModel {
    var source: CGImage?
    var sourcePixels: RGBAImage?
    var sourceName = "screenshot"
    var geometry: CardGeometry?
    var errorMessage: String?
    var selectedEdges: Set<FrameEdge> = []
    var sourceVersion = 0
    var defringe = true
    var cutout: CGImage?
    var previewFailed = false
    var previewBackground = PreviewBackground.checkerboard
    var previewPhoto: CGImage?
    var exportSRGB = false
    var zoom: CGFloat?
    var fitScale: CGFloat = 1
    var style = OutputStyle.glass
    var tintOpacity: Double = 117.0 / 255
    var rimOpacity: Double = 0
    var kind = CardKind.lockScreenPlayer
    var miniCover: Bool?
    var detecting = false
    var detectionNote: String?

    var layout: CardLayout? {
        guard let geometry, let source else { return nil }
        var l = CardLayout.preset(kind: kind, card: geometry.rect, imageWidth: source.width, miniCover: miniCover)
        l.card = geometry
        return l
    }

    func detect(kind forced: CardKind?) async {
        guard let pixels = sourcePixels else { return }
        let version = sourceVersion
        detecting = true
        let found = await Task.detached(priority: .userInitiated) {
            if let forced { return Detector.detect(pixels, kind: forced) }
            return Detector.detect(pixels)
        }.value
        guard version == sourceVersion else { return }
        detecting = false
        if let found {
            kind = found.kind
            miniCover = found.kind == .lockScreenPlayer ? found.artwork != nil : nil
            geometry = found.card
            selectedEdges = []
            detectionNote = nil
        } else {
            let what = forced.map { $0.displayName.lowercased() } ?? "player or share card"
            detectionNote = "couldn't find the \(what), drag the frame yourself"
        }
    }

    func setKind(_ newKind: CardKind) {
        guard newKind != kind else { return }
        kind = newKind
        if let rect = geometry?.rect, let source {
            geometry?.cornerRadius = CardLayout.preset(kind: newKind, card: rect, imageWidth: source.width).card.cornerRadius
        }
        Task { await detect(kind: newKind) }
    }

    var displayScale: CGFloat { zoom ?? fitScale }

    func zoomIn() { zoom = min(max(16, displayScale), displayScale * 1.5) }
    func zoomOut() { zoom = max(min(0.02, displayScale), displayScale / 1.5) }
    func zoomToFit() { zoom = nil }
    func actualSize() { zoom = 1 }

    var colorHandling: PNGExport.ColorHandling { exportSRGB ? .sRGB : .preserve }

    var exportName: String { "\(sourceName)-\(style.fileSuffix)" }

    var glassOptions: GlassStyle.Options {
        var o = GlassStyle.Options.recommended(for: kind)
        o.tintOpacity = Float(tintOpacity)
        o.rimOpacity = Float(rimOpacity)
        return o
    }

    nonisolated static func render(_ style: OutputStyle, pixels: RGBAImage, layout: CardLayout, defringe: Bool, glass: GlassStyle.Options) throws -> CGImage {
        switch style {
        case .exact:
            return try Cutout.make(from: pixels, geometry: layout.card, options: .init(defringe: defringe)).makeCGImage()
        case .glass:
            return try GlassStyle.render(source: pixels, layout: layout, options: glass).makeCGImage()
        }
    }

    var shareItem: CutoutPNG? {
        cutout.map { CutoutPNG(image: $0, color: colorHandling, name: exportName) }
    }

    func currentCutout(_ which: OutputStyle? = nil) -> CGImage? {
        guard let pixels = sourcePixels, let layout else { return nil }
        do {
            return try Self.render(which ?? style, pixels: pixels, layout: layout, defringe: defringe, glass: glassOptions)
        } catch {
            errorMessage = "the frame isn't on the screenshot"
            return nil
        }
    }

    func copyCutout() {
        guard let image = currentCutout() else { return }
        do {
            let png = try PNGExport.data(for: image, color: colorHandling)
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.declareTypes([.png, .tiff], owner: nil)
            pasteboard.setData(png, forType: .png)
            if let tiff = NSBitmapImageRep(data: png)?.tiffRepresentation {
                pasteboard.setData(tiff, forType: .tiff)
            }
        } catch {
            errorMessage = "couldn't make the png"
        }
    }

    func saveCutout() {
        guard let image = currentCutout() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(exportName).png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try PNGExport.write(image, to: url, color: colorHandling)
        } catch {
            errorMessage = "couldn't save to \(url.lastPathComponent)"
        }
    }

    func saveBoth() {
        guard let exact = currentCutout(.exact), let glass = currentCutout(.glass) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(sourceName).png"
        panel.message = "saves name-cutout.png and name-glass.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let folder = url.deletingLastPathComponent()
        let stem = url.deletingPathExtension().lastPathComponent
        do {
            try PNGExport.write(exact, to: folder.appending(path: "\(stem)-cutout.png"), color: colorHandling)
            try PNGExport.write(glass, to: folder.appending(path: "\(stem)-glass.png"), color: colorHandling)
        } catch {
            errorMessage = "couldn't save next to \(url.lastPathComponent)"
        }
    }

    struct PreviewKey: Hashable {
        var version: Int
        var layout: CardLayout?
        var defringe: Bool
        var style: OutputStyle
        var tint: Double
        var rim: Double
    }

    var previewKey: PreviewKey {
        PreviewKey(version: sourceVersion, layout: layout, defringe: defringe, style: style, tint: tintOpacity, rim: rimOpacity)
    }

    func refreshCutout() async {
        guard let pixels = sourcePixels, let layout else {
            cutout = nil
            return
        }
        let style = style, defringe = defringe, glass = glassOptions
        let result = await Task.detached(priority: .userInitiated) {
            try? Self.render(style, pixels: pixels, layout: layout, defringe: defringe, glass: glass)
        }.value
        if !Task.isCancelled {
            cutout = result
            previewFailed = result == nil
        }
    }

    func choosePreviewPhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url, let image = try? ImageLoader.load(contentsOf: url) {
            previewPhoto = image
            previewBackground = .photo
        }
    }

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
        sourceVersion += 1
        zoom = nil
        cutout = nil
        sourceName = name
        geometry = Self.startingGeometry(for: CGSize(width: image.width, height: image.height))
        selectedEdges = []
        detectionNote = nil
        miniCover = nil
        Task { await detect(kind: nil) }
    }

    func beginDrag(at point: CGPoint, tolerance: CGFloat) -> FrameDrag {
        guard let geometry else { return .create }
        let drag = FrameEditing.hitTest(point, rect: geometry.rect, tolerance: tolerance)
        switch drag {
        case .resize(let edges, _): selectedEdges = edges
        case .move, .create: selectedEdges = []
        }
        return drag
    }

    func applyDrag(_ drag: FrameDrag, from start: CGPoint, to now: CGPoint) {
        let size = imageSize
        let d = CGSize(width: (now.x - start.x).rounded(), height: (now.y - start.y).rounded())
        switch drag {
        case .create:
            let a = CGPoint(x: start.x.rounded(), y: start.y.rounded())
            let b = CGPoint(x: now.x.rounded(), y: now.y.rounded())
            let r = FrameEditing.clippedEdges(
                CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y)),
                size: size
            )
            guard r.width >= 4, r.height >= 4 else { return }
            var g = geometry ?? Self.startingGeometry(for: size)
            g.rect = r
            geometry = g
        case .move(let original):
            geometry?.rect = FrameEditing.keepingInside(original.offsetBy(dx: d.width, dy: d.height), size: size)
        case .resize(let edges, let original):
            let r = FrameEditing.clippedEdges(FrameEditing.moving(edges, of: original, by: d), size: size)
            guard r.width >= 1, r.height >= 1 else { return }
            geometry?.rect = r
            selectedEdges = FrameEditing.flipped(edges, of: original, by: d)
        }
    }

    func setRect(_ rect: CGRect) {
        let size = imageSize
        guard [rect.minX, rect.minY, rect.width, rect.height].allSatisfy(\.isFinite) else { return }
        var r = rect.standardized
        r.size.width = min(max(1, r.width), size.width)
        r.size.height = min(max(1, r.height), size.height)
        geometry?.rect = FrameEditing.keepingInside(r, size: size)
    }

    func nudge(by d: CGSize) {
        guard let rect = geometry?.rect else { return }
        if selectedEdges.isEmpty {
            geometry?.rect = FrameEditing.keepingInside(rect.offsetBy(dx: d.width, dy: d.height), size: imageSize)
        } else {
            let r = FrameEditing.clippedEdges(FrameEditing.moving(selectedEdges, of: rect, by: d), size: imageSize)
            if r.width >= 1, r.height >= 1 { geometry?.rect = r }
        }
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

    private var openedLaunchArgument = false

    func openLaunchArgument() {
        guard !openedLaunchArgument else { return }
        openedLaunchArgument = true
        clearExportFolder()
        let base = ProcessInfo.processInfo.environment["PWD"].map { URL(filePath: $0, directoryHint: .isDirectory) }
        var candidates: [String] = []
        var skipNext = false
        for argument in CommandLine.arguments.dropFirst() {
            if skipNext { skipNext = false; continue }
            if argument.hasPrefix("-") { skipNext = true; continue }
            candidates.append(argument)
        }
        guard let argument = candidates.first else { return }
        let url = argument.hasPrefix("/") ? URL(filePath: argument) : URL(filePath: argument, relativeTo: base)
        if FileManager.default.fileExists(atPath: url.path) {
            load(url: url)
        } else if candidates.count == 1 {
            errorMessage = "couldn't find \(argument)"
        }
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
        let files = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        if !files.isEmpty {
            Task {
                for provider in files {
                    guard let url = await Self.fileURL(from: provider) else { continue }
                    if let image = try? ImageLoader.load(contentsOf: url) {
                        load(image: image, name: url.deletingPathExtension().lastPathComponent)
                        return
                    }
                }
                errorMessage = "none of those files are images"
            }
            return true
        }
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) else {
            return false
        }
        provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
            guard let data else { return }
            Task { @MainActor in self.load(data: data, name: "dropped") }
        }
        return true
    }

    nonisolated static func fileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                continuation.resume(returning: url)
            }
        }
    }
}
