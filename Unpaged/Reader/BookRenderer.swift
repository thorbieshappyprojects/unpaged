import AppKit

/// Builds the attributed text for a book in a given style.
enum BookRenderer {
    struct Output {
        var text: NSAttributedString
        /// Character offset where each block starts.
        var blockStarts: [Int]
    }

    static func render(_ book: Book, style: ReadingStyle) -> Output {
        let size = CGFloat(style.fontSize)
        let bodyFont = style.font(size: size)
        let color = style.theme.foreground

        let body = NSMutableParagraphStyle()
        body.lineHeightMultiple = CGFloat(style.lineSpacing)
        body.paragraphSpacing = size * CGFloat(style.paragraphSpacing)
        body.alignment = style.alignment == .justified ? .justified : .natural
        body.hyphenationFactor = style.hyphenation ? 0.9 : 0
        if style.firstLineIndent { body.firstLineHeadIndent = size * 1.5 }

        let bodyAttributes: [NSAttributedString.Key: Any] = [
            .font: bodyFont, .foregroundColor: color, .paragraphStyle: body,
        ]

        func headingAttributes(_ kind: Block.Kind) -> [NSAttributedString.Key: Any] {
            let scale: CGFloat = switch kind {
            case .heading1: 1.6
            case .heading2: 1.3
            default: 1.1
            }
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineHeightMultiple = max(1.0, CGFloat(style.lineSpacing) * 0.9)
            paragraph.paragraphSpacingBefore = size * (kind == .heading1 ? 1.6 : 1.1)
            paragraph.paragraphSpacing = size * 0.6
            paragraph.alignment = .natural
            return [.font: style.font(size: size * scale, bold: true), .foregroundColor: color, .paragraphStyle: paragraph]
        }
        let headings: [Block.Kind: [NSAttributedString.Key: Any]] = [
            .heading1: headingAttributes(.heading1),
            .heading2: headingAttributes(.heading2),
            .heading3: headingAttributes(.heading3),
        ]

        let text = NSMutableAttributedString()
        var starts: [Int] = []
        starts.reserveCapacity(book.blocks.count)
        text.beginEditing()
        for (index, block) in book.blocks.enumerated() {
            starts.append(text.length)
            let attributes = block.isHeading ? headings[block.kind]! : bodyAttributes
            let separator = index == book.blocks.count - 1 ? "" : "\n"
            text.append(NSAttributedString(string: block.text + separator, attributes: attributes))
        }
        text.endEditing()
        return Output(text: text, blockStarts: starts)
    }
}
