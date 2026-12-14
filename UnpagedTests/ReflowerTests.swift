import XCTest
@testable import Unpaged

final class ReflowerTests: XCTestCase {
    private let pageSize = CGSize(width: 600, height: 800)

    /// A body line at a given line number, 14 pt apart, starting near the top.
    private func line(_ text: String, row: Int, x: CGFloat = 50, width: CGFloat = 500, size: CGFloat = 11, top: CGFloat = 700) -> TextLine {
        TextLine(text: text, rect: CGRect(x: x, y: top - CGFloat(row) * 14, width: width, height: size), fontSize: size)
    }

    func testJoinsLinesAndRemovesHyphenation() {
        let page = PageLines(index: 0, size: pageSize, lines: [
            line("The quick brown fox jumps over the la-", row: 0),
            line("zy dog and keeps running far away", row: 1),
            line("into the woods.", row: 2, width: 120),
        ])
        let blocks = Reflower().reflow([page])
        XCTAssertEqual(blocks.map(\.text), ["The quick brown fox jumps over the lazy dog and keeps running far away into the woods."])
    }

    func testKeepsHyphenBeforeCapital() {
        var text = "the North-"
        TextCleaner.append("South divide", to: &text)
        XCTAssertEqual(text, "the North-South divide")
    }

    func testSplitsParagraphsOnShortLastLineAndIndent() {
        let page = PageLines(index: 0, size: pageSize, lines: [
            line("First paragraph runs across the whole width of the", row: 0),
            line("column and ends here.", row: 1, width: 150),
            line("Second paragraph is indented on its first line and", row: 2, x: 70, width: 480),
            line("continues on the next one.", row: 3, width: 180),
        ])
        let blocks = Reflower().reflow([page])
        XCTAssertEqual(blocks.count, 2)
        XCTAssertTrue(blocks[1].text.hasPrefix("Second paragraph"))
    }

    func testDetectsHeadingsBySize() {
        let page = PageLines(index: 0, size: pageSize, lines: [
            TextLine(text: "Chapter One", rect: CGRect(x: 50, y: 720, width: 200, height: 22), fontSize: 22),
            line("Body text that is long enough to be the most common size here.", row: 2),
            line("More body text, still at the body size, ending the paragraph.", row: 3),
        ])
        let blocks = Reflower().reflow([page])
        XCTAssertEqual(blocks.first?.kind, .heading1)
        XCTAssertEqual(blocks.first?.text, "Chapter One")
        XCTAssertEqual(blocks.last?.kind, .paragraph)
    }

    func testRemovesRunningHeadersAndPageNumbers() {
        let pages = (0..<8).map { index in
            PageLines(index: index, size: pageSize, lines: [
                TextLine(text: "A Book Title", rect: CGRect(x: 250, y: 770, width: 100, height: 9), fontSize: 9),
                line("Page \(index) body text that ends with a full stop.", row: 0),
                TextLine(text: "\(index + 1)", rect: CGRect(x: 295, y: 20, width: 10, height: 9), fontSize: 9),
            ])
        }
        let text = Reflower().reflow(pages).map(\.text).joined(separator: "\n")
        XCTAssertFalse(text.contains("A Book Title"))
        XCTAssertFalse(text.contains("\n1\n"))
        XCTAssertTrue(text.contains("Page 7 body text"))
    }

    func testContinuesParagraphAcrossPages() {
        let pages = [
            PageLines(index: 0, size: pageSize, lines: [line("A sentence that does not end on this", row: 0)]),
            PageLines(index: 1, size: pageSize, lines: [line("page but on the next one.", row: 0)]),
        ]
        let blocks = Reflower().reflow(pages)
        XCTAssertEqual(blocks.map(\.text), ["A sentence that does not end on this page but on the next one."])
    }

    func testReadsTwoColumnsLeftThenRight() {
        var lines: [TextLine] = []
        for row in 0..<6 {
            lines.append(line("left \(row) words continue", row: row, x: 50, width: 230))
            lines.append(line("right \(row) words continue", row: row, x: 320, width: 230))
        }
        let segments = Reflower.readingOrder(lines)
        XCTAssertEqual(segments.count, 2)
        XCTAssertTrue(segments[0].allSatisfy { $0.text.hasPrefix("left") })
        XCTAssertTrue(segments[1].allSatisfy { $0.text.hasPrefix("right") })
    }

    func testPageNumberPattern() {
        XCTAssertTrue(Reflower.isPageNumber("12"))
        XCTAssertTrue(Reflower.isPageNumber("— 12 —"))
        XCTAssertTrue(Reflower.isPageNumber("Page 3 of 10"))
        XCTAssertTrue(Reflower.isPageNumber("xiv"))
        XCTAssertFalse(Reflower.isPageNumber("12 Angry Men"))
    }

    func testLigaturesAndSpacing() {
        XCTAssertEqual(TextCleaner.clean("ﬁnd  the   ﬂow "), "find the flow")
    }
}
