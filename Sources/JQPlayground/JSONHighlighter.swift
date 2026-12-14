import AppKit

/// Fast single-pass JSON syntax highlighter (no regex).
/// Works on partial or invalid JSON too, so it's safe while typing.
enum JSONHighlighter {
    /// Above this size (UTF-16 units) highlighting is skipped to keep typing responsive.
    static let maxLength = 400_000

    // VS Code–style colours that adapt to light/dark mode automatically.
    static let keyColor = dynamic(light: 0x0451A5, dark: 0x9CDCFE)
    static let stringColor = dynamic(light: 0xA31515, dark: 0xCE9178)
    static let numberColor = dynamic(light: 0x098658, dark: 0xB5CEA8)
    static let literalColor = dynamic(light: 0x0000FF, dark: 0x569CD6)   // true, false, null
    static let punctuationColor = NSColor.secondaryLabelColor

    static func highlight(_ storage: NSTextStorage, baseColor: NSColor, font: NSFont) {
        let full = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.foregroundColor: baseColor, .font: font], range: full)
        if storage.length <= maxLength {
            for (range, color) in tokens(in: storage.string as NSString) {
                storage.addAttribute(.foregroundColor, value: color, range: range)
            }
        }
        storage.endEditing()
    }

    private static func tokens(in s: NSString) -> [(NSRange, NSColor)] {
        let n = s.length
        var result: [(NSRange, NSColor)] = []
        result.reserveCapacity(n / 6)
        var i = 0

        @inline(__always) func ch(_ k: Int) -> unichar { s.character(at: k) }
        @inline(__always) func isDigit(_ c: unichar) -> Bool { c >= 48 && c <= 57 }

        while i < n {
            let c = ch(i)
            switch c {
            case 34: // "
                let start = i
                i += 1
                while i < n {
                    let d = ch(i)
                    if d == 92 { i += 2; continue }       // backslash escape
                    if d == 34 || d == 10 { i += 1; break } // closing quote (or unterminated at newline)
                    i += 1
                }
                i = min(i, n)
                // A string followed by ':' is an object key.
                var j = i
                while j < n, [32, 9, 10, 13].contains(ch(j)) { j += 1 }
                let isKey = j < n && ch(j) == 58
                result.append((NSRange(location: start, length: i - start), isKey ? keyColor : stringColor))

            case 45, 48...57: // - or digit
                let start = i
                i += 1
                while i < n {
                    let d = ch(i)
                    if isDigit(d) || d == 46 || d == 101 || d == 69 || d == 43 || d == 45 { i += 1 } else { break }
                }
                // A lone '-' isn't a number (could be jq output like "- item" in raw mode).
                if i - start > 1 || isDigit(c) {
                    result.append((NSRange(location: start, length: i - start), numberColor))
                }

            case 116, 102, 110: // t, f, n
                var matched = false
                for word in ["true", "false", "null"] {
                    let len = word.utf16.count
                    guard i + len <= n, s.substring(with: NSRange(location: i, length: len)) == word else { continue }
                    let before = i == 0 ? 32 : ch(i - 1)
                    let after = i + len < n ? ch(i + len) : 32
                    if !isWordChar(before) && !isWordChar(after) {
                        result.append((NSRange(location: i, length: len), literalColor))
                        i += len
                        matched = true
                    }
                    break
                }
                if !matched { i += 1 }

            case 123, 125, 91, 93, 44, 58: // { } [ ] , :
                result.append((NSRange(location: i, length: 1), punctuationColor))
                i += 1

            default:
                i += 1
            }
        }
        return result
    }

    private static func isWordChar(_ c: unichar) -> Bool {
        (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95
    }

    private static func dynamic(light: Int, dark: Int) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        }
    }
}
