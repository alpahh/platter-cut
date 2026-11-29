import CutoutEngine
import SwiftUI

struct EditorView: View {
    @Bindable var model: AppModel
    @State private var zoom: CGFloat?
    @State private var drag: FrameDrag?
    @FocusState private var focused: Bool

    var body: some View {
        GeometryReader { geo in
            let size = model.imageSize
            let fit = max(0.02, min((geo.size.width - 40) / max(size.width, 1), (geo.size.height - 40) / max(size.height, 1)))
            let scale = zoom ?? fit
            ScrollView([.horizontal, .vertical]) {
                canvas(size: size, scale: scale)
                    .padding(20)
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
            }
            .overlay(alignment: .bottomTrailing) {
                ZoomBar(scale: scale, fit: fit, zoom: $zoom)
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear { focused = true }
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
            let step: CGFloat = press.modifiers.contains(.shift) ? 10 : (press.modifiers.contains(.option) ? 0.25 : 1)
            switch press.key {
            case .leftArrow: model.nudge(by: CGSize(width: -step, height: 0))
            case .rightArrow: model.nudge(by: CGSize(width: step, height: 0))
            case .upArrow: model.nudge(by: CGSize(width: 0, height: -step))
            default: model.nudge(by: CGSize(width: 0, height: step))
            }
            return .handled
        }
        .onKeyPress(.escape) {
            model.selectedEdges = []
            return .handled
        }
    }

    @ViewBuilder
    private func canvas(size: CGSize, scale: CGFloat) -> some View {
        if let source = model.source {
            ZStack(alignment: .topLeading) {
                Image(decorative: source, scale: 1)
                    .resizable()
                    .interpolation(scale >= 2 ? .none : .high)
                FrameOverlay(geometry: model.geometry, scale: scale, selectedEdges: model.selectedEdges)
            }
            .frame(width: size.width * scale, height: size.height * scale)
            .contentShape(Rectangle())
            .gesture(frameGesture(scale: scale))
        }
    }

    private func frameGesture(scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = CGPoint(x: value.startLocation.x / scale, y: value.startLocation.y / scale)
                let now = CGPoint(x: value.location.x / scale, y: value.location.y / scale)
                if drag == nil {
                    focused = true
                    drag = model.beginDrag(at: start, tolerance: 10 / scale)
                }
                if let drag { model.applyDrag(drag, from: start, to: now) }
            }
            .onEnded { _ in drag = nil }
    }
}

struct ZoomBar: View {
    var scale: CGFloat
    var fit: CGFloat
    @Binding var zoom: CGFloat?

    var body: some View {
        HStack(spacing: 10) {
            Button { zoom = max(0.05, scale / 1.5) } label: { Image(systemName: "minus.magnifyingglass") }
            Text("\(Int((scale * 100).rounded()))%")
                .monospacedDigit()
                .frame(minWidth: 44)
            Button { zoom = min(16, scale * 1.5) } label: { Image(systemName: "plus.magnifyingglass") }
            Divider().frame(height: 14)
            Button("Fit") { zoom = nil }
            Button("1:1") { zoom = 1 }
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.regularMaterial, in: Capsule())
        .padding(14)
    }
}
