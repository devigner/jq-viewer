import Foundation
import SwiftUI

/// The state of a single tab: its query, input, options and latest result.
@MainActor
final class PlaygroundModel: ObservableObject, Identifiable {
    /// The part of a tab that is remembered between launches.
    struct Contents: Codable {
        var query = ""
        var json = ""
        var rawOutput = false
        var compact = false
        var slurp = false
        var sortKeys = false
    }

    let id: UUID

    @Published var query: String { didSet { schedule() } }
    @Published var json: String { didSet { schedule() } }

    @Published var rawOutput: Bool { didSet { schedule() } }
    @Published var compact: Bool { didSet { schedule() } }
    @Published var slurp: Bool { didSet { schedule() } }
    @Published var sortKeys: Bool { didSet { schedule() } }

    @Published private(set) var output = ""
    @Published private(set) var isError = false
    @Published private(set) var isRunning = false

    enum JQStatus: Equatable {
        case checking
        case found(URL)
        case missing
    }
    @Published private(set) var jqStatus: JQStatus = .checking

    private var task: Task<Void, Never>?
    private let defaults = UserDefaults.standard

    static let sampleJSON = """
    {
      "users": [
        { "name": "Ada", "age": 36, "tags": ["math", "engines"] },
        { "name": "Linus", "age": 28, "tags": ["kernels"] },
        { "name": "Grace", "age": 45, "tags": ["compilers", "navy"] }
      ]
    }
    """

    /// Tab label: the first non-empty line of the query.
    var title: String {
        query.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { false == $0.isEmpty } ?? "New Tab"
    }

    init(id: UUID = UUID(), contents: Contents) {
        self.id = id
        query = contents.query
        json = contents.json
        rawOutput = contents.rawOutput
        compact = contents.compact
        slurp = contents.slurp
        sortKeys = contents.sortKeys
        save()
        checkForJQ()
    }

    /// The first tab: whatever a version without tabs stored last, or the sample.
    static func initial() -> PlaygroundModel {
        let defaults = UserDefaults.standard
        return PlaygroundModel(contents: Contents(
            query: defaults.string(forKey: "query") ?? ".users[] | select(.age > 30) | .name",
            json: defaults.string(forKey: "json") ?? sampleJSON
        ))
    }

    /// Recreates a tab from an earlier launch, or nil if nothing usable was stored for it.
    static func restore(id: UUID) -> PlaygroundModel? {
        guard let data = UserDefaults.standard.data(forKey: storageKey(for: id)),
              let contents = try? JSONDecoder().decode(Contents.self, from: data) else { return nil }
        return PlaygroundModel(id: id, contents: contents)
    }

    /// Stops pending work and forgets the stored contents. Call when the tab is closed.
    func discard() {
        task?.cancel()
        defaults.removeObject(forKey: Self.storageKey(for: id))
    }

    private static func storageKey(for id: UUID) -> String { "tab.\(id.uuidString)" }

    private func save() {
        let contents = Contents(
            query: query, json: json,
            rawOutput: rawOutput, compact: compact, slurp: slurp, sortKeys: sortKeys
        )
        guard let data = try? JSONEncoder().encode(contents) else { return }
        defaults.set(data, forKey: Self.storageKey(for: id))
    }

    /// Detects jq; re-runs the current query once it's found.
    func checkForJQ() {
        jqStatus = .checking
        Task {
            if let url = await JQRunner.detect() {
                jqStatus = .found(url)
                schedule()
            } else {
                jqStatus = .missing
            }
        }
    }

    private var options: [String] {
        var o: [String] = []
        if rawOutput { o.append("-r") }
        if compact { o.append("-c") }
        if slurp { o.append("-s") }
        if sortKeys { o.append("-S") }
        return o
    }

    /// Debounced re-run of jq whenever the query, input or options change.
    func schedule() {
        task?.cancel()
        guard case .found = jqStatus else { return }
        let query = self.query, json = self.json, options = self.options
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled, let self else { return }
            self.save()
            self.isRunning = true
            let result = await JQRunner.run(query: query, input: json, options: options)
            guard !Task.isCancelled else { return }
            self.output = result.output
            self.isError = result.isError
            self.isRunning = false
        }
    }

    func formatInput() {
        Task {
            let r = await JQRunner.run(query: ".", input: json, options: [])
            if !r.isError { json = r.output.trimmingCharacters(in: .newlines) }
        }
    }
}
