import SwiftUI
import AppKit

/// Shown instead of the editor when jq can't be found.
struct JQMissingView: View {
    let isChecking: Bool
    let onCheckAgain: () -> Void

    @State private var copied = false
    private let installCommand = "brew install jq"

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 40))
                .foregroundStyle(.orange)

            VStack(spacing: 6) {
                Text("jq is not installed")
                    .font(.title2.weight(.semibold))
                Text("JQ Playground uses the jq command-line tool to run your queries. Install it once, then click Check Again.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 12) {
                Step(number: 1, text: "Open the Terminal app.")
                Step(number: 2, text: "Run this command:")
                HStack {
                    Text(installCommand)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer()
                    Button(copied ? "Copied" : "Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(installCommand, forType: .string)
                        copied = true
                    }
                    .controlSize(.small)
                }
                .padding(10)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
                .padding(.leading, 28)

                Step(number: 3, text: "Come back here and click Check Again.")
            }
            .frame(maxWidth: 400)

            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Text("No Homebrew yet?")
                    Link("Install it from brew.sh", destination: URL(string: "https://brew.sh")!)
                }
                HStack(spacing: 4) {
                    Text("Prefer a direct download?")
                    Link("Get jq from jqlang.org", destination: URL(string: "https://jqlang.org/download/")!)
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)

            Button(action: onCheckAgain) {
                if isChecking {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 16, height: 16)
                } else {
                    Text("Check Again")
                }
            }
            .keyboardShortcut(.defaultAction)
            .controlSize(.large)
            .disabled(isChecking)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct Step: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.accentColor))
            Text(text)
        }
    }
}
