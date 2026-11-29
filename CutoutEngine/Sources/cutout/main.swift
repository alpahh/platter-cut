import CoreGraphics
import CutoutEngine
import Foundation

let usage = """
usage: cutout <screenshot> --rect x,y,w,h --radius r [options]
       cutout <screenshot> --info

  --rect x,y,w,h     card frame in pixels, top-left origin (decimals ok)
  --radius r         corner radius in pixels
  --circular         plain circular corners instead of Apple's continuous ones
  --no-defringe      keep edge pixels as they are (wallpaper fringe and all)
  --srgb             convert to sRGB instead of keeping the screenshot's profile
  -o, --output path  where to write the PNG (default: <screenshot>.cutout.png)
  --info             print size and colour space, then exit
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("cutout: \(message)\n".utf8))
    exit(1)
}

var args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || args.contains("-h") || args.contains("--help") {
    print(usage)
    exit(args.isEmpty ? 1 : 0)
}

var input: String?
var rect: CGRect?
var radius: CGFloat?
var style = CornerStyle.continuous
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
        let parts = value(after: a).split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 4 else { fail("--rect wants x,y,w,h") }
        rect = CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    case "--radius":
        guard let r = Double(value(after: a)) else { fail("--radius wants a number") }
        radius = r
    case "--circular": style = .circular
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
    if infoOnly {
        let space = (image.colorSpace?.name as String?) ?? "unknown"
        print("\(image.width)x\(image.height) \(space)")
        exit(0)
    }
    guard let rect else { fail("--rect is required") }
    guard let radius else { fail("--radius is required") }
    let geometry = CardGeometry(rect: rect, cornerRadius: radius, cornerStyle: style)
    let cut = try Cutout.make(from: image, geometry: geometry, options: .init(defringe: defringe))
    let outURL = output.map { URL(filePath: $0) }
        ?? inputURL.deletingPathExtension().appendingPathExtension("cutout").appendingPathExtension("png")
    try PNGExport.write(cut, to: outURL, color: color)
    print("wrote \(outURL.path) (\(cut.width)x\(cut.height))")
} catch CutoutError.emptyCard {
    fail("the card doesn't overlap the screenshot")
} catch CutoutError.unsupportedImage {
    fail("couldn't read \(input) as an image")
} catch {
    fail("\(error)")
}
