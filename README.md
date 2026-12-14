# Unpaged

A Mac app that reads PDFs like an ebook. It takes the text out of the fixed page and reflows it
in the font, size, line spacing, column width, margins and theme you choose. The original layout
is not kept; the reading order is.

Everything happens on your Mac. The app is sandboxed, has no network entitlement, no accounts and
no analytics, so the text of your PDFs cannot leave the computer. Scanned pages are read with
Apple's on-device text recognition (Vision).

## Features

- Reflowed text with headings, joined paragraphs and undone end-of-line hyphenation
- Running headers, footers and page numbers removed
- Two-column pages read left column first, then right
- On-device OCR for scanned pages
- Font, size, line spacing, paragraph spacing, margins, alignment, hyphenation, first-line indent
- Column width in words per line, so it follows the font and size; drag either edge of the text to set it, double-click an edge for 12 words
- Themes: Automatic, Paper, Sepia, Dusk, Night
- Contents from the PDF's outline or from detected headings
- Remembers the reading position of every PDF
- Find (Cmd-F), select and copy; space and shift-space to page; Cmd-plus and Cmd-minus for text size

## Development

Requires macOS 14 or later, Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`). The Xcode project is generated from `project.yml` and not checked in.

```sh
xcodegen generate && open Unpaged.xcodeproj
scripts/check.sh      # build, unit tests, and a check that the app has no network entitlement
scripts/release.sh    # archive and upload to App Store Connect (see docs/RELEASE.md)
```

| Folder | Purpose |
| --- | --- |
| `Unpaged/Extraction` | PDFKit text, Vision OCR, and `Reflower`, the pure layout analysis (unit tested) |
| `Unpaged/Reader` | The reading view (an AppKit text view in a centered column) and rendering |
| `Unpaged/Settings` | Typography settings and the Settings window |
| `Unpaged/Model` | Book model, cache, reading positions, the PDF document type |

## Licence

MIT. See [LICENSE](LICENSE).
