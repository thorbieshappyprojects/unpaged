import CoreGraphics
import Foundation

/// A line of text found on a page, in page space (origin bottom left, y grows upwards).
struct TextLine: Equatable {
    var text: String
    var rect: CGRect
    var fontSize: CGFloat
    var isBold: Bool = false
}

/// The lines of one page plus the page size, before any layout analysis.
struct PageLines: Equatable {
    var index: Int
    var size: CGSize
    var lines: [TextLine]
}
