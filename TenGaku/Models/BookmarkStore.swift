import Foundation
import Combine
import SwiftUI

/// A single bookmarked word, carrying the level it came from so the
/// bookmark page can show level + difficulty on the card.
struct BookmarkedWord: Codable, Identifiable {
    let level: String
    let item: VocabularyItem

    var id: String { "\(level)-\(item.id)" }
}

/// Shared, persisted store of bookmarked words.
final class BookmarkStore: ObservableObject {
    @Published private(set) var words: [BookmarkedWord] = []

    private let key = "bookmarkedWords"

    init() {
        load()
    }

    func isBookmarked(_ word: BookmarkedWord) -> Bool {
        words.contains { $0.id == word.id }
    }

    func toggle(_ word: BookmarkedWord) {
        if let index = words.firstIndex(where: { $0.id == word.id }) {
            words.remove(at: index)
        } else {
            words.append(word)
        }
        save()
    }

    func removeAll() {
        words = []
        save()
    }

    /// Re-reads from persistent storage (used after a backup restore).
    func reload() {
        load()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(words) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let decoded = try? JSONDecoder().decode([BookmarkedWord].self, from: data)
        else {
            return
        }
        words = decoded
    }
}
