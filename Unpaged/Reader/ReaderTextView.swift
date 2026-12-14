import AppKit
import SwiftUI

/// A read-only text view that keeps its text in a centered column of a set width.
/// Either edge of the column can be dragged to make it narrower or wider, in whole words per line.
final class ColumnTextView: NSTextView {
    var columnWidth: CGFloat = 680 { didSet { updateInsets() } }
    var margin: CGFloat = 48 { didSet { updateInsets() } }
    /// The average word width of the body font, to turn a dragged width into words per line.
    var averageWordWidth: CGFloat = 50
    /// Called with the new words per line while an edge is dragged.
    var onWordsPerLineChange: ((Double) -> Void)?
    /// Runs a change of the column width while keeping the first visible character at the top.
    var keepingTopCharacter: ((() -> Void) -> Void)?

    private let edgeTolerance: CGFloat = 6
    private var isNearEdge = false { didSet { if isNearEdge != oldValue { updateGuides() } } }
    private var isDraggingEdge = false { didSet { if isDraggingEdge != oldValue { updateGuides() } } }
    private var edgeTrackingArea: NSTrackingArea?
    /// Thin lines at the column edges, shown while the pointer is near an edge or drags it.
    /// They sit on the scroll view, above the text, so they stay put while the text scrolls.
    private lazy var guides = [GuideLine(), GuideLine()]

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateInsets()
    }

    func updateInsets() {
        let horizontal = max(margin, ((bounds.width - columnWidth) / 2).rounded(.down))
        let inset = NSSize(width: horizontal, height: margin)
        if textContainerInset != inset {
            textContainerInset = inset
            window?.invalidateCursorRects(for: self)
            updateGuides()
        }
    }

    // MARK: - Draggable column edges

    /// Blank space the text container keeps on each side of its lines.
    private var padding: CGFloat { textContainer?.lineFragmentPadding ?? 0 }
    /// Where the text visibly starts and ends: the container inset plus the line padding.
    private var leftEdge: CGFloat { textContainerInset.width + padding }
    private var rightEdge: CGFloat { bounds.width - textContainerInset.width - padding }

    private func isNearEdge(_ point: NSPoint) -> Bool {
        abs(point.x - leftEdge) <= edgeTolerance || abs(point.x - rightEdge) <= edgeTolerance
    }

    private func edgeRects(in rect: NSRect) -> [NSRect] {
        [leftEdge, rightEdge].map {
            NSRect(x: $0 - edgeTolerance, y: rect.minY, width: edgeTolerance * 2, height: rect.height)
        }
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        for rect in edgeRects(in: visibleRect) { addCursorRect(rect, cursor: .resizeLeftRight) }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let edgeTrackingArea { removeTrackingArea(edgeTrackingArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self, userInfo: nil
        )
        addTrackingArea(area)
        edgeTrackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        let near = isNearEdge(convert(event.locationInWindow, from: nil))
        isNearEdge = near
        if near {
            NSCursor.resizeLeftRight.set()
        } else {
            super.mouseMoved(with: event)
        }
    }

    override func mouseExited(with event: NSEvent) {
        isNearEdge = false
        super.mouseExited(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        guard isNearEdge(convert(event.locationInWindow, from: nil)) else {
            super.mouseDown(with: event)
            return
        }
        if event.clickCount == 2 {
            setWordsPerLine(ColumnMeasure.defaultWords)
            return
        }
        isDraggingEdge = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDraggingEdge else { return super.mouseDragged(with: event) }
        NSCursor.resizeLeftRight.set()
        let point = convert(event.locationInWindow, from: nil)
        let width = 2 * abs(point.x - bounds.midX) + 2 * padding
        let words = ColumnMeasure.words(
            forWidth: width, averageWordWidth: averageWordWidth, maxWidth: bounds.width - 2 * margin
        )
        setWordsPerLine(words)
    }

    override func mouseUp(with event: NSEvent) {
        guard isDraggingEdge else { return super.mouseUp(with: event) }
        isDraggingEdge = false
        isNearEdge = isNearEdge(convert(event.locationInWindow, from: nil))
    }

    private func setWordsPerLine(_ words: Double) {
        let width = ColumnMeasure.width(forWords: words, averageWordWidth: averageWordWidth)
        if width != columnWidth {
            if let keepingTopCharacter {
                keepingTopCharacter { self.columnWidth = width }
            } else {
                columnWidth = width
            }
        }
        onWordsPerLineChange?(words)
    }

    private func updateGuides() {
        let visible = isNearEdge || isDraggingEdge
        guard let scrollView = enclosingScrollView else { return }
        for (guide, x) in zip(guides, [leftEdge, rightEdge]) {
            if guide.superview !== scrollView { scrollView.addSubview(guide) }
            let point = convert(NSPoint(x: x, y: 0), to: scrollView)
            guide.frame = NSRect(x: point.x.rounded(.down), y: 0, width: 1, height: scrollView.bounds.height)
            guide.isHidden = !visible
        }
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

/// A one-point line in the tertiary label color.
private final class GuideLine: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        isHidden = true
        autoresizingMask = [.height]
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.backgroundColor = NSColor.tertiaryLabelColor.cgColor }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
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
        textView.onWordsPerLineChange = { words in
            if ReadingSettings.shared.wordsPerLine != words { ReadingSettings.shared.wordsPerLine = words }
        }
        textView.keepingTopCharacter = { [weak coordinator = context.coordinator] change in
            let anchor = coordinator?.topCharacter() ?? 0
            change()
            coordinator?.scroll(toCharacter: anchor)
        }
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
        } else if textView.columnWidth != style.columnWidth || textView.margin != CGFloat(style.margin) {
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
        textView.averageWordWidth = style.averageWordWidth
        textView.columnWidth = style.columnWidth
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
