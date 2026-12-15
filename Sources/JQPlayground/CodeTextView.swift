import SwiftUI
import AppKit

/// Monospaced NSTextView wrapper with smart quotes/dashes disabled (they break jq and JSON),
/// optional JSON syntax highlighting, and an optional callback reporting the content height.
struct CodeTextView: NSViewRepresentable {
    enum Syntax: Equatable {
        case plain
        case json
    }

    @Binding var text: String
    var isEditable = true
    var textColor: NSColor = .textColor
    var syntax: Syntax = .plain
    var fontSize: CGFloat = 13
    var focusesOnAppear = false
    var onHeightChange: ((CGFloat) -> Void)? = nil

    private var font: NSFont { .monospacedSystemFont(ofSize: fontSize, weight: .regular) }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let tv = scrollView.documentView as! NSTextView
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.isGrammarCheckingEnabled = false
        tv.smartInsertDeleteEnabled = false
        tv.drawsBackground = false
        tv.textContainerInset = NSSize(width: 4, height: 6)
        tv.font = font
        tv.string = text
        tv.isEditable = isEditable
        tv.isSelectable = true

        tv.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.frameChanged(_:)),
            name: NSView.frameDidChangeNotification,
            object: tv
        )
        context.coordinator.textView = tv
        context.coordinator.applyStyle()
        context.coordinator.reportHeight()
        if true == focusesOnAppear {
            // The view is only in a window after this pass.
            DispatchQueue.main.async { [weak tv] in tv?.window?.makeFirstResponder(tv) }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        let previous = coordinator.parent
        coordinator.parent = self
        guard let tv = coordinator.textView else { return }

        var needsStyle = previous.textColor != textColor
            || previous.syntax != syntax
            || previous.fontSize != fontSize

        if tv.string != text {
            let selection = tv.selectedRanges
            tv.string = text
            if isEditable {
                let length = (text as NSString).length
                let valid = selection.filter { $0.rangeValue.upperBound <= length }
                if !valid.isEmpty { tv.selectedRanges = valid }
            }
            needsStyle = true
        }
        tv.isEditable = isEditable

        if needsStyle { coordinator.applyStyle() }
        coordinator.reportHeight()
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeTextView
        weak var textView: NSTextView?
        private var lastHeight: CGFloat = -1
        private let undoManager = UndoManager()

        init(_ parent: CodeTextView) { self.parent = parent }

        deinit { NotificationCenter.default.removeObserver(self) }

        /// By default text views share the window's undo manager, which outlives an editor
        /// that is replaced when switching tabs.
        func undoManager(for view: NSTextView) -> UndoManager? { undoManager }

        func textDidChange(_ notification: Notification) {
            guard let tv = textView else { return }
            parent.text = tv.string
            applyStyle()
            reportHeight()
        }

        @objc func frameChanged(_ note: Notification) { reportHeight() }

        /// Applies colours and font: JSON highlighting or a single base colour.
        func applyStyle() {
            guard let tv = textView, let storage = tv.textStorage else { return }
            let font = parent.font
            switch parent.syntax {
            case .json:
                JSONHighlighter.highlight(storage, baseColor: parent.textColor, font: font)
            case .plain:
                let full = NSRange(location: 0, length: storage.length)
                storage.beginEditing()
                storage.setAttributes([.foregroundColor: parent.textColor, .font: font], range: full)
                storage.endEditing()
            }
            // New typing starts in the base colour; the next highlight pass recolours it.
            tv.typingAttributes = [.foregroundColor: parent.textColor, .font: font]
        }

        func reportHeight() {
            guard let callback = parent.onHeightChange,
                  let tv = textView,
                  let lm = tv.layoutManager,
                  let tc = tv.textContainer else { return }
            lm.ensureLayout(for: tc)
            let height = ceil(lm.usedRect(for: tc).height + tv.textContainerInset.height * 2)
            guard abs(height - lastHeight) > 0.5 else { return }
            lastHeight = height
            DispatchQueue.main.async { callback(height) }
        }
    }
}
