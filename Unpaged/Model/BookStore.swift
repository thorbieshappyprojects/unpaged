import CryptoKit
import Foundation

/// Keeps reflowed books and reading positions on this Mac, inside the app's sandbox container.
/// Books are cached by the SHA-256 of the PDF, so reopening a file is instant and the same file
/// at another path keeps its reading position.
enum BookStore {
    static func identifier(for data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static var cacheDirectory: URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let directory = caches.appendingPathComponent("Books", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static func cacheURL(_ id: String) -> URL? {
        cacheDirectory?.appendingPathComponent("\(id).json")
    }

    static func cachedBook(_ id: String) -> Book? {
        guard let url = cacheURL(id), let data = try? Data(contentsOf: url),
              let book = try? JSONDecoder().decode(Book.self, from: data),
              book.formatVersion == Book.formatVersion else { return nil }
        return book
    }

    static func save(_ book: Book, id: String) {
        guard let url = cacheURL(id), let data = try? JSONEncoder().encode(book) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func clearCache() {
        guard let directory = cacheDirectory else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Reading position

    private static func positionKey(_ id: String) -> String { "position.\(id)" }

    static func position(_ id: String) -> Int {
        UserDefaults.standard.integer(forKey: positionKey(id))
    }

    static func setPosition(_ position: Int, id: String) {
        UserDefaults.standard.set(position, forKey: positionKey(id))
    }
}
