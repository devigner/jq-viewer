# JQ Playground

A small native macOS app (SwiftUI) for trying out jq queries.

- **Left:** an auto-growing jq query field (grows up to ~10 lines, then scrolls) and a JSON input field.
- **Right:** a live viewer showing the result, or the jq error in red.
- Re-runs automatically as you type (250 ms debounce). Options: `-r`, `-c`, `-s`, `-S`.
- **Tabs:** each tab has its own query, JSON and options. ⌘T opens one, ⌘W closes it, ⌃⇥ / ⌃⇧⇥ switch.
- Remembers your open tabs between launches.

## Requirements

- macOS 13 or later, with Xcode. The Command Line Tools alone are not enough with recent macOS SDKs: they lack the SwiftUI macro plugin.
- `jq` — included in macOS 15+ at `/usr/bin/jq`, or `brew install jq`

## Build

```bash
./build-app.sh
open "build/JQ Playground.app"
```

`build-app.sh` finds Xcode by itself, even when the Command Line Tools are selected.

Or for quick development: `open Package.swift` in Xcode, or `swift run`. If `swift run` fails on
`SwiftUIMacros`, select Xcode first: `sudo xcode-select -s /Applications/Xcode.app`.

## Release

Push a version tag (`v1.2` or `v1.2.3`) to build a universal app (Apple silicon and Intel) and publish it as a GitHub release:

```bash
git tag v1.2.3
git push origin v1.2.3
```

The app is not notarized, so macOS blocks a downloaded copy on first launch. Allow it under
System Settings → Privacy & Security, or run `xattr -dr com.apple.quarantine "/Applications/JQ Playground.app"`.
