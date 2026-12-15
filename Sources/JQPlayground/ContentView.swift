import SwiftUI
import AppKit

/// The main window: a tab bar with the selected tab's playground below it.
struct ContentView: View {
    @ObservedObject var tabs: TabStore

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(store: tabs)
            Divider()
            // No .id() here: the split position should survive switching tabs.
            PlaygroundView(model: tabs.selected, onCheckForJQ: tabs.checkForJQ)
        }
    }
}

private struct PlaygroundView: View {
    @ObservedObject var model: PlaygroundModel
    let onCheckForJQ: () -> Void
    @StateObject private var savedStore = SavedQueryStore()
    @State private var queryHeight: CGFloat = 28
    @State private var showSaveSheet = false
    @State private var showSavedList = false
    @State private var showingMissing = false   // keeps the jq help visible while re-checking

    private let minQueryHeight: CGFloat = 28
    private let maxQueryHeight: CGFloat = 240

    var body: some View {
        HSplitView {
            // MARK: Form
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel("jq query")
                CodeTextView(text: $model.query, focusesOnAppear: true, onHeightChange: { queryHeight = $0 })
                    .id(model.id)   // fresh editor per tab: no shared undo, selection or scroll
                    .frame(height: min(max(queryHeight, minQueryHeight), maxQueryHeight))
                    .editorChrome()
                    .animation(.easeOut(duration: 0.12), value: queryHeight)

                HStack(spacing: 14) {
                    Toggle("Raw (-r)", isOn: $model.rawOutput)
                    Toggle("Compact (-c)", isOn: $model.compact)
                    Toggle("Slurp (-s)", isOn: $model.slurp)
                    Toggle("Sort keys (-S)", isOn: $model.sortKeys)
                }
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .padding(.bottom, 4)

                HStack {
                    SectionLabel("JSON input")
                    Spacer()
                    Button("Format") { model.formatInput() }
                        .controlSize(.small)
                        .help("Pretty-print the JSON input")
                }
                CodeTextView(text: $model.json, syntax: .json)
                    .id(model.id)
                    .editorChrome()
            }
            .padding(12)
            .frame(minWidth: 340, idealWidth: 480)

            // MARK: Viewer
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionLabel(model.isError ? "Error" : "Result")
                        .foregroundStyle(model.isError ? Color.red : Color.secondary)
                    if model.isRunning {
                        ProgressView()
                            .controlSize(.mini)
                            .frame(width: 12, height: 12)
                    }
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(model.output, forType: .string)
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                    .controlSize(.small)
                    .disabled(model.output.isEmpty)
                }
                CodeTextView(
                    text: .constant(model.output),
                    isEditable: false,
                    textColor: model.isError ? .systemRed : .textColor,
                    syntax: model.isError ? .plain : .json
                )
                .id(model.id)
                .editorChrome(tint: model.isError ? .red : nil)
            }
            .padding(12)
            .frame(minWidth: 340, idealWidth: 480)
        }
        .frame(minWidth: 760, minHeight: 480)
        .overlay {
            if model.jqStatus == .missing || (model.jqStatus == .checking && showingMissing) {
                JQMissingView(isChecking: model.jqStatus == .checking) {
                    onCheckForJQ()
                }
                .onAppear { showingMissing = true }
            }
        }
        .onChange(of: model.jqStatus) { status in
            if case .found = status { showingMissing = false }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showSaveSheet = true
                } label: {
                    Label("Save Query", systemImage: "bookmark")
                }
                .help("Save the current query (⌘S)")
                .keyboardShortcut("s", modifiers: .command)
                .disabled(model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    showSavedList.toggle()
                } label: {
                    Label("Saved Queries", systemImage: "list.bullet.rectangle")
                }
                .help("Show saved queries (⌘O)")
                .keyboardShortcut("o", modifiers: .command)
                .popover(isPresented: $showSavedList, arrowEdge: .bottom) {
                    SavedQueriesList(store: savedStore) { item in
                        model.query = item.query
                        showSavedList = false
                    }
                }
            }
        }
        .sheet(isPresented: $showSaveSheet) {
            SaveQuerySheet(
                title: "Save Query",
                query: model.query,
                description: savedStore.existingDescription(for: model.query) ?? ""
            ) { query, description in
                savedStore.save(query: query, description: description)
            }
        }
    }
}

private struct SectionLabel: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}

private extension View {
    func editorChrome(tint: Color? = nil) -> some View {
        self
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(tint?.opacity(0.6) ?? Color(nsColor: .separatorColor), lineWidth: 1)
            )
    }
}
