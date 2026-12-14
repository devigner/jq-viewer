import SwiftUI

/// Sheet for saving the current query with an optional description.
/// Also used to edit an existing saved query.
struct SaveQuerySheet: View {
    let title: String
    @State var query: String
    @State var description: String
    let onSave: (_ query: String, _ description: String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("Query").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                CodeTextView(text: $query)
                    .frame(minHeight: 60, maxHeight: 140)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Description (optional)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextField("e.g. Market values per asset", text: $description, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    onSave(query, description)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

/// Popover listing saved queries. Click one to load it into the editor.
struct SavedQueriesList: View {
    @ObservedObject var store: SavedQueryStore
    let onSelect: (SavedQuery) -> Void

    @State private var search = ""
    @State private var editing: SavedQuery?

    private var filtered: [SavedQuery] {
        let s = search.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return store.queries }
        return store.queries.filter {
            $0.description.localizedCaseInsensitiveContains(s) || $0.query.localizedCaseInsensitiveContains(s)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search saved queries", text: $search)
                .textFieldStyle(.roundedBorder)
                .padding(10)

            Divider()

            if filtered.isEmpty {
                Text(store.queries.isEmpty ? "No saved queries yet.\nUse Save Query (⌘S) to add one." : "No matches.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filtered) { item in
                    Button { onSelect(item) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.body.weight(.medium))
                                .foregroundStyle(item.description.isEmpty ? .secondary : .primary)
                            Text(item.query)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 2)
                    .contextMenu {
                        Button("Load") { onSelect(item) }
                        Button("Edit…") { editing = item }
                        Button("Copy Query") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(item.query, forType: .string)
                        }
                        Divider()
                        Button("Delete", role: .destructive) { store.delete(item) }
                    }
                }
                .listStyle(.inset)
            }
        }
        .frame(width: 380, height: 420)
        .sheet(item: $editing) { item in
            SaveQuerySheet(title: "Edit Saved Query", query: item.query, description: item.description) { q, d in
                var updated = item
                updated.query = q
                updated.description = d.trimmingCharacters(in: .whitespacesAndNewlines)
                store.update(updated)
            }
        }
    }
}
