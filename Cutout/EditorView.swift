import CutoutEngine
import SwiftUI

struct EditorView: View {
    @Bindable var model: AppModel
    @State private var drag: FrameDrag?
    @FocusState private var focused: Bool

    var body: some View {
        GeometryReader { geo in
            let size = model.imageSize
            let fit = max(0.02, min((geo.size.width - 40) / max(size.width, 1), (geo.size.height - 40) / max(size.height, 1)))
            let scale = model.zoom ?? fit
            ScrollView([.horizontal, .vertical]) {
                canvas(size: size, scale: scale)
                    .padding(20)
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
            }
            .onChange(of: fit, initial: true) { model.fitScale = fit }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
        .focusable(interactions: .edit)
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
                FrameOverlay(geometry: model.geometry, artwork: model.layout?.artwork, scale: scale, selectedEdges: model.selectedEdges)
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
