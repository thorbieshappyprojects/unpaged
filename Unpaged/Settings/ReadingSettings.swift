import AppKit
import SwiftUI

enum ReadingTheme: String, CaseIterable, Identifiable {
    case system, paper, sepia, dusk, night

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Automatic"
        case .paper: "Paper"
        case .sepia: "Sepia"
        case .dusk: "Dusk"
        case .night: "Night"
        }
    }

    var background: NSColor {
        switch self {
        case .system: .textBackgroundColor
        case .paper: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        case .sepia: NSColor(srgbRed: 0.976, green: 0.945, blue: 0.886, alpha: 1)
        case .dusk: NSColor(srgbRed: 0.173, green: 0.180, blue: 0.196, alpha: 1)
        case .night: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        }
    }

    var foreground: NSColor {
        switch self {
        case .system: .textColor
        case .paper: NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
        case .sepia: NSColor(srgbRed: 0.255, green: 0.200, blue: 0.137, alpha: 1)
        case .dusk: NSColor(srgbRed: 0.851, green: 0.839, blue: 0.812, alpha: 1)
        case .night: NSColor(srgbRed: 0.722, green: 0.710, blue: 0.690, alpha: 1)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .paper, .sepia: .light
        case .dusk, .night: .dark
        }
    }
}

enum TextAlignmentChoice: String, CaseIterable, Identifiable {
    case left, justified
    var id: String { rawValue }
    var title: String { self == .left ? "Left" : "Justified" }
}

/// The reader's typography, shared by all windows and kept in UserDefaults.
@MainActor
final class ReadingSettings: ObservableObject {
    static let shared = ReadingSettings()

    static let systemFont = "System"
    static let systemSerif = "New York"

    @Published var fontFamily: String { didSet { save(fontFamily, "fontFamily") } }
    @Published var fontSize: Double { didSet { save(fontSize, "fontSize") } }
    @Published var lineSpacing: Double { didSet { save(lineSpacing, "lineSpacing") } }
    @Published var paragraphSpacing: Double { didSet { save(paragraphSpacing, "paragraphSpacing") } }
    @Published var columnWidth: Double { didSet { save(columnWidth, "columnWidth") } }
    @Published var margin: Double { didSet { save(margin, "margin") } }
    @Published var alignment: TextAlignmentChoice { didSet { save(alignment.rawValue, "alignment") } }
    @Published var hyphenation: Bool { didSet { save(hyphenation, "hyphenation") } }
    @Published var firstLineIndent: Bool { didSet { save(firstLineIndent, "firstLineIndent") } }
    @Published var theme: ReadingTheme { didSet { save(theme.rawValue, "theme") } }

    static let fontSizeRange: ClosedRange<Double> = 11...40
    static let lineSpacingRange: ClosedRange<Double> = 1.0...2.2
    static let paragraphSpacingRange: ClosedRange<Double> = 0...2
    static let columnWidthRange: ClosedRange<Double> = 360...1200
    static let marginRange: ClosedRange<Double> = 8...160

    private let defaults = UserDefaults.standard

    private init() {
        let d = UserDefaults.standard
        fontFamily = d.string(forKey: "fontFamily") ?? Self.systemSerif
        fontSize = d.object(forKey: "fontSize") as? Double ?? 19
        lineSpacing = d.object(forKey: "lineSpacing") as? Double ?? 1.45
        paragraphSpacing = d.object(forKey: "paragraphSpacing") as? Double ?? 0.7
        columnWidth = d.object(forKey: "columnWidth") as? Double ?? 680
        margin = d.object(forKey: "margin") as? Double ?? 48
        alignment = TextAlignmentChoice(rawValue: d.string(forKey: "alignment") ?? "") ?? .left
        hyphenation = d.object(forKey: "hyphenation") as? Bool ?? true
        firstLineIndent = d.object(forKey: "firstLineIndent") as? Bool ?? false
        theme = ReadingTheme(rawValue: d.string(forKey: "theme") ?? "") ?? .system
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }

    func resetToDefaults() {
        fontFamily = Self.systemSerif
        fontSize = 19
        lineSpacing = 1.45
        paragraphSpacing = 0.7
        columnWidth = 680
        margin = 48
        alignment = .left
        hyphenation = true
        firstLineIndent = false
        theme = .system
    }

    func biggerText() { fontSize = min(Self.fontSizeRange.upperBound, fontSize + 1) }
    func smallerText() { fontSize = max(Self.fontSizeRange.lowerBound, fontSize - 1) }

    /// A value snapshot that the text view compares to know when to re-render.
    var style: ReadingStyle {
        ReadingStyle(
            fontFamily: fontFamily, fontSize: fontSize, lineSpacing: lineSpacing,
            paragraphSpacing: paragraphSpacing, columnWidth: columnWidth, margin: margin,
            alignment: alignment, hyphenation: hyphenation, firstLineIndent: firstLineIndent, theme: theme
        )
    }

    // MARK: - Fonts

    static let suggestedFamilies = [
        "Charter", "Iowan Old Style", "Palatino", "Georgia", "Baskerville", "Hoefler Text",
        "Avenir Next", "Helvetica Neue", "Optima", "Gill Sans",
    ]

    static var installedSuggestions: [String] {
        let installed = Set(NSFontManager.shared.availableFontFamilies)
        return suggestedFamilies.filter(installed.contains)
    }

    static var otherFamilies: [String] {
        let suggested = Set(suggestedFamilies)
        return NSFontManager.shared.availableFontFamilies
            .filter { !suggested.contains($0) && !$0.hasPrefix(".") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

struct ReadingStyle: Equatable {
    var fontFamily: String
    var fontSize: Double
    var lineSpacing: Double
    var paragraphSpacing: Double
    var columnWidth: Double
    var margin: Double
    var alignment: TextAlignmentChoice
    var hyphenation: Bool
    var firstLineIndent: Bool
    var theme: ReadingTheme

    /// Only these change the text itself; width, margins and theme colors are applied in place.
    var typographyKey: [AnyHashable] {
        [fontFamily, fontSize, lineSpacing, paragraphSpacing, alignment.rawValue, hyphenation, firstLineIndent, theme.rawValue]
    }

    func font(size: CGFloat, bold: Bool = false) -> NSFont {
        var font: NSFont
        switch fontFamily {
        case ReadingSettings.systemFont:
            font = .systemFont(ofSize: size)
        case ReadingSettings.systemSerif:
            let base = NSFont.systemFont(ofSize: size)
            font = base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? base
        default:
            font = NSFontManager.shared.font(withFamily: fontFamily, traits: [], weight: 5, size: size)
                ?? .systemFont(ofSize: size)
        }
        if bold {
            let descriptor = font.fontDescriptor.withSymbolicTraits(.bold)
            font = NSFont(descriptor: descriptor, size: size) ?? NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
        }
        return font
    }
}
