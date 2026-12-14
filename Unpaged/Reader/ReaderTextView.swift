import AppKit
import SwiftUI

/// A read-only text view that keeps its text in a centered column of a set width.
final class ColumnTextView: NSTextView {
    var columnWidth: CGFloat = 680 { didSet { updateInsets() } }
    var margin: CGFloat = 48 { didSet { updateInsets() } }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateInsets()
    }

    func updateInsets() {
        let horizontal = max(margin, ((bounds.width - columnWidth) / 2).rounded(.down))
        let inset = NSSize(width: horizontal, height: margin)
        if textContainerInset != inset { textContainerInset = inset }
    }

    /// Reading keys: space and shift-space page, arrows scroll, instead of moving a caret.
    override func keyDown(with event: NSEvent) {
        let shift = event.modifierFlags.contains(.shift)
        switch event.keyCode {
        case 49: shift ? scrollPageUp(nil) : scrollPageDown(nil) // space
        case 121: scrollPageDown(nil) // page down
        case 116: scrollPageUp(nil) // page up
        case 125: scrollLines(3) // down arrow
        case 126: scrollLines(-3) // up arrow
        case 115: scrollToBeginningOfDocument(nil) // home
        case 119: scrollToEndOfDocument(nil) // end
        default: super.keyDown(with: event)
        }
    }

    private func scrollLines(_ count: CGFloat) {
        guard let clip = enclosingScrollView?.contentView else { return }
        let step = (font?.pointSize ?? 18) * 1.5 * count
        var origin = clip.bounds.origin
        origin.y = max(0, min(origin.y + step, bounds.height - clip.bounds.height))
        clip.scroll(to: origin)
        enclosingScrollView?.reflectScrolledClipView(clip)
    }
}

/// The book text, in an AppKit text view: fast for whole books, with selection, copy, Find
/// (Cmd-F), hyphenation and justification.
struct ReaderTextView: NSViewRepresentable {
    let book: Book
    let bookID: String
    let style: ReadingStyle
    @Binding var jumpToBlock: Int?

    func makeCoordinator() -> Coordinator { Coordinator(bookID: bookID) }

    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        layout.allowsNonContiguousLayout = true
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)

        let textView = ColumnTextView(frame: .zero, textContainer: container)
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.setAccessibilityLabel("Book text")

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.documentView = textView
        textView.frame = NSRect(origin: .zero, size: scrollView.contentSize)

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator, selector: #selector(Coordinator.didScroll(_:)),
            name: NSView.boundsDidChangeNotification, object: scrollView.contentView
        )
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        guard let textView = coordinator.textView else { return }

        let firstRender = coordinator.renderedKey == nil
        if coordinator.renderedKey != style.typographyKey {
            let anchor = firstRender ? BookStore.position(bookID) : coordinator.topCharacter()
            let output = BookRenderer.render(book, style: style)
            coordinator.blockStarts = output.blockStarts
            coordinator.isRestoring = true
            textView.textStorage?.setAttributedString(output.text)
            coordinator.renderedKey = style.typographyKey
            applyLayout(textView, scrollView)
            DispatchQueue.main.async {
                coordinator.scroll(toCharacter: anchor)
                coordinator.isRestoring = false
                if firstRender { textView.window?.makeFirstResponder(textView) }
            }
        } else if textView.columnWidth != CGFloat(style.columnWidth) || textView.margin != CGFloat(style.margin) {
            let anchor = coordinator.topCharacter()
            applyLayout(textView, scrollView)
            DispatchQueue.main.async { coordinator.scroll(toCharacter: anchor) }
        } else {
            applyLayout(textView, scrollView)
        }

        if let block = jumpToBlock {
            DispatchQueue.main.async {
                if block < coordinator.blockStarts.count {
                    coordinator.scroll(toCharacter: coordinator.blockStarts[block])
                }
                jumpToBlock = nil
            }
        }
    }

    private func applyLayout(_ textView: ColumnTextView, _ scrollView: NSScrollView) {
        textView.columnWidth = CGFloat(style.columnWidth)
        textView.margin = CGFloat(style.margin)
        textView.backgroundColor = style.theme.background
        scrollView.backgroundColor = style.theme.background
        textView.selectedTextAttributes = [.backgroundColor: NSColor.selectedTextBackgroundColor]
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        coordinator.savePosition()
        NotificationCenter.default.removeObserver(coordinator)
    }

    @MainActor
    final class Coordinator: NSObject {
        let bookID: String
        weak var textView: ColumnTextView?
        var renderedKey: [AnyHashable]?
        var blockStarts: [Int] = []
        var isRestoring = false
        private var saveWork: DispatchWorkItem?

        init(bookID: String) { self.bookID = bookID }

        @objc func didScroll(_ notification: Notification) {
            guard !isRestoring else { return }
            saveWork?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.savePosition() }
            saveWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
        }

        func savePosition() {
            guard renderedKey != nil else { return }
            BookStore.setPosition(topCharacter(), id: bookID)
        }

        /// The first character visible at the top of the window.
        func topCharacter() -> Int {
            guard let textView, let layout = textView.layoutManager, let container = textView.textContainer,
                  let clip = textView.enclosingScrollView?.contentView, layout.numberOfGlyphs > 0 else { return 0 }
            let y = max(0, clip.bounds.minY - textView.textContainerOrigin.y + 2)
            let point = NSPoint(x: 1, y: y)
            let glyph = layout.glyphIndex(for: point, in: container)
            return layout.characterIndexForGlyph(at: glyph)
        }

        func scroll(toCharacter character: Int) {
            guard let textView, let layout = textView.layoutManager,
                  let storage = textView.textStorage, storage.length > 0 else { return }
            let index = min(max(0, character), storage.length - 1)
            let glyphs = layout.glyphRange(forCharacterRange: NSRange(location: index, length: 1), actualCharacterRange: nil)
            layout.ensureLayout(forGlyphRange: NSRange(location: 0, length: NSMaxRange(glyphs)))
            let rect = layout.lineFragmentRect(forGlyphAt: glyphs.location, effectiveRange: nil)
            let y = index == 0 ? 0 : rect.minY + textView.textContainerOrigin.y
            textView.scroll(NSPoint(x: 0, y: y))
        }
    }
}
