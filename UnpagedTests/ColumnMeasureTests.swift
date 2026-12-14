import XCTest
@testable import Unpaged

final class ColumnMeasureTests: XCTestCase {
    func testWordsAndWidthConvertBothWays() {
        XCTAssertEqual(ColumnMeasure.width(forWords: 12, averageWordWidth: 50), 600)
        XCTAssertEqual(ColumnMeasure.words(forWidth: 600, averageWordWidth: 50), 12)
        // A dragged width snaps to whole words.
        XCTAssertEqual(ColumnMeasure.words(forWidth: 630, averageWordWidth: 50), 13)
        XCTAssertEqual(ColumnMeasure.words(forWidth: 620, averageWordWidth: 50), 12)
    }

    func testWordsAreClampedToRangeAndAvailableWidth() {
        XCTAssertEqual(ColumnMeasure.words(forWidth: 10, averageWordWidth: 50), 5)
        XCTAssertEqual(ColumnMeasure.words(forWidth: 5000, averageWordWidth: 50), 30)
        XCTAssertEqual(ColumnMeasure.words(forWidth: 5000, averageWordWidth: 50, maxWidth: 820), 16)
        // Never fewer than the minimum, even in a very narrow window.
        XCTAssertEqual(ColumnMeasure.words(forWidth: 5000, averageWordWidth: 50, maxWidth: 100), 5)
    }

    func testAverageWordWidthIncludesTheSpace() {
        XCTAssertEqual(ColumnMeasure.wordCount(ColumnMeasure.sampleText), 28)
        XCTAssertEqual(ColumnMeasure.averageWordWidth(sampleWidth: 1400, wordCount: 28), 50)
    }

    @MainActor
    func testColumnWidthFollowsFontSize() {
        func style(size: Double, words: Double = 12) -> ReadingStyle {
            ReadingStyle(
                fontFamily: ReadingSettings.systemSerif, fontSize: size, lineSpacing: 1.45, paragraphSpacing: 0.7,
                wordsPerLine: words, margin: 48, alignment: .left, hyphenation: true, firstLineIndent: false, theme: .system
            )
        }
        let small = style(size: 14), large = style(size: 28)
        XCTAssertGreaterThan(small.averageWordWidth, 0)
        // Roughly proportional; optical sizes (New York) set large type a little tighter.
        XCTAssertTrue((1.8...2.1).contains(large.columnWidth / small.columnWidth), "\(large.columnWidth / small.columnWidth)")
        XCTAssertEqual(style(size: 19, words: 24).columnWidth / style(size: 19).columnWidth, 2, accuracy: 0.01)
        // 12 words at the default size sit in the usual 60 to 75 character measure.
        XCTAssertTrue((450...800).contains(style(size: 19).columnWidth), "\(style(size: 19).columnWidth)")
    }
}
