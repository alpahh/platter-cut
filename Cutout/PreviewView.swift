import SwiftUI

enum PreviewBackground: String, CaseIterable, Identifiable {
    case checkerboard, black, white, photo
    var id: Self { self }

    var label: String {
        switch self {
        case .checkerboard: "Checker"
        case .black: "Black"
        case .white: "White"
        case .photo: "Photo"
        }
    }
}

struct PreviewView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                background
                if let cutout = model.cutout, let item = model.shareItem {
                    Image(decorative: cutout, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .padding(14)
                        .draggable(item)
                        .help("drag me out")
                } else if model.previewFailed {
                    Text("the frame isn't on the screenshot")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if model.source != nil {
                    ProgressView().controlSize(.small)
                } else {
                    Text("nothing yet")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Picker("Background", selection: $model.previewBackground) {
                ForEach(PreviewBackground.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack {
                Spacer()
                Button("Choose Photo…") { model.choosePreviewPhoto() }
                    .controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private var background: some View {
        switch model.previewBackground {
        case .checkerboard: Checkerboard()
        case .black: Color.black
        case .white: Color.white
        case .photo:
            if let photo = model.previewPhoto {
                Image(decorative: photo, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Checkerboard()
            }
        }
    }
}

struct Checkerboard: View {
    var square: CGFloat = 8

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.92)))
            let cols = Int(ceil(size.width / square)), rows = Int(ceil(size.height / square))
            var dark = Path()
            for r in 0..<rows {
                for c in 0..<cols where (r + c).isMultiple(of: 2) {
                    dark.addRect(CGRect(x: CGFloat(c) * square, y: CGFloat(r) * square, width: square, height: square))
                }
            }
            ctx.fill(dark, with: .color(Color(white: 0.78)))
        }
    }
}
