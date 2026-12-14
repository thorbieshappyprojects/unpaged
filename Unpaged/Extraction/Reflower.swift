import CoreGraphics
import Foundation

/// Turns positioned lines into reading-order blocks: drops running headers, footers and page
/// numbers, splits two-column pages, joins lines into paragraphs, undoes end-of-line hyphenation
/// and detects headings by font size.
///
/// Pure logic, no PDFKit, so it can be unit tested with hand-made lines.
struct Reflower {
    /// Fraction of the page height, at the top and the bottom, where running headers live.
    var marginZone: CGFloat = 0.09

    func reflow(_ pages: [PageLines]) -> [Block] {
        let body = Self.bodyFontSize(pages)
        let cleaned = removeRunningLines(pages, bodySize: body)
        let advance = Self.lineAdvance(cleaned, bodySize: body)

        var builder = ParagraphBuilder(bodySize: body, advance: advance)
        for page in cleaned {
            for segment in Self.readingOrder(page.lines) {
                builder.addSegment(segment, page: page.index)
            }
        }
        return builder.finish()
    }

    // MARK: - Statistics

    /// The most common font size, weighted by characters. Sizes are rounded to half points.
    static func bodyFontSize(_ pages: [PageLines]) -> CGFloat {
        var weights: [CGFloat: Int] = [:]
        for page in pages {
            for line in page.lines where line.fontSize > 0 {
                let size = (line.fontSize * 2).rounded() / 2
                weights[size, default: 0] += line.text.count
            }
        }
        return weights.max { $0.value < $1.value }?.key ?? 12
    }

    /// Median distance from one body line to the next within a column.
    static func lineAdvance(_ pages: [PageLines], bodySize: CGFloat) -> CGFloat {
        var advances: [CGFloat] = []
        for page in pages {
            for segment in readingOrder(page.lines) {
                for (previous, line) in zip(segment, segment.dropFirst()) {
                    guard isBodySize(previous.fontSize, bodySize), isBodySize(line.fontSize, bodySize) else { continue }
                    let advance = previous.rect.minY - line.rect.minY
                    if advance > bodySize * 0.5, advance < bodySize * 3 {
                        advances.append(advance)
                    }
                }
            }
        }
        guard !advances.isEmpty else { return bodySize * 1.25 }
        advances.sort()
        return advances[advances.count / 2]
    }

    static func isBodySize(_ size: CGFloat, _ body: CGFloat) -> Bool {
        abs(size - body) <= max(0.6, body * 0.06)
    }

    // MARK: - Running headers, footers and page numbers

    func removeRunningLines(_ pages: [PageLines], bodySize: CGFloat) -> [PageLines] {
        func inZone(_ line: TextLine, _ page: PageLines) -> Bool {
            guard page.size.height > 0 else { return false }
            let top = page.size.height * (1 - marginZone)
            let bottom = page.size.height * marginZone
            return line.rect.minY >= top || line.rect.maxY <= bottom
        }

        // How many pages carry each margin line, with digits ignored ("Page 3" == "Page 4").
        var counts: [String: Int] = [:]
        for page in pages {
            let keys = Set(page.lines.filter { inZone($0, page) }.map { Self.runningKey($0.text) })
            for key in keys { counts[key, default: 0] += 1 }
        }
        let repeatThreshold = pages.count >= 6 ? 3 : Int.max

        return pages.map { page in
            var page = page
            page.lines = page.lines.filter { line in
                guard inZone(line, page) else { return true }
                if Self.isPageNumber(line.text) { return false }
                let small = line.fontSize <= bodySize * 1.05
                if small, counts[Self.runningKey(line.text), default: 0] >= repeatThreshold { return false }
                return true
            }
            return page
        }
    }

    static func runningKey(_ text: String) -> String {
        let lowered = text.lowercased().map { $0.isNumber ? "#" : $0 }
        return String(lowered).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static let pageNumberPattern = try! NSRegularExpression(
        pattern: #"^[\s\-–—|·•]*(page\s*|seite\s*|p\.\s*)?([0-9]{1,4}|[ivxlcdm]{1,7})(\s*(of|von|/)\s*[0-9]{1,4})?[\s\-–—|·•]*$"#,
        options: [.caseInsensitive]
    )

    static func isPageNumber(_ text: String) -> Bool {
        let range = NSRange(text.startIndex..., in: text)
        return pageNumberPattern.firstMatch(in: text, range: range) != nil
    }

    // MARK: - Reading order

    /// Groups a page's lines into segments in reading order. A single-column page is one
    /// segment. On a two-column page, each band between full-width lines yields its left column,
    /// then its right column.
    static func readingOrder(_ lines: [TextLine]) -> [[TextLine]] {
        guard !lines.isEmpty else { return [] }
        let sorted = lines.sorted {
            if abs($0.rect.midY - $1.rect.midY) > min($0.rect.height, $1.rect.height) * 0.5 {
                return $0.rect.midY > $1.rect.midY
            }
            return $0.rect.minX < $1.rect.minX
        }

        let minX = sorted.map(\.rect.minX).min()!
        let maxX = sorted.map(\.rect.maxX).max()!
        let width = maxX - minX
        let mid = (minX + maxX) / 2
        let slack = width * 0.02

        enum Side { case left, right, full }
        func side(_ line: TextLine) -> Side {
            if line.rect.maxX <= mid + slack { return .left }
            if line.rect.minX >= mid - slack { return .right }
            return .full
        }

        let sides = sorted.map(side)
        let leftCount = sides.filter { $0 == .left }.count
        let rightCount = sides.filter { $0 == .right }.count
        let isTwoColumn = leftCount >= 4 && rightCount >= 4
            && Double(leftCount + rightCount) >= 0.4 * Double(sorted.count)
        guard isTwoColumn else { return [sorted] }

        var segments: [[TextLine]] = []
        var left: [TextLine] = []
        var right: [TextLine] = []
        var full: [TextLine] = []
        func flushColumns() {
            if !left.isEmpty { segments.append(left) }
            if !right.isEmpty { segments.append(right) }
            left = []; right = []
        }
        for (line, lineSide) in zip(sorted, sides) {
            switch lineSide {
            case .full:
                flushColumns()
                full.append(line)
            case .left, .right:
                if !full.isEmpty { segments.append(full); full = [] }
                if lineSide == .left { left.append(line) } else { right.append(line) }
            }
        }
        flushColumns()
        if !full.isEmpty { segments.append(full) }
        return segments
    }
}

// MARK: - Paragraph assembly

struct ParagraphBuilder {
    let bodySize: CGFloat
    let advance: CGFloat

