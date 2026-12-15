import Foundation
import SwiftUI

/// Owns the open tabs and remembers their order and the selection between launches.
/// The contents of each tab are persisted by its `PlaygroundModel`.
@MainActor
final class TabStore: ObservableObject {
    @Published private(set) var tabs: [PlaygroundModel]
    @Published var selectedID: UUID { didSet { persist() } }

    private static let tabIDsKey = "tabIDs"
    private static let selectedIDKey = "selectedTabID"
    private let defaults = UserDefaults.standard

    var selected: PlaygroundModel {
        tabs.first { selectedID == $0.id } ?? tabs[0]
    }

    var hasMultipleTabs: Bool { 1 < tabs.count }

    init() {
        let defaults = UserDefaults.standard
        let restored = (defaults.stringArray(forKey: Self.tabIDsKey) ?? [])
            .compactMap(UUID.init(uuidString:))
            .compactMap(PlaygroundModel.restore(id:))
        let tabs = true == restored.isEmpty ? [PlaygroundModel.initial()] : restored
        let savedID = defaults.string(forKey: Self.selectedIDKey).flatMap(UUID.init(uuidString:))

        self.tabs = tabs
        self.selectedID = tabs.first { savedID == $0.id }?.id ?? tabs[0].id
        persist()
    }

    /// Opens an empty tab next to the current one and selects it.
    func addTab() {
        let tab = PlaygroundModel(contents: .init())
        tabs.insert(tab, at: selectedIndex + 1)
        selectedID = tab.id
    }

    /// Closes a tab and discards its contents. The last remaining tab can't be closed.
    func close(_ tab: PlaygroundModel) {
        guard true == hasMultipleTabs,
              let index = tabs.firstIndex(where: { tab.id == $0.id }) else { return }
        let wasSelected = tab.id == selectedID
        tabs.remove(at: index)
        tab.discard()

        guard true == wasSelected else {
            persist()
            return
        }
        selectedID = tabs[min(index, tabs.count - 1)].id
    }

    /// Moves the selection by `offset` tabs, wrapping around at both ends.
    func selectTab(offset: Int) {
        selectedID = tabs[(selectedIndex + offset + tabs.count) % tabs.count].id
    }

    /// Every tab tracks jq itself, so a re-check has to reach all of them.
    func checkForJQ() {
        tabs.forEach { $0.checkForJQ() }
    }

    private var selectedIndex: Int {
        tabs.firstIndex { selectedID == $0.id } ?? 0
    }

    private func persist() {
        defaults.set(tabs.map(\.id.uuidString), forKey: Self.tabIDsKey)
        defaults.set(selectedID.uuidString, forKey: Self.selectedIDKey)
    }
}
