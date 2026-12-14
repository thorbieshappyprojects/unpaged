import SwiftUI

struct ReaderView: View {
    @StateObject private var model: ReaderModel
    @ObservedObject private var settings = ReadingSettings.shared
    @State private var showStyle = false
    @State private var showContents = false
    @State private var jumpToBlock: Int?

    init(file: PDFFile) {
        _model = StateObject(wrappedValue: ReaderModel(data: file.data))
    }

    var body: some View {
        content
            .frame(minWidth: 480, minHeight: 360)
            .background(Color(nsColor: settings.theme.background))
            .preferredColorScheme(settings.theme.colorScheme)
            .toolbar { toolbar }
            .onAppear { model.load() }
            .onDisappear { model.cancel() }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case let .loading(done, total):
            VStack(spacing: 12) {
                if total > 0 {
                    ProgressView(value: Double(done), total: Double(total))
                        .frame(width: 260)
                    Text("Reading page \(done) of \(total)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case let .failed(message):
            ContentUnavailableView("Cannot Read This PDF", systemImage: "doc.questionmark", description: Text(message))
        case let .ready(book):
            if book.isEmpty {
                ContentUnavailableView(
                    "No Text Found", systemImage: "doc.text.magnifyingglass",
                    description: Text("This PDF has no text that Unpaged could read, not even with text recognition.")
                )
            } else {
                ReaderTextView(book: book, bookID: model.id, style: settings.style, jumpToBlock: $jumpToBlock)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button { showContents.toggle() } label: { Label("Contents", systemImage: "list.bullet") }
                .help("Contents")
                .disabled((model.book?.outline.isEmpty ?? true))
                .popover(isPresented: $showContents, arrowEdge: .bottom) {
                    if let book = model.book {
                        ContentsList(outline: book.outline) { entry in
                            jumpToBlock = entry.blockIndex
                            showContents = false
                        }
                    }
                }
        }
        ToolbarItem(placement: .primaryAction) {
            Button { showStyle.toggle() } label: { Label("Text Style", systemImage: "textformat.size") }
                .help("Font, size, spacing and theme")
                .popover(isPresented: $showStyle, arrowEdge: .bottom) {
                    ReadingSettingsForm(settings: settings)
                        .frame(width: 400, height: 520)
                }
        }
    }
}

private struct ContentsList: View {
    let outline: [OutlineEntry]
    let select: (OutlineEntry) -> Void

    var body: some View {
        List(outline) { entry in
            Button { select(entry) } label: {
                Text(entry.title)
                    .lineLimit(2)
                    .padding(.leading, CGFloat(entry.level - 1) * 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(width: 320, height: 420)
    }
}
