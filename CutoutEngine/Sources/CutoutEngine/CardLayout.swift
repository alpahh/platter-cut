import CoreGraphics

public enum CardKind: String, Codable, Sendable, CaseIterable {
    case lockScreenPlayer
    case shareCard

    public var displayName: String {
        switch self {
        case .lockScreenPlayer: "Lock screen player"
        case .shareCard: "Share card"
        }
    }
}

public struct CardLayout: Codable, Sendable, Equatable, Hashable {
    public var kind: CardKind
    public var card: CardGeometry
    public var artwork: CardGeometry?

    public init(kind: CardKind, card: CardGeometry, artwork: CardGeometry?) {
        self.kind = kind
        self.card = card
        self.artwork = artwork
    }

    static let knownScreens: [Int: CGFloat] = [
        750: 2, 828: 2, 1080: 3, 1125: 3, 1170: 3, 1179: 3, 1206: 3,
        1242: 3, 1260: 3, 1284: 3, 1290: 3, 1320: 3,
    ]

    public static func pixelsPerPoint(forImageWidth width: Int) -> CGFloat {
        knownScreens[width] ?? CGFloat(width) / 402
    }

    public static func playerHasMiniCover(cardHeight: CGFloat, imageWidth: Int) -> Bool {
        cardHeight >= 155 * pixelsPerPoint(forImageWidth: imageWidth)
    }

    public static func preset(kind: CardKind, card rect: CGRect, imageWidth: Int, miniCover: Bool? = nil) -> CardLayout {
        let r = rect.standardized
        switch kind {
        case .lockScreenPlayer:
            let s = pixelsPerPoint(forImageWidth: imageWidth)
            let card = CardGeometry(rect: r, cornerRadius: 24 * s, cornerStyle: .continuous)
            guard miniCover ?? playerHasMiniCover(cardHeight: r.height, imageWidth: imageWidth) else {
                return CardLayout(kind: kind, card: card, artwork: nil)
            }
            let art = CardGeometry(
                rect: CGRect(x: r.minX + 14 * s, y: r.minY + 14 * s, width: 57 * s, height: 57 * s),
                cornerRadius: 22 / 3 * s,
                cornerStyle: .continuous
            )
            return CardLayout(kind: kind, card: card, artwork: art)
        case .shareCard:
            let w = r.width / 808
            let side = 705 * w
            let card = CardGeometry(rect: r, cornerRadius: 42 * w, cornerStyle: .continuous)
            let art = CardGeometry(
                rect: CGRect(x: r.minX + 51.5 * w, y: r.minY + 52 * w, width: side, height: side),
                cornerRadius: 20 * w,
                cornerStyle: .continuous
            )
            return CardLayout(kind: kind, card: card, artwork: art)
        }
    }

    public func withCard(_ geometry: CardGeometry, imageWidth: Int) -> CardLayout {
        var layout = CardLayout.preset(kind: kind, card: geometry.rect, imageWidth: imageWidth, miniCover: artwork != nil)
        layout.card = geometry
        return layout
    }
}
