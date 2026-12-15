# Release

How a Mac App Store build is made, and the texts App Store Connect asks for. The setup follows
slow-matter: automatic signing on team K5N2N9W94U, archive and upload from the command line.

## Once

1. `brew install xcodegen`.
2. In App Store Connect, Apps, New App: platform macOS, name Unpaged, primary language English,
   bundle id `com.unpaged.mac` (register it under Certificates, Identifiers & Profiles first if it is
   not offered; `-allowProvisioningUpdates` usually registers it on the first archive), SKU `unpaged-mac`.
3. Fill in the listing, App Privacy and age rating below.

## Each build

1. Raise `CURRENT_PROJECT_VERSION` in `project.yml`. A new `MARKETING_VERSION` only for a new store version.
2. `scripts/check.sh`, then `scripts/release.sh`. Or in Xcode: Product > Archive, then Distribute App > App Store Connect.
3. In App Store Connect, TestFlight: the build appears after processing (10 to 30 minutes). Add it to an internal group. TestFlight for Mac installs it on any Mac signed in with a tester's Apple Account.

The app declares no encryption beyond the system's (`ITSAppUsesNonExemptEncryption` false) and ships a
privacy manifest (`Unpaged/Resources/PrivacyInfo.xcprivacy`): no tracking, no data collected,
UserDefaults for its own settings and reading positions.

Builds so far:

- 1.0 (1), 2026-12-15, first TestFlight build: reflow, OCR, reading settings, words per line and draggable column edges.

## Store listing (draft)

**Name:** Unpaged

**Subtitle** (30 characters at most): PDFs that read like books

**Category:** Books. Secondary: Productivity.

**Promotional text** (170 at most):
Open a PDF and read it like an ebook: your font, your size, your column width. Everything stays on your Mac.

**Description:**

Unpaged turns PDFs into text you can actually read.

PDFs keep the page their author printed: small type, two columns, footnotes in the way, and a zoom that never quite fits your screen. Unpaged takes the text off the page and sets it again in a single, calm column, the way an ebook reader does.

Choose the font, the size, the line spacing, the column width and the margins. Read on white, sepia, dusk or black. Unpaged keeps the reading order, removes running headers and page numbers, joins hyphenated words and finds the headings, so a paper or a book reads from start to end without the page getting in the way.

Scanned PDFs work too. Pages without a text layer are read with Apple's text recognition, on your Mac.

Private by design. Unpaged has no network access at all: the app is sandboxed without the permission to connect to the internet. There are no accounts, no analytics and no tracking. Your PDFs and their text never leave your Mac.

- Reflows any PDF with a text layer, and scanned pages with on-device text recognition
- Fonts, size, line and paragraph spacing, margins, justification and hyphenation
- Set the line length in words per line, or drag the edges of the text
- Paper, sepia, dusk and night themes, or follow the system
- Contents from the PDF's outline or its headings
- Remembers where you stopped in every PDF
- Find, select and copy text
- Keyboard reading: space to page, Cmd-plus and Cmd-minus for size

Unpaged does not keep the original layout: tables, formulas and figures may not survive the reflow. Open the PDF in Preview when you need the page as printed.

**Keywords** (100 characters at most, comma separated):
pdf,reader,reflow,ebook,epub,reading,books,papers,ocr,dyslexia,font,large text,offline,private

**Support URL:** the GitHub repository (issues).
**Privacy policy URL:** `PRIVACY.md` in the repository, or a GitHub Pages page with the same text.
**Copyright:** 2026 (your name)

**Age rating questionnaire:** None for everything. No unrestricted web access, no user-generated content shared with others.

**App Privacy:** Data Not Collected.

**TestFlight, what to test:** Open a few PDFs you read anyway: a book, a scientific paper with two columns, a scanned document. Check that the text comes out in the right order, that headings look like headings, and that nothing important is missing. Try the text settings and themes.

**Notes for App Review:** No login. Open any PDF with File > Open. The app works fully offline and has no network entitlement by design.

## Privacy policy

See [PRIVACY.md](../PRIVACY.md).
