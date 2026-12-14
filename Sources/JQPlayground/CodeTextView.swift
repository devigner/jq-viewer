import SwiftUI
import AppKit

/// Monospaced NSTextView wrapper with smart quotes/dashes disabled (they break jq and JSON)
/// and an optional callback reporting the height the content needs.
struct CodeTextView: NSViewRepresentable {
    @Binding var text: String
    var isEditable = true
    var textColor: NSColor = .textColor
    var fontSize: CGFloat = 13
    var onHeightChange: ((CGFloat) -> Void)? = nil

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
        tv.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular)
        tv.string = text
        tv.isEditable = isEditable
        tv.isSelectable = true
        tv.textColor = textColor

        tv.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.frameChanged(_:)),
            name: NSView.frameDidChangeNotification,
            object: tv
        )
        context.coordinator.textView = tv
        context.coordinator.reportHeight()
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = context.coordinator.textView else { return }
        if tv.string != text {
            let selection = tv.selectedRanges
            tv.string = text
            if isEditable { tv.selectedRanges = selection.filter { $0.rangeValue.upperBound <= (text as NSString).length } }
        }
        tv.isEditable = isEditable
        tv.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular)
        tv.textColor = textColor
        context.coordinator.reportHeight()
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeTextView
        weak var textView: NSTextView?
        private var lastHeight: CGFloat = -1

        init(_ parent: CodeTextView) { self.parent = parent }

        deinit { NotificationCenter.default.removeObserver(self) }

        func textDidChange(_ notification: Notification) {
            guard let tv = textView else { return }
            parent.text = tv.string
            reportHeight()
        }

        @objc func frameChanged(_ note: Notification) { reportHeight() }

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
