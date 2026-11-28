import Foundation
import Combine
import SwiftUI

/// A single bookmarked grammar point, carrying the level it came from.
struct BookmarkedGrammar: Codable, Identifiable {
    let level: String
    let item: GrammarItem

    var id: String { "\(level)-\(item.id)" }
}

/// Shared, persisted store of bookmarked grammar points.
final class GrammarBookmarkStore: ObservableObject {
    @Published private(set) var points: [BookmarkedGrammar] = []

    private let key = "bookmarkedGrammar"

    init() {
        load()
    }

    func isBookmarked(_ point: BookmarkedGrammar) -> Bool {
        points.contains { $0.id == point.id }
    }

    func toggle(_ point: BookmarkedGrammar) {
        if let index = points.firstIndex(where: { $0.id == point.id }) {
            points.remove(at: index)
        } else {
            points.append(point)
        }
        save()
    }

    func removeAll() {
        points = []
        save()
    }

    /// Re-reads from persistent storage (used after a backup restore).
    func reload() {
        load()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(points) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let decoded = try? JSONDecoder().decode([BookmarkedGrammar].self, from: data)
        else {
            return
        }
        points = decoded
    }
}
