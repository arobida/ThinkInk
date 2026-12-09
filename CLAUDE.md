# ThinkInk

iOS scratchpad and clipboard manager. Swift, UIKit, SwiftUI.

## Build

```bash
xcodegen generate
xcodebuild -scheme ThinkInk -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17' build
xcodebuild -scheme ThinkInk -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Always run `xcodegen generate` after changing `project.yml` or adding/removing source files.

## Project structure

- `Sources/` – app code (App, Editor, Clipboard, Settings, TabGrid, Resources)
- `Tests/` – unit tests
- `scripts/` – translation scripts
- `project.yml` – XcodeGen project definition

## Localization

All user-facing strings use `String(localized:defaultValue:)` with structured keys:

```swift
String(localized: "menu.file.new_tab", defaultValue: "New tab")
```

Key format: `{area}.{context}.{name}` – e.g. `menu.file.*`, `alert.save_changes.*`, `settings.appearance.*`, `clipboard.*`, `tab.context.*`.

After adding new strings:
1. Build (Xcode populates `Sources/Resources/Localizable.xcstrings`)
2. `scripts/push-translations.sh` (push English to Lokalise)
3. Translate in Lokalise
4. `scripts/pull-translations.sh` (pull translations back)

Lokalise config: `lokalise.yml` (gitignored). Copy from `lokalise.yml.example`.

## Conventions

- Swift 6 language mode with approachable concurrency: `SWIFT_VERSION`, `SWIFT_APPROACHABLE_CONCURRENCY` and `SWIFT_DEFAULT_ACTOR_ISOLATION` in `project.yml` make everything main-actor isolated by default. Mark work that must leave the main actor `nonisolated` (see `HighlightJS`) instead of adding `@MainActor` everywhere.
- Version in `project.yml`: `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`
- European-style titles, not American Title Case
- En dashes (–), not em dashes (—)
