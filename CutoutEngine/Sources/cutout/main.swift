import CoreGraphics
import CutoutEngine
import Foundation

let usage = """
usage: cutout <screenshot> [options]
       cutout <screenshot> --info

  with no --rect it finds the lock screen player or share card by itself

  --style glass|exact|both   what to make (default: glass)
  --kind player|share        skip guessing what the screenshot is
  --rect x,y,w,h             card frame in pixels, top-left origin (decimals ok)
  --radius r                 corner radius in pixels (with --rect)
  --circular                 plain circular corners instead of Apple's continuous ones
  --tint 0...1               glass tint opacity (default 0.46)
  --rim 0...1                light edge line on the glass (default 0, off)
  --no-defringe              keep exact cutout edges as they are
  --srgb                     convert to sRGB instead of keeping the screenshot's profile
  -o, --output path          output file or folder (default: next to the screenshot)
  --info                     print size, colour space and what it found, then exit
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("cutout: \(message)\n".utf8))
    exit(1)
}

enum Style: String { case exact, glass, both }

var args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || args.contains("-h") || args.contains("--help") {
    print(usage)
    exit(args.isEmpty ? 1 : 0)
}

var input: String?
var rect: CGRect?
var radius: CGFloat?
var cornerStyle = CornerStyle.continuous
var style = Style.glass
var kind: CardKind?
var tint: Float?
var rim: Float?
var defringe = true
var color = PNGExport.ColorHandling.preserve
var output: String?
var infoOnly = false

@MainActor func value(after flag: String) -> String {
    guard !args.isEmpty else { fail("\(flag) needs a value") }
    return args.removeFirst()
}

while !args.isEmpty {
    let a = args.removeFirst()
    switch a {
    case "--rect":
        let parts = value(after: a).split(separator: ",", omittingEmptySubsequences: false)
            .map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 4, let x = parts[0], let y = parts[1], let w = parts[2], let h = parts[3],
              [x, y, w, h].allSatisfy(\.isFinite)
        else { fail("--rect wants four numbers: x,y,w,h") }
        rect = CGRect(x: x, y: y, width: w, height: h)
    case "--radius":
        guard let r = Double(value(after: a)), r.isFinite else { fail("--radius wants a number") }
        radius = r
    case "--style":
        guard let s = Style(rawValue: value(after: a)) else { fail("--style is exact, glass or both") }
        style = s
    case "--kind":
        switch value(after: a) {
        case "player": kind = .lockScreenPlayer
        case "share": kind = .shareCard
        default: fail("--kind is player or share")
        }
    case "--tint":
        guard let t = Float(value(after: a)), (0...1).contains(t) else { fail("--tint wants a number from 0 to 1") }
        tint = t
    case "--rim":
        guard let r = Float(value(after: a)), (0...1).contains(r) else { fail("--rim wants a number from 0 to 1") }
        rim = r
    case "--circular": cornerStyle = .circular
    case "--no-defringe": defringe = false
    case "--srgb": color = .sRGB
    case "-o", "--output": output = value(after: a)
    case "--info": infoOnly = true
    default:
        if a.hasPrefix("-") { fail("unknown option \(a)\n\n\(usage)") }
        guard input == nil else { fail("only one screenshot at a time") }
        input = a
    }
}

guard let input else { fail("no screenshot given\n\n\(usage)") }
let inputURL = URL(filePath: input)

do {
    let image = try ImageLoader.load(contentsOf: inputURL)
    let pixels = try RGBAImage(cgImage: image)

    let found: CardLayout?
    if let rect {
        let k = kind ?? .lockScreenPlayer
        var layout = CardLayout.preset(kind: k, card: rect, imageWidth: pixels.width)
        if let radius { layout.card.cornerRadius = radius }
        layout.card.cornerStyle = cornerStyle
        found = layout
    } else if let kind {
        found = Detector.detect(pixels, kind: kind)
    } else {
        found = Detector.detect(pixels)
    }

    if infoOnly {
        let space = (image.colorSpace?.name as String?) ?? "unknown"
        print("\(image.width)x\(image.height) \(space)")
        if let found {
            let r = found.card.rect
            print("found \(found.kind.rawValue) at \(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height)) radius \(found.card.cornerRadius)")
            if found.kind == .lockScreenPlayer {
                let contrast = Detector.miniCoverContrast(in: pixels, card: r)
                print("mini cover \(found.artwork != nil ? "yes" : "no") (edge contrast \(String(format: "%.1f", contrast)))")
            }
        } else {
            print("found nothing")
        }
        exit(0)
    }

    guard let layout = found else {
        fail("couldn't find a player or share card. try --kind, or give --rect x,y,w,h")
    }

    func destination(_ suffix: String) -> URL {
        let name = inputURL.deletingPathExtension().lastPathComponent + ".\(suffix).png"
        guard let output else { return inputURL.deletingLastPathComponent().appending(path: name) }
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: output, isDirectory: &isDir), isDir.boolValue {
            return URL(filePath: output).appending(path: name)
        }
        if style == .both {
            let base = URL(filePath: output).deletingPathExtension()
            return base.appendingPathExtension(suffix).appendingPathExtension("png")
        }
        return URL(filePath: output)
    }

    if style != .glass {
        let cut = try Cutout.make(from: pixels, geometry: layout.card, options: .init(defringe: defringe))
        let url = destination("cutout")
        try PNGExport.write(cut.makeCGImage(), to: url, color: color)
        print("wrote \(url.path) (\(cut.width)x\(cut.height))")
    }
    if style != .exact {
        var options = GlassStyle.Options.recommended(for: layout.kind)
        if let tint { options.tintOpacity = tint }
        if let rim { options.rimOpacity = rim }
        let glass = try GlassStyle.render(source: pixels, layout: layout, options: options)
        let url = destination("glass")
        try PNGExport.write(glass.makeCGImage(), to: url, color: color)
        print("wrote \(url.path) (\(glass.width)x\(glass.height))")
    }
} catch CutoutError.emptyCard {
    fail("the card doesn't overlap the screenshot")
} catch CutoutError.unsupportedImage {
    fail("couldn't read \(input) as an image")
} catch {
    fail("\(error)")
}
