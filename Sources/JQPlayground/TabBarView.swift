import SwiftUI

/// Horizontal strip with all open tabs and a button to add one.
struct TabBarView: View {
    @ObservedObject var store: TabStore

    var body: some View {
        HStack(spacing: 6) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(store.tabs) { tab in
                            TabItemView(
                                tab: tab,
                                isSelected: store.selectedID == tab.id,
                                canClose: store.hasMultipleTabs,
                                onSelect: { store.selectedID = tab.id },
                                onClose: { store.close(tab) }
                            )
                            .id(tab.id)
                        }
                    }
                }
                .onAppear { proxy.scrollTo(store.selectedID) }
                .onChange(of: store.selectedID) { id in
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) }
                }
            }

            Button { store.addTab() } label: {
                Image(systemName: "plus")
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("New tab (⌘T)")
            .accessibilityLabel("New Tab")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct TabItemView: View {
    @ObservedObject var tab: PlaygroundModel
    let isSelected: Bool
    let canClose: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    @State private var isHovering = false

    private var background: Color {
        if true == isSelected { return Color.accentColor.opacity(0.2) }
        return Color.primary.opacity(true == isHovering ? 0.08 : 0.04)
    }

    var body: some View {
        Button(action: onSelect) {
            Text(tab.title)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(true == isSelected ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, 22)
                .frame(width: 160, height: 24)
                .background(RoundedRectangle(cornerRadius: 6).fill(background))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tab.title)
        .accessibilityAddTraits(true == isSelected ? .isSelected : [])
        .overlay(alignment: .leading) {
            if true == canClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .frame(width: 16, height: 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
                .opacity(true == isHovering || true == isSelected ? 1 : 0)
                .help("Close tab")
                .accessibilityLabel("Close Tab")
            }
        }
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Close Tab", action: onClose)
                .disabled(false == canClose)
        }
    }
}
