# JQ Playground

A small native macOS app (SwiftUI) for trying out jq queries.

- **Left:** an auto-growing jq query field (grows up to ~10 lines, then scrolls) and a JSON input field.
- **Right:** a live viewer showing the result, or the jq error in red.
- Re-runs automatically as you type (250 ms debounce). Options: `-r`, `-c`, `-s`, `-S`.
- Remembers your last query and JSON between launches.

## Requirements

- macOS 13 or later, with Xcode or the Command Line Tools (`xcode-select --install`)
- `jq` — included in macOS 15+ at `/usr/bin/jq`, or `brew install jq`

## Build

```bash
./build-app.sh
open "build/JQ Playground.app"
```

Or for quick development: `swift run`, or `open Package.swift` in Xcode.
