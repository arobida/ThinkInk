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
- `scripts/` – project scripts; `scripts/translation/` holds the Lokalise push/pull scripts and localization rules (see its CLAUDE.md)
- `project.yml` – XcodeGen project definition

## Conventions

- Swift 6 language mode with approachable concurrency: `SWIFT_VERSION`, `SWIFT_APPROACHABLE_CONCURRENCY` and `SWIFT_DEFAULT_ACTOR_ISOLATION` in `project.yml` make everything main-actor isolated by default. Mark work that must leave the main actor `nonisolated` (see `HighlightJS`) instead of adding `@MainActor` everywhere.
- Version in `project.yml`: `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`
- European-style titles, not American Title Case
- En dashes (–), not em dashes (—)
