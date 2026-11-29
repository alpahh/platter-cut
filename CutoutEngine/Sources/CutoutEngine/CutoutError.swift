public enum CutoutError: Error, Equatable, Sendable {
    case unsupportedImage
    case emptyCard
    case encodingFailed
}
