import Foundation
import Combine
import SwiftUI

/// A single bookmarked kanji, carrying the level it came from.
struct BookmarkedKanji: Codable, Identifiable {
    let level: String
    let item: KanjiItem

    var id: String { "\(level)-\(item.id)" }
}

/// Shared, persisted store of bookmarked kanji.
final class KanjiBookmarkStore: ObservableObject {
    @Published private(set) var characters: [BookmarkedKanji] = []

    private let key = "bookmarkedKanji"

    init() {
        load()
    }

    func isBookmarked(_ character: BookmarkedKanji) -> Bool {
        characters.contains { $0.id == character.id }
    }

    func toggle(_ character: BookmarkedKanji) {
        if let index = characters.firstIndex(where: { $0.id == character.id }) {
            characters.remove(at: index)
        } else {
            characters.append(character)
        }
        save()
    }

    func removeAll() {
        characters = []
        save()
    }

    /// Re-reads from persistent storage (used after a backup restore).
    func reload() {
        load()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(characters) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let decoded = try? JSONDecoder().decode([BookmarkedKanji].self, from: data)
        else {
            return
        }
        characters = decoded
    }
}
