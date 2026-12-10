# Localization

All user-facing strings use `String(localized:defaultValue:)` with structured keys:

```swift
String(localized: "menu.file.new_tab", defaultValue: "New tab")
```

Key format: `{area}.{context}.{name}` – e.g. `menu.file.*`, `alert.save_changes.*`, `settings.appearance.*`, `clipboard.*`, `tab.context.*`.

After adding new strings:

1. Build (Xcode populates `Sources/Resources/Localizable.xcstrings`)
2. `scripts/translation/push-translations.sh` (push English to Lokalise)
3. Translate in Lokalise
4. `scripts/translation/pull-translations.sh` (pull translations back)

Lokalise config: `lokalise.yml` (gitignored). Copy from `lokalise.yml.example`.