    private(set) var blocks: [Block] = []
    private var current: Block?
    private var previousLine: TextLine?

    init(bodySize: CGFloat, advance: CGFloat) {
        self.bodySize = bodySize
        self.advance = advance
    }

    mutating func addSegment(_ lines: [TextLine], page: Int) {
        guard !lines.isEmpty else { return }
        let left = lines.map(\.rect.minX).min()!
        let right = lines.map(\.rect.maxX).max()!
        let width = max(right - left, 1)

        previousLine = nil
        for line in lines {
            let text = TextCleaner.clean(line.text)
            guard !text.isEmpty else { continue }
            let kind = headingKind(line, text: text)

            if let previous = previousLine, var block = current {
                if startsNewBlock(previous: previous, line: line, kind: kind, block: block, left: left, right: right, width: width) {
                    flush()
                    current = Block(kind: kind, text: text, page: page)
                } else {
                    TextCleaner.append(text, to: &block.text)
                    current = block
                }
            } else if var block = current, block.kind == kind, kind == .paragraph, !TextCleaner.endsSentence(block.text) {
                // First line of a page or column, continuing an unfinished paragraph.
                TextCleaner.append(text, to: &block.text)
                current = block
            } else {
                flush()
                current = Block(kind: kind, text: text, page: page)
            }
            previousLine = line
        }
    }

    mutating func finish() -> [Block] {
        flush()
        return blocks
    }

    private mutating func flush() {
        if let block = current, !block.text.isEmpty { blocks.append(block) }
        current = nil
    }

    func headingKind(_ line: TextLine, text: String) -> Block.Kind {
        let ratio = line.fontSize / max(bodySize, 1)
        guard text.count <= 160 else { return .paragraph }
        if ratio >= 1.6 { return .heading1 }
        if ratio >= 1.3 { return .heading2 }
        if ratio >= 1.15 { return .heading3 }
        if line.isBold, text.count <= 80, Reflower.isBodySize(line.fontSize, bodySize) || ratio > 1,
           let last = text.last, !".,;".contains(last), text.contains(where: \.isLetter) {
            return .heading3
        }
        return .paragraph
    }

    private func startsNewBlock(
        previous: TextLine, line: TextLine, kind: Block.Kind, block: Block,
        left: CGFloat, right: CGFloat, width: CGFloat
    ) -> Bool {
        if kind != block.kind { return true }
        let gap = previous.rect.minY - line.rect.minY
        if kind != .paragraph {
            // Multi-line headings: same level, close together.
            return gap > line.fontSize * 1.8 || gap < 0
        }
        if gap > advance * 1.45 || gap < -line.rect.height { return true }
        let indent = bodySize * 0.9
        if line.rect.minX > previous.rect.minX + indent, line.rect.minX > left + indent { return true }
        let previousIsShort = previous.rect.maxX < right - width * 0.12
        if previousIsShort, TextCleaner.endsSentence(block.text) { return true }
        return false
    }
}

// MARK: - Text clean-up

enum TextCleaner {
    private static let ligatures: [Character: String] = [
        "\u{FB00}": "ff", "\u{FB01}": "fi", "\u{FB02}": "fl", "\u{FB03}": "ffi", "\u{FB04}": "ffl",
        "\u{FB05}": "st", "\u{FB06}": "st",
    ]

    static func clean(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        var lastWasSpace = false
        for character in text {
            if let replacement = ligatures[character] {
                out += replacement
                lastWasSpace = false
            } else if character.isWhitespace || character == "\u{0}" {
                if !lastWasSpace, !out.isEmpty { out.append(" ") }
                lastWasSpace = true
            } else {
                out.append(character)
                lastWasSpace = false
            }
        }
        while out.last == " " { out.removeLast() }
        return out
    }

    /// Appends a line to a paragraph, removing the hyphen of a word split across lines.
    static func append(_ line: String, to text: inout String) {
        if text.isEmpty { text = line; return }
        if text.last == "\u{00AD}" {
            text.removeLast()
            text += line
            return
        }
        if text.last == "-" || text.last == "\u{2010}" {
            let beforeHyphen = text.dropLast().last
            if let beforeHyphen, beforeHyphen.isLetter, beforeHyphen.isLowercase,
               let first = line.first, first.isLowercase {
                text.removeLast()
                text += line
                return
            }
            if let beforeHyphen, beforeHyphen.isLetter {
                // "self-" + "Aware" or "Nord-" + "Süd": keep the hyphen, no space.
                text += line
                return
            }
        }
        text += " " + line
    }

    static func endsSentence(_ text: String) -> Bool {
        guard let last = text.last else { return true }
        return ".!?:…\"”’»«)]".contains(last)
    }
}
