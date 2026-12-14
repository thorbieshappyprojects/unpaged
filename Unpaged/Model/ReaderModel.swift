import Foundation

@MainActor
final class ReaderModel: ObservableObject {
    enum State {
        case loading(done: Int, total: Int)
        case ready(Book)
        case failed(String)
    }

    @Published private(set) var state: State = .loading(done: 0, total: 0)
    let id: String
    private let data: Data
    private var task: Task<Void, Never>?
    private var extraction: Task<Book, Error>?

    init(data: Data) {
        self.data = data
        self.id = BookStore.identifier(for: data)
    }

    var book: Book? {
        if case let .ready(book) = state { return book }
        return nil
    }

    func load() {
        guard task == nil else { return }
        if let cached = BookStore.cachedBook(id) {
            state = .ready(cached)
            return
        }
        let data = data
        let id = id
        let report: @Sendable (Int, Int) -> Void = { [weak self] done, total in
            Task { @MainActor in
                guard let self, case .loading = self.state else { return }
                self.state = .loading(done: done, total: total)
            }
        }
        let work = Task.detached(priority: .userInitiated) {
            try PDFTextExtractor().extract(data: data, progress: report)
        }
        extraction = work
        task = Task { [weak self] in
            do {
                let book = try await work.value
                BookStore.save(book, id: id)
                self?.state = .ready(book)
            } catch is CancellationError {
                return
            } catch {
                self?.state = .failed(error.localizedDescription)
            }
        }
    }

    func cancel() {
        extraction?.cancel()
        task?.cancel()
    }
}
