import CutoutEngine
import SwiftUI

struct FrameOverlay: View {
    var geometry: CardGeometry?
    var artwork: CardGeometry?
    var scale: CGFloat
    var selectedEdges: Set<FrameEdge>

    var body: some View {
        Canvas { ctx, size in
            guard let g = geometry else { return }
            let rect = CGRect(x: g.rect.minX * scale, y: g.rect.minY * scale, width: g.rect.width * scale, height: g.rect.height * scale)
            let scaled = CardGeometry(rect: rect, cornerRadius: g.effectiveCornerRadius * scale, cornerStyle: g.cornerStyle)
            let card = Path(MaskRenderer.path(for: scaled))

            var dim = Path(CGRect(origin: .zero, size: size))
            dim.addPath(card)
            ctx.fill(dim, with: .color(.black.opacity(0.5)), style: FillStyle(eoFill: true))

            ctx.stroke(Path(rect), with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            ctx.stroke(card, with: .color(.yellow), lineWidth: 1.5)

            if let art = artwork {
                let r = CGRect(x: art.rect.minX * scale, y: art.rect.minY * scale, width: art.rect.width * scale, height: art.rect.height * scale)
                let scaledArt = CardGeometry(rect: r, cornerRadius: art.effectiveCornerRadius * scale, cornerStyle: art.cornerStyle)
                ctx.stroke(Path(MaskRenderer.path(for: scaledArt)), with: .color(.cyan.opacity(0.9)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }

            for edge in selectedEdges {
                var line = Path()
                switch edge {
                case .left: line.move(to: CGPoint(x: rect.minX, y: rect.minY)); line.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                case .right: line.move(to: CGPoint(x: rect.maxX, y: rect.minY)); line.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                case .top: line.move(to: CGPoint(x: rect.minX, y: rect.minY)); line.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                case .bottom: line.move(to: CGPoint(x: rect.minX, y: rect.maxY)); line.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                }
                ctx.stroke(line, with: .color(.accentColor), lineWidth: 3)
            }

            for handle in FrameHandle.allCases {
                let p = handle.point(in: rect)
                let box = Path(CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9))
                let active = !selectedEdges.isEmpty && handle.edges == selectedEdges
                ctx.fill(box, with: .color(active ? .accentColor : .white))
                ctx.stroke(box, with: .color(.black.opacity(0.6)), lineWidth: 0.5)
            }
        }
        .allowsHitTesting(false)
    }
}
