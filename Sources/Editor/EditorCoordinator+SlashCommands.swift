import UIKit

/// Typing "/" at the start of a line shows a bar of the editor's line formats
/// above the keyboard. While it's open, letters filter the bar instead of
/// reaching the text, and Return runs the first (highlighted) match.
extension EditorCoordinator {
    func presentSlashMenu() {
        guard let tv = textView, slashLocation != nil else { return }
        guard !slashCommands(query: "").isEmpty else { return endSlashMenu() }
        // Floats over the editor, pinned to the keyboard. Swapping inputAccessoryView
        // would resize the keyboard frame and scroll the text, so it's an overlay instead.
        guard let host = tv.superview else { return }
        let existing = host.subviews.lazy.compactMap { $0 as? SlashCommandBar }.first
        let bar = existing ?? SlashCommandBar()
        bar.update(query: slashQuery, commands: slashCommands(), theme: theme) { [weak self] command in
            guard let self else { return }
            let loc = self.slashLocation
            self.endSlashMenu()
            self.runSlashCommand(command, at: loc)
        }
        guard existing == nil else { return }
        bar.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: host.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            bar.trailingAnchor.constraint(equalTo: host.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            bar.bottomAnchor.constraint(equalTo: host.keyboardLayoutGuide.topAnchor, constant: -8),
        ])
        bar.alpha = 0
        bar.transform = CGAffineTransform(translationX: 0, y: 8)
        UIView.animate(withDuration: 0.2) { bar.alpha = 1; bar.transform = .identity }
        bar.hintScrollable()
    }

    /// Routes a keystroke to the open bar. Returns true if the bar consumed it.
    func handleSlashMenuInput(_ text: String, range: NSRange) -> Bool {
        if text == "\n" {
            guard let first = slashCommands().first else { return true }
            let loc = slashLocation
            endSlashMenu()
            runSlashCommand(first, at: loc)
            return true
        } else if !text.isEmpty, text.allSatisfy(\.isLetter) {
            slashQuery += text
        } else if text.isEmpty, range.length == 1, !slashQuery.isEmpty {
            slashQuery.removeLast()
        } else {
            endSlashMenu()
            return false
        }
        presentSlashMenu()
        return true
    }

    func endSlashMenu() {
        slashLocation = nil
        slashQuery = ""
        guard let bar = textView?.superview?.subviews.first(where: { $0 is SlashCommandBar }) else { return }
        UIView.animate(withDuration: 0.15) { bar.alpha = 0 } completion: { _ in bar.removeFromSuperview() }
    }

    /// Closes the bar when the caret moves away from the "/".
    func slashSelectionChanged() {
        guard let tv = textView, let loc = slashLocation else { return }
        if tv.selectedRange != NSRange(location: loc + 1, length: 0) { endSlashMenu() }
    }

    fileprivate func runSlashCommand(_ command: SlashCommand, at loc: Int?) {
        guard let tv = textView, removeSlash(tv, at: loc) else { return }
        command.run(tv)
    }

    struct SlashCommand {
        let title: String
        let icon: String
        let run: (EditorTextView) -> Void
    }

    private func slashCommands(query: String? = nil) -> [SlashCommand] {
        let query = query ?? slashQuery
        let store = SettingsStore.shared
        let markdown = language == "markdown"
        var items: [SlashCommand] = []
        func add(_ title: String, _ icon: String, _ run: @escaping (EditorTextView) -> Void) {
            items.append(SlashCommand(title: title, icon: icon, run: run))
        }
        if markdown {
            add(String(localized: "slash.heading_1", defaultValue: "Heading 1"), "textformat.size.larger") { $0.insertLinePrefix("# ") }
            add(String(localized: "slash.heading_2", defaultValue: "Heading 2"), "textformat.size") { $0.insertLinePrefix("## ") }
            add(String(localized: "slash.heading_3", defaultValue: "Heading 3"), "textformat.size.smaller") { $0.insertLinePrefix("### ") }
        }
        if store.checklistsEnabled { add(String(localized: "slash.checklist", defaultValue: "Checklist"), "checklist") { $0.toggleChecklist() } }
        if store.bulletListsEnabled { add(String(localized: "slash.bullet_list", defaultValue: "Bullet list"), "list.bullet") { $0.toggleBulletList() } }
        if store.numberedListsEnabled { add(String(localized: "slash.numbered_list", defaultValue: "Numbered list"), "list.number") { $0.toggleNumberedList() } }
        if markdown {
            add(String(localized: "slash.quote", defaultValue: "Quote"), "text.quote") { $0.insertLinePrefix("> ") }
            add(String(localized: "slash.code_block", defaultValue: "Code block"), "chevron.left.forwardslash.chevron.right") { tv in
                tv.insertLinePrefix("```\n\n```")
                tv.selectedRange = NSRange(location: tv.selectedRange.location - 4, length: 0)
            }
        }
        guard !query.isEmpty else { return items }
        // Fuzzy: query letters in order anywhere in the title; contiguous matches rank first
        let ranked: [(Int, SlashCommand)] = items.compactMap { item in
            if item.title.localizedCaseInsensitiveContains(query) { return (0, item) }
            return Self.isSubsequence(query, of: item.title) ? (1, item) : nil
        }
        return ranked.enumerated().sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }.map(\.element.1)
    }

    static func isSubsequence(_ query: String, of title: String) -> Bool {
        var remaining = Substring(query.lowercased())
        for ch in title.lowercased() where ch == remaining.first {
            remaining = remaining.dropFirst()
            if remaining.isEmpty { return true }
        }
        return remaining.isEmpty
    }

    /// Deletes the typed "/" if it is still where the menu was opened.
    private func removeSlash(_ tv: EditorTextView, at loc: Int?) -> Bool {
        let ns = (tv.text ?? "") as NSString
        guard let loc, loc < ns.length, ns.character(at: loc) == 0x2F else { return false }
        tv.replaceTextPreservingUndo(in: NSRange(location: loc, length: 1), with: "")
        tv.selectedRange = NSRange(location: loc, length: 0)
        slashLocation = nil
        return true
    }
}

