import Foundation
import SwiftUI

@MainActor
final class PlaygroundModel: ObservableObject {
    @Published var query: String { didSet { schedule() } }
    @Published var json: String { didSet { schedule() } }

    @Published var rawOutput = false { didSet { schedule() } }
    @Published var compact = false { didSet { schedule() } }
    @Published var slurp = false { didSet { schedule() } }
    @Published var sortKeys = false { didSet { schedule() } }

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

    init() {
        query = defaults.string(forKey: "query") ?? ".users[] | select(.age > 30) | .name"
        json = defaults.string(forKey: "json") ?? Self.sampleJSON
        checkForJQ()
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
            self.defaults.set(query, forKey: "query")
            self.defaults.set(json, forKey: "json")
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
