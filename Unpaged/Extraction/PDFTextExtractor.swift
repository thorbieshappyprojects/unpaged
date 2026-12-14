import AppKit
import PDFKit
import Vision

enum ExtractionError: LocalizedError {
    case unreadable
    case locked

    var errorDescription: String? {
        switch self {
        case .unreadable: "This file could not be opened as a PDF."
        case .locked: "This PDF is protected with a password. Unpaged cannot open protected PDFs yet."
        }
    }
}

/// Reads the text of a PDF on this Mac: PDFKit for pages with a text layer, Vision OCR for
/// scanned pages. Nothing here touches the network.
struct PDFTextExtractor {
    /// A page with fewer characters than this is treated as scanned and read with OCR.
    var ocrThreshold = 25

    func extract(data: Data, progress: @escaping @Sendable (Int, Int) -> Void) throws -> Book {
        guard let document = PDFDocument(data: data) else { throw ExtractionError.unreadable }
        if document.isLocked, !document.unlock(withPassword: "") { throw ExtractionError.locked }

        let count = document.pageCount
        var pages: [PageLines] = []
        pages.reserveCapacity(count)
        var ocrPages = 0

        for index in 0..<count {
            try Task.checkCancellation()
            autoreleasepool {
                guard let page = document.page(at: index) else { return }
                let box = page.bounds(for: .cropBox)
                var lines = textLines(of: page, box: box)
                var size = box.size
                if lines.reduce(0, { $0 + $1.text.count }) < ocrThreshold,
                   let recognized = ocrLines(of: page, box: box), !recognized.lines.isEmpty {
                    lines = recognized.lines
                    size = recognized.size
                    ocrPages += 1
                }
                pages.append(PageLines(index: index, size: size, lines: lines))
            }
            progress(index + 1, count)
        }

        let blocks = Reflower().reflow(pages)
        let outline = Self.outline(of: document, blocks: blocks)
        return Book(blocks: blocks, outline: outline, pageCount: count, ocrPageCount: ocrPages)
    }

    // MARK: - Text layer

    private func textLines(of page: PDFPage, box: CGRect) -> [TextLine] {
        guard let selection = page.selection(for: box) else { return [] }
        var lines: [TextLine] = []
        for line in selection.selectionsByLine() {
            guard let raw = line.string else { continue }
            let text = raw.replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            var rect = line.bounds(for: page)
            rect.origin.x -= box.minX
            rect.origin.y -= box.minY

            var fontSize = rect.height * 0.8
            var bold = false
            if let attributed = line.attributedString, attributed.length > 0,
               let font = attributed.attribute(.font, at: attributed.length / 2, effectiveRange: nil) as? NSFont {
                fontSize = font.pointSize
                bold = font.fontDescriptor.symbolicTraits.contains(.bold)
                    || font.fontName.lowercased().contains("bold")
            }
            lines.append(TextLine(text: text, rect: rect, fontSize: fontSize, isBold: bold))
        }
        return lines
    }

    // MARK: - OCR

    private func ocrLines(of page: PDFPage, box: CGRect) -> (lines: [TextLine], size: CGSize)? {
        let longest = max(box.width, box.height)
        guard longest > 0 else { return nil }
        let scale = min(4, 2600 / longest)
        let image = page.thumbnail(of: CGSize(width: box.width * scale, height: box.height * scale), for: .cropBox)
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true

        do {
            try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        } catch {
            return nil
        }

        // Work in points at the page's own scale, so font sizes compare with text-layer pages.
        let size = CGSize(width: CGFloat(cgImage.width) / scale, height: CGFloat(cgImage.height) / scale)
        let lines: [TextLine] = (request.results ?? []).compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            let rect = CGRect(
                x: box.minX * size.width, y: box.minY * size.height,
                width: box.width * size.width, height: box.height * size.height
            )
            return TextLine(text: candidate.string, rect: rect, fontSize: rect.height * 0.75)
        }
        return (lines, size)
    }

    // MARK: - Table of contents

    /// The PDF's own outline if it has one, otherwise the detected headings.
    static func outline(of document: PDFDocument, blocks: [Block]) -> [OutlineEntry] {
        var entries: [OutlineEntry] = []
        if let root = document.outlineRoot {
            func walk(_ item: PDFOutline, level: Int) {
                for childIndex in 0..<item.numberOfChildren {
                    guard let child = item.child(at: childIndex) else { continue }
                    if let label = child.label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty,
                       let page = child.destination?.page {
                        let pageIndex = document.index(for: page)
                        if let blockIndex = blocks.firstIndex(where: { $0.page >= pageIndex }) {
                            entries.append(OutlineEntry(id: entries.count, title: label, level: level, blockIndex: blockIndex))
                        }
                    }
                    if level < 3 { walk(child, level: level + 1) }
                }
            }
            walk(root, level: 1)
        }
        if !entries.isEmpty { return entries }

        for (index, block) in blocks.enumerated() where block.isHeading {
            let level = switch block.kind {
            case .heading1: 1
            case .heading2: 2
            default: 3
            }
            entries.append(OutlineEntry(id: entries.count, title: block.text, level: level, blockIndex: index))
        }
        return entries
    }
}