extension EditorTextView {
    /// Inserts `prefix` at the caret (which sits at the line's content start).
    func insertLinePrefix(_ prefix: String) {
        let loc = selectedRange.location
        replaceTextPreservingUndo(in: NSRange(location: loc, length: 0), with: prefix)
        selectedRange = NSRange(location: loc + prefix.utf16.count, length: 0)
        delegate?.textViewDidChange?(self)
    }
}

/// Horizontal, theme-colored strip of slash commands shown above the keyboard.
final class SlashCommandBar: UIView {
    private let titleLabel = UILabel()
    private let icon = UIImageView(image: UIImage(systemName: "slash.circle.fill"))
    private let stack = UIStackView()
    private let scroll = UIScrollView()

    init() {
        super.init(frame: .zero)
        heightAnchor.constraint(equalToConstant: 52).isActive = true
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        // Same lift as the app's other floating chrome (radius 8, y 3, 0.32)
        layer.shadowOpacity = 0.32
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        stack.spacing = 8
        scroll.showsHorizontalScrollIndicator = false
        scroll.addSubview(stack)
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .title2)
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [icon, titleLabel, scroll])
        row.spacing = 12
        row.alignment = .center
        addSubview(row)
        for v in [row, stack, scroll] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.heightAnchor.constraint(equalTo: row.heightAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerYAnchor),
            stack.heightAnchor.constraint(equalToConstant: 36),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(query: String, commands: [EditorCoordinator.SlashCommand], theme: EditorTheme, onSelect: @escaping (EditorCoordinator.SlashCommand) -> Void) {
        backgroundColor = theme.surfaceColor
        layer.shadowColor = theme.shadowColor.cgColor
        titleLabel.textColor = theme.foreground
        icon.tintColor = theme.foreground
        icon.accessibilityLabel = String(localized: "slash.title", defaultValue: "Format")
        titleLabel.text = query
        titleLabel.isHidden = query.isEmpty
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, command) in commands.enumerated() {
            var config = UIButton.Configuration.filled()
            config.title = command.title
            config.image = UIImage(systemName: command.icon)
            config.imagePadding = 6
            config.cornerStyle = .capsule
            // The first match is what Return runs, so it's drawn highlighted
            let highlighted = index == 0 && !query.isEmpty
            config.baseBackgroundColor = highlighted ? theme.foreground : theme.background
            config.baseForegroundColor = highlighted ? theme.background : theme.foreground
            stack.addArrangedSubview(UIButton(configuration: config, primaryAction: UIAction { _ in onSelect(command) }))
        }
        if commands.isEmpty {
            let empty = UILabel()
            empty.text = String(localized: "slash.no_matches", defaultValue: "No matches")
            empty.textColor = theme.secondaryForegroundColor
            empty.font = .preferredFont(forTextStyle: .subheadline)
            stack.addArrangedSubview(empty)
        }
        scroll.setContentOffset(.zero, animated: false)
    }

    /// Nudges the strip sideways once so it reads as swipeable, if it overflows.
    func hintScrollable() {
        DispatchQueue.main.async { [self] in
            layoutIfNeeded()
            let overflow = scroll.contentSize.width - scroll.bounds.width
            guard overflow > 0, !UIAccessibility.isReduceMotionEnabled else { return }
            UIView.animate(withDuration: 0.35, delay: 0.15, options: .curveEaseInOut) {
                self.scroll.contentOffset.x = min(overflow, 48)
            } completion: { _ in
                UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0) {
                    self.scroll.contentOffset.x = 0
                }
            }
        }
    }
}
