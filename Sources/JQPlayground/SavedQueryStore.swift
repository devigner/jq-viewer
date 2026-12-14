import Foundation
import SwiftUI

struct SavedQuery: Identifiable, Codable, Hashable {
    var id = UUID()
    var query: String
    var description: String
    var createdAt = Date()

    var title: String {
        let d = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return d.isEmpty ? "Untitled query" : d
    }
}

/// Persists saved queries as JSON in UserDefaults (works with or without App Sandbox).
@MainActor
final class SavedQueryStore: ObservableObject {
    @Published private(set) var queries: [SavedQuery] = []

    private let key = "savedQueries"
    private let defaults = UserDefaults.standard

    init() {
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([SavedQuery].self, from: data) {
            queries = decoded
        }
    }

    /// Saves a query. Saving the exact same query again updates its description instead of duplicating it.
    func save(query: String, description: String) {
        let description = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = queries.firstIndex(where: { $0.query == query }) {
            queries[i].description = description
        } else {
            queries.insert(SavedQuery(query: query, description: description), at: 0)
        }
        persist()
    }

    func update(_ item: SavedQuery) {
        guard let i = queries.firstIndex(where: { $0.id == item.id }) else { return }
        queries[i] = item
        persist()
    }

    func delete(_ item: SavedQuery) {
        queries.removeAll { $0.id == item.id }
        persist()
    }

    func existingDescription(for query: String) -> String? {
        queries.first { $0.query == query }?.description
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(queries) {
            defaults.set(data, forKey: key)
        }
    }
}
