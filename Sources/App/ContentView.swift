import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var tabStore: TabStore
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showTabGrid = false
    @State private var showClipboard = false
    @State private var showSettings = false
    @State private var showFileImporter = false
    @State private var showFileExporter = false
    @State private var showCloseConfirmation = false
    @State private var pendingCloseTabID: UUID?
    // The exporter reads the tab it was opened for – never "the selected tab",
    // which can change (or be closed) between presenting and completing.
    @State private var exportTabID: UUID?
    @State private var closeAfterExport = false
    @State private var fileOpenError: String?

    private var exportTab: TabData? {
        tabStore.tabs.first { $0.id == exportTabID }
    }

    var body: some View {
        Group {
            if sizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .sheet(isPresented: $showTabGrid) {
            TabGridView()
                .environmentObject(tabStore)
                .environmentObject(settings)
        }
        .sheet(isPresented: $showClipboard) {
            ClipboardView()
                .environmentObject(settings)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(settings)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.plainText, .sourceCode, .data],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                for url in urls {
                    guard url.startAccessingSecurityScopedResource() else { continue }
                    defer { url.stopAccessingSecurityScopedResource() }
                    do {
                        try tabStore.openFile(url: url)
                    } catch {
                        fileOpenError = error.localizedDescription
                    }
                }
            case .failure(let error):
                NSLog("File import failed: \(error)")
            }
        }
        .fileExporter(
            isPresented: $showFileExporter,
            document: TextFileDocument(content: exportTab?.content ?? ""),
            contentType: TextFileDocument.markdown,
            defaultFilename: exportTab?.name ?? String(localized: "tab.untitled", defaultValue: "Untitled")
        ) { result in
            let tabID = exportTabID
            let shouldClose = closeAfterExport
            exportTabID = nil
            closeAfterExport = false

            switch result {
            case .success(let url):
                if let id = tabID {
                    tabStore.completeSaveAs(id: id, url: url)
                    if shouldClose {
                        tabStore.closeTab(id: id)
                    }
                }
            case .failure(let error):
                NSLog("File export failed: \(error)")
            }
        }
        .onChange(of: showFileExporter) { _, isShown in
            // fileExporter does not invoke onCompletion when the user cancels –
            // clear the pending export/close state so it can't leak into the
            // next save. Completion (when it does run) has already consumed it.
            if !isShown {
                exportTabID = nil
                closeAfterExport = false
            }
        }
        .alert(
            {
                let name = tabStore.tabs.first { $0.id == pendingCloseTabID }?.name ?? String(localized: "tab.untitled", defaultValue: "Untitled")
                return String(localized: "alert.save_changes.title", defaultValue: "Do you want to save changes to \"\(name)\"?")
            }(),
            isPresented: $showCloseConfirmation
        ) {
            Button(String(localized: "alert.save_changes.save", defaultValue: "Save")) {
                if let id = pendingCloseTabID {
                    let needsSaveAs = tabStore.tabs.first { $0.id == id }?.fileURL == nil
                    if needsSaveAs {
                        // Close only after the export completes – closing first
                        // would destroy the content the exporter is about to write
                        exportTabID = id
                        closeAfterExport = true
                        showFileExporter = true
                    } else {
                        tabStore.saveFile(id: id)
                        tabStore.closeTab(id: id)
                    }
                }
                pendingCloseTabID = nil
            }
            Button(String(localized: "alert.save_changes.dont_save", defaultValue: "Don't save"), role: .destructive) {
                if let id = pendingCloseTabID {
                    tabStore.closeTab(id: id)
                }
                pendingCloseTabID = nil
            }
            Button(String(localized: "alert.save_changes.cancel", defaultValue: "Cancel"), role: .cancel) {
                pendingCloseTabID = nil
            }
        } message: {
            Text(String(localized: "alert.save_changes.message", defaultValue: "Your changes will be lost if you don't save them."))
        }
        .alert(String(localized: "alert.file_open.title", defaultValue: "Can't open file"), isPresented: Binding(
            get: { fileOpenError != nil },
            set: { if !$0 { fileOpenError = nil } }
        )) {
            Button(String(localized: "alert.file_open.ok", defaultValue: "OK")) { fileOpenError = nil }
        } message: {
            if let fileOpenError {
                Text(fileOpenError)
            }
        }
        .alert(String(localized: "alert.file_save.title", defaultValue: "Can't save file"), isPresented: Binding(
            get: { tabStore.fileSaveError != nil },
            set: { if !$0 { tabStore.fileSaveError = nil } }
        )) {
            Button(String(localized: "alert.file_open.ok", defaultValue: "OK")) { tabStore.fileSaveError = nil }
        } message: {
            if let error = tabStore.fileSaveError {
                Text(error)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { _ in
            tabStore.saveSession()
            CloudSyncEngine.shared.flushRecordMetadata()
        }
    }

    // MARK: - Regular layout (iPad)

    private var sidebarThemeBackground: Color {
        Color(settings.editorTheme.background)
    }

    private var sidebarThemeForeground: Color {
        Color(settings.editorTheme.foreground)
    }

    private var sidebarThemeSecondaryForeground: Color {
        Color(settings.editorTheme.secondaryForegroundColor)
    }

    private var sidebarThemeSurface: Color {
        Color(settings.editorTheme.surfaceColor)
    }

    private var sidebarThemeShadow: Color {
        Color(settings.editorTheme.shadowColor)
    }

    private var regularLayout: some View {
        NavigationSplitView {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(tabStore.tabs) { tab in
                        sidebarCard(for: tab)
                            .onTapGesture {
                                tabStore.selectedTabID = tab.id
                            }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAddTraits(tab.id == tabStore.selectedTabID ? .isSelected : [])
                            .contextMenu {
                                Button(role: .destructive) {
                                    if tab.hasUnsavedChanges {
                                        pendingCloseTabID = tab.id
                                        showCloseConfirmation = true
                                    } else {
                                        tabStore.closeTab(id: tab.id)
                                    }
                                } label: {
                                    Label(String(localized: "menu.file.close", defaultValue: "Close"), systemImage: "xmark")
                                }
                            }
                    }
                }
                .padding(12)
            }
            .background(sidebarThemeBackground.ignoresSafeArea())
            .navigationTitle(String(localized: "tabs.title", defaultValue: "Tabs"))
            .toolbarBackground(sidebarThemeBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(settings.editorTheme.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { tabStore.addNewTab() } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        } detail: {
            editorDetail
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showClipboard = true } label: {
                            Image(systemName: "clipboard")
                                .scaleEffect(0.9)
                                .offset(y: -2)
                        }
                        .themedBarGlass(sidebarThemeSurface, foreground: Color(settings.editorTheme.accentColor))
                    }
                    .hidingSharedGlass()
                    ToolbarItem(placement: .topBarTrailing) {
                        fileMenu
                            .themedBarGlass(sidebarThemeSurface, foreground: Color(settings.editorTheme.accentColor))
                    }
                    .hidingSharedGlass()
                }
        }
        // Outside the .toolbar modifiers so bar items and their menus inherit the theme.
        .tint(Color(settings.editorTheme.accentColor))
    }

    private func sidebarCard(for tab: TabData) -> some View {
        let isSelected = tab.id == tabStore.selectedTabID
        let preview = tab.content.components(separatedBy: .newlines).prefix(3).joined(separator: "\n")

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(tab.name.isEmpty ? String(localized: "tab.untitled", defaultValue: "Untitled") : tab.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(sidebarThemeForeground)
                    .lineLimit(1)

                if tab.hasUnsavedChanges {
                    Circle()
                        .fill(isSelected ? sidebarThemeForeground : sidebarThemeForeground.opacity(0.5))
                        .frame(width: 6, height: 6)
                }

                Spacer(minLength: 0)
            }

            if !preview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(preview)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(sidebarThemeSecondaryForeground)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(sidebarThemeSurface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: sidebarThemeShadow, radius: 8, x: 0, y: 3)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? sidebarThemeForeground : sidebarThemeForeground.opacity(0.15), lineWidth: isSelected ? 2 : 0.5)
        )
        .overlay(alignment: .topTrailing) {
            Button {
                if tab.hasUnsavedChanges {
                    pendingCloseTabID = tab.id
                    showCloseConfirmation = true
                } else {
                    tabStore.closeTab(id: tab.id)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(sidebarThemeSecondaryForeground)
                    .frame(width: 22, height: 22)
                    .background(sidebarThemeSurface, in: Circle())
                    .overlay(Circle().strokeBorder(sidebarThemeForeground.opacity(0.16), lineWidth: 1))
            }
            .padding(6)
        }
    }

    // MARK: - Compact layout (iPhone)

    private var compactLayout: some View {
        NavigationStack {
            editorDetail
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        HStack(spacing: 20) {
                            Button { showTabGrid = true } label: {
                                Image(systemName: "square.grid.2x2")
                            }
                            Button { showClipboard = true } label: {
                                Image(systemName: "clipboard")
                                    .scaleEffect(0.9)
                                    .offset(y: -2)
                            }
                        }
                        .themedBarGlass(sidebarThemeSurface, foreground: Color(settings.editorTheme.accentColor))
                    }
                    .hidingSharedGlass()
                    ToolbarItem(placement: .topBarTrailing) {
                        HStack(spacing: 20) {
                            Button { tabStore.addNewTab() } label: {
                                Image(systemName: "plus")
                            }
                            fileMenu
                        }
                        .themedBarGlass(sidebarThemeSurface, foreground: Color(settings.editorTheme.accentColor))
                    }
                    .hidingSharedGlass()
                }
        }
        .tint(Color(settings.editorTheme.accentColor))
    }

    // MARK: - Shared subviews

    private var editorDetail: some View {
        Group {
            if let tab = tabStore.selectedTab {
                EditorView(tabID: tab.id)
                    .ignoresSafeArea(.container, edges: .vertical)
                    .ignoresSafeArea(.keyboard)
            } else {
                Color.clear
            }
        }
        .background {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                sidebarThemeBackground
                    .ignoresSafeArea()
                    .backgroundExtensionEffect()
            } else {
                sidebarThemeBackground
                    .ignoresSafeArea()
            }
            #else
            sidebarThemeBackground
                .ignoresSafeArea()
            #endif
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(sidebarThemeBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(settings.editorTheme.isDark ? .dark : .light, for: .navigationBar)
    }

    private var fileMenu: some View {
        Menu {
            Button {
                showFileImporter = true
            } label: {
                Label(String(localized: "menu.file.open", defaultValue: "Open..."), systemImage: "doc")
            }
            Button {
                if let id = tabStore.selectedTabID {
                    if tabStore.selectedTabNeedsSaveAs {
                        exportTabID = id
                        showFileExporter = true
                    } else {
                        tabStore.saveFile(id: id)
                    }
                }
            } label: {
                Label(String(localized: "menu.file.save", defaultValue: "Save"), systemImage: "square.and.arrow.down")
            }
            .keyboardShortcut("s", modifiers: .command)
            Button {
                exportTabID = tabStore.selectedTabID
                showFileExporter = true
            } label: {
                Label(String(localized: "menu.file.save_as", defaultValue: "Save as..."), systemImage: "square.and.arrow.down.on.square")
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
            Button {
                if let id = tabStore.selectedTabID {
                    if tabStore.selectedTab?.hasUnsavedChanges == true {
                        pendingCloseTabID = id
                        showCloseConfirmation = true
                    } else {
                        tabStore.closeTab(id: id)
                    }
                }
            } label: {
                Label(String(localized: "menu.file.close", defaultValue: "Close"), systemImage: "xmark")
            }
            Divider()
            Button {
                if let id = tabStore.selectedTabID,
                   let tv = EditorView.textView(for: id) {
                    tv.becomeFirstResponder()
                    Task { tv.toggleChecklist() }
                }
            } label: {
                Label(String(localized: "menu.edit.checklist", defaultValue: "Checklist"), systemImage: "checklist")
            }
            Button {
                if let id = tabStore.selectedTabID,
                   let tv = EditorView.textView(for: id) {
                    tv.becomeFirstResponder()
                    Task { tv.toggleBulletList() }
                }
            } label: {
                Label(String(localized: "menu.edit.bullet_list", defaultValue: "Bullet list"), systemImage: "list.bullet")
            }
            Button {
                if let id = tabStore.selectedTabID,
                   let tv = EditorView.textView(for: id) {
                    tv.becomeFirstResponder()
                    Task { tv.toggleNumberedList() }
                }
            } label: {
                Label(String(localized: "menu.edit.numbered_list", defaultValue: "Numbered list"), systemImage: "list.number")
            }
            Divider()
            Button {
                showSettings = true
            } label: {
                Label(String(localized: "menu.app.settings", defaultValue: "Settings..."), systemImage: "gearshape")
            }
        } label: {
            Image(systemName: "ellipsis")
        }
    }
}

struct TextFileDocument: FileDocument {
    static let markdown = UTType(filenameExtension: "md", conformingTo: .plainText) ?? .plainText
    static var readableContentTypes: [UTType] { [markdown, .plainText] }

    var content: String

    init(content: String) {
        self.content = content
    }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents {
            content = String(data: data, encoding: .utf8) ?? ""
        } else {
            content = ""
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(content.utf8))
    }
}

// iOS 26 bar glass follows light/dark only; these swap it for glass tinted with the theme.
private extension View {
    @ViewBuilder
    func themedBarGlass(_ tint: Color, foreground: Color) -> some View {
        if #available(iOS 26.0, *) {
            foregroundStyle(foreground)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .glassEffect(.regular.tint(tint).interactive(), in: .capsule)
        } else {
            self
        }
    }
}

private extension ToolbarContent {
    @ToolbarContentBuilder
    func hidingSharedGlass() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}
