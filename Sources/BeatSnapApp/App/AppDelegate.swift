import AppKit
import Carbon.HIToolbox
import Observation
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let license = LicenseService()
    private lazy var library: BeatLibrary = {
        let library = BeatLibrary()
        // Finder can deliver files before applicationDidFinishLaunching.
        library.canUseLibrary = { [weak self] in self?.license.isLicensed ?? false }
        library.isTrialMode = { [weak self] in self?.license.isTrialMode ?? false }
        return library
    }()
    private let preview = AudioPreview()
    private lazy var tools = ToolStatus(toasts: library.toasts)
    private let updater = AppUpdater()
    private var statusItem: NSStatusItem?
    private var panel: BeatPanel?
    private var hotKey: GlobalHotKey?
    private var isRecordingShortcut = false
    private var showMenuItem: NSMenuItem?
    /// Last count painted into the menubar, so stage churn doesn't repaint needlessly.
    private var badgedCount = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menubar-only: no Dock icon, no app switcher entry.
        NSApp.setActivationPolicy(.accessory)

        license.onAccessChanged = { [weak self] enabled in
            self?.library.licenseAccessChanged(enabled)
            if !enabled { self?.preview.stop() }
        }
        license.start()
        setupMainMenu()
        setupStatusItem()
        setupHotKey()
        makePanel()
        observeQueue()
        observeLibrary()
        // Files can arrive via `application(_:open:)` before this point, so paint once now.
        updateBadge()
        showPanel()
        if let early = linksBeforeLaunch {
            linksBeforeLaunch = nil
            if !early.isEmpty { receiveLinks(early) }
        }

        tools.appUpdater = updater
        Task { await tools.updateIfDue() }
        updater.start()
    }

    /// Closing the panel leaves the app alive in the menubar, still working through its queue.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// `open -a BeatSnap beat.wav` and Finder's "Open With" land here. Same queue as a drop.
    func application(_ application: NSApplication, open urls: [URL]) {
        let links = urls.compactMap(BeatSnapURL.link(from:))
        if !links.isEmpty { receiveLinks(links) }

        let audio = urls.filter(\.isAudioFile)
        guard !audio.isEmpty else { return }
        guard license.isLicensed else { showPanel(); return }
        library.importDroppedFiles(audio)
    }

    // MARK: - beatsnap:// links

    /// Links that arrived while launching, before the license was loaded.
    private var linksBeforeLaunch: [String]? = []
    /// The previous link's check, so links are checked one at a time, in arrival order.
    private var linkSubmission: Task<Void, Never>?

    /// `beatsnap://add?url=…` — the browser extension's way in. The panel stays closed when a
    /// link is queued (the menubar badge shows it), and opens when there is something to see:
    /// an error toast, the long-video question, or the license screen.
    private func receiveLinks(_ links: [String]) {
        guard linksBeforeLaunch == nil else {
            linksBeforeLaunch?.append(contentsOf: links)
            return
        }
        guard license.isLicensed else { showPanel(); return }
        let previous = linkSubmission
        linkSubmission = Task { [weak self] in
            await previous?.value
            for link in links {
                guard let self else { return }
                if await self.library.submit(link: link) != .queued { self.showPanel() }
            }
        }
    }

    // MARK: - Main menu

    /// Build a main menu even though an accessory app never displays one.
    ///
    /// On macOS the standard editing shortcuts are the *key equivalents of the Edit menu* —
    /// a text field does not implement them itself. With no main menu, Cmd+A/C/V/X/Z simply
    /// do nothing. The items target `nil` so they travel the responder chain to whatever
    /// field editor is focused.
    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // The first item is the application menu; AppKit requires it to be present for the
        // menus after it to be consulted.
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Hide BeatSnap", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"
        )
        appMenu.addItem(
            withTitle: "Quit BeatSnap", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
        )
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        let paste = editMenu.addItem(withTitle: "Paste", action: #selector(pasteFromMenu(_:)), keyEquivalent: "v")
        paste.target = self
        editMenu.addItem(withTitle: "Delete", action: #selector(NSText.delete(_:)), keyEquivalent: "")
        editMenu.addItem(.separator())
        editMenu.addItem(
            withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"
        )
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func pasteFromMenu(_ sender: Any?) {
        if let panel, NSApp.keyWindow === panel, panel.pasteHandler.paste(from: .general) { return }
        NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: sender)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if [#selector(openFolderFromMenu), #selector(chooseFolderFromMenu),
            #selector(resetFolderFromMenu)].contains(menuItem.action) { return license.isLicensed }
        guard menuItem.action == #selector(pasteFromMenu(_:)) else { return true }
        return (panel != nil && NSApp.keyWindow === panel && AudioPasteHandler.containsFiles(on: .general))
            || NSApp.target(forAction: #selector(NSText.paste(_:))) != nil
    }

    // MARK: - Menubar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "music.note",
            accessibilityDescription: "BeatSnap"
        )
        item.button?.toolTip = "BeatSnap"

        let menu = NSMenu()
        let show = NSMenuItem(
            title: "Show BeatSnap",
            action: #selector(showFromMenu),
            keyEquivalent: ""
        )
        show.target = self
        menu.addItem(show)
        showMenuItem = show
        updateMenuShortcut()

        menu.addItem(.separator())

        let folder = NSMenuItem(
            title: "Open Beats Folder",
            action: #selector(openFolderFromMenu),
            keyEquivalent: ""
        )
        folder.target = self
        menu.addItem(folder)

        let chooseFolder = NSMenuItem(
            title: "Change Download Folder…",
            action: #selector(chooseFolderFromMenu),
            keyEquivalent: ""
        )
        chooseFolder.target = self
        menu.addItem(chooseFolder)

        let resetFolder = NSMenuItem(
            title: "Use Default Folder",
            action: #selector(resetFolderFromMenu),
            keyEquivalent: ""
        )
        resetFolder.target = self
        menu.addItem(resetFolder)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit BeatSnap",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    /// Show the queue depth next to the menubar icon.
    ///
    /// The panel is closable and the app has no Dock icon, so without this there'd be no sign
    /// that work is still going on after the window is dismissed.
    private func observeQueue() {
        withObservationTracking {
            _ = library.queue.count
        } onChange: { [weak self] in
            // `onChange` fires *before* the mutation lands, so read it back on the next turn
            // of the main actor — and re-arm, since tracking is one-shot.
            Task { @MainActor in
                self?.updateBadge()
                self?.observeQueue()
            }
        }
    }

    /// Keep playback consistent even when Finder removes a beat while the panel is closed.
    private func observeLibrary() {
        withObservationTracking {
            _ = library.beats
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if let id = self.preview.pendingBeatID ?? self.preview.activeBeatID,
                   !self.library.beats.contains(where: { $0.id == id }) {
                    self.preview.stop()
                }
                self.observeLibrary()
            }
        }
    }

    private func updateBadge() {
        let count = library.pendingCount
        guard count != badgedCount, let button = statusItem?.button else { return }
        badgedCount = count

        button.title = count > 0 ? " \(count)" : ""
        button.imagePosition = count > 0 ? .imageLeading : .imageOnly
        button.toolTip = count > 0 ? "BeatSnap — \(count) in queue" : "BeatSnap"
    }

    private func setupHotKey() {
        // Release any previous registration before registering the same saved shortcut.
        hotKey = nil
        let shortcut = AppSettings.shared.windowShortcut
        hotKey = GlobalHotKey(
            keyCode: shortcut.keyCode,
            modifiers: shortcut.modifiers
        ) { [weak self] in
            Task { @MainActor in self?.togglePanel() }
        }
    }

    private func updateMenuShortcut() {
        let shortcut = AppSettings.shared.windowShortcut
        showMenuItem?.keyEquivalent = shortcut.key.count == 1
            ? shortcut.key.lowercased() : ""
        showMenuItem?.keyEquivalentModifierMask = shortcut.menuModifiers
    }

    private func changeShortcut(_ shortcut: WindowShortcut) -> Bool {
        let current = AppSettings.shared.windowShortcut
        if shortcut == current {
            setupHotKey()
            return hotKey != nil
        }
        let replacement = GlobalHotKey(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers) {
            [weak self] in Task { @MainActor in self?.togglePanel() }
        }
        guard let replacement else {
            setupHotKey()
            return false
        }
        hotKey = replacement
        AppSettings.shared.windowShortcut = shortcut
        updateMenuShortcut()
        return true
    }

    // MARK: - Panel

    private func makePanel() {
        let root = RootView(
            library: library,
            preview: preview,
            license: license,
            tools: tools,
            onKeepOnTopChanged: { [weak self] enabled in
                self?.panel?.setKeepOnTop(enabled)
            },
            onShortcutChanged: { [weak self] shortcut in
                self?.changeShortcut(shortcut) ?? false
            },
            onShortcutRecordingChanged: { [weak self] recording in
                self?.isRecordingShortcut = recording
                if recording { self?.hotKey = nil }
                else if self?.hotKey == nil { self?.setupHotKey() }
            }
        )
            .environment(library)
            .environment(preview)
        let panel = BeatPanel(content: root)
        panel.dropHandler.canImport = { [weak self] in self?.license.isLicensed ?? false }
        panel.pasteHandler.canImport = { [weak self] in self?.license.isLicensed ?? false }
        panel.dropHandler.onTargetChange = { [weak self] targeted in
            self?.library.isDropTargeted = targeted
        }
        panel.dropHandler.onDrop = { [weak self] urls in
            self?.library.importDroppedFiles(urls)
        }
        panel.pasteHandler.onPaste = { [weak self] urls in
            self?.library.importDroppedFiles(urls)
        }
        panel.pasteHandler.onRejectedFiles = { [weak self] in
            self?.library.toasts.show(.error, title: "No audio files to paste",
                                     message: "Copy an audio file in Finder, then paste it here.")
        }
        self.panel = panel
    }

    @objc private func showFromMenu() { showPanel() }

    @objc private func openFolderFromMenu() { if license.isLicensed { library.openBeatsFolder() } }

    @objc private func chooseFolderFromMenu() {
        guard license.isLicensed else { return }
        NSApp.activate(ignoringOtherApps: true)
        library.chooseDownloadFolder()
    }

    @objc private func resetFolderFromMenu() { if license.isLicensed { library.resetDownloadFolder() } }

    @objc private func quit() { NSApp.terminate(nil) }

    func togglePanel() {
        guard !isRecordingShortcut else { return }
        guard let panel else { return }
        // A pinned panel remains visible while another app has focus.
        if panel.isVisible && (panel.isKeyWindow || panel.isFloatingPanel) {
            panel.orderOut(nil)
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        guard let panel else { return }
        library.refreshFolder()
        if license.isLicensed { checkClipboardForLink() }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .beatSnapPanelShown, object: nil)
    }

    /// Offer to download a media link waiting on the clipboard.
    private func checkClipboardForLink() {
        let pasteboard = NSPasteboard.general
        library.offerClipboardLink(pasteboard.string(forType: .string),
                                   changeCount: pasteboard.changeCount)
    }
}

extension Notification.Name {
    /// Lets the UI focus the URL field whenever the panel is summoned.
    static let beatSnapPanelShown = Notification.Name("BeatSnapPanelShown")
}
