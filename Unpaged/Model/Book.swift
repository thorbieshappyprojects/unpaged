import Foundation

/// One unit of reflowed text.
struct Block: Codable, Hashable {
    enum Kind: String, Codable {
        case heading1, heading2, heading3, paragraph
    }

    var kind: Kind
    var text: String
    /// Zero-based index of the PDF page the block starts on.
    var page: Int

    var isHeading: Bool { kind != .paragraph }
}

struct OutlineEntry: Codable, Hashable, Identifiable {
    var id: Int
    var title: String
    var level: Int
    /// Index into `Book.blocks`.
    var blockIndex: Int
}

/// The reflowed text of one PDF.
struct Book: Codable {
    /// Bumped when extraction changes, so cached results are rebuilt.
    static let formatVersion = 1

    var formatVersion: Int = Book.formatVersion
    var blocks: [Block]
    var outline: [OutlineEntry]
    var pageCount: Int
    /// Pages that had no text layer and were read with on-device OCR.
    var ocrPageCount: Int

    var isEmpty: Bool { blocks.isEmpty }
}
