import AppKit
import os
import PrtopBarCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private let notifier = Notifier()
    private var store: Store!
    private var timer: Timer?
    private var observers: [Any] = []
    private var lastInterval = Settings.interval
    private var hotKey: HotKey?
    private var demo: Bool

    init(demo: Bool) {
        self.demo = demo
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !demo && anotherInstanceRuns() {
            NSApp.terminate(nil)
            return
        }
        store = Store(
            source: demo ? DemoSource() : LivePrtop(),
            stateURL: demo ? nil : Store.defaultStateURL
        )
        store.onUpdate = { [weak self] in self?.updateIcon() }
        store.onTurnedToYou = { [weak self] rows in self?.notifier.post(rows) }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
        }

        let actions = PopoverActions(
            open: { [weak self] url in self?.open(url) },
            refresh: { [weak self] in self?.fetchNow() },
            editCommand: { [weak self] in self?.editCommand() },
            openInTerminal: { [weak self] in self?.openInTerminal() },
            openNotificationSettings: { [weak self] in self?.openNotificationSettings() },
            quit: { NSApp.terminate(nil) }
        )
        let host = NSHostingController(rootView: PopoverView(store: store, actions: actions))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        observers.append(NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: statusItem.button?.window, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.logPlacement() } })
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.logPlacement() }

        notifier.start()
        updateHotKey()
        updateIcon()
        observe()
        fetchNow()
    }

    private func updateHotKey() {
        if Settings.hotKey, hotKey == nil {
            hotKey = HotKey { [weak self] in MainActor.assumeIsolated { self?.togglePopover() } }
        } else if !Settings.hotKey {
            hotKey = nil
        }
    }

    // MARK: Fetching

    private func fetchNow() {
        store.refresh()
        schedule()
    }

    /// The next fetch, `Settings.interval` from now.
    private func schedule() {
        timer?.invalidate()
        let interval = Settings.interval
        lastInterval = interval
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.store.refresh()
                self.store.nextFetch = Date().addingTimeInterval(interval)
            }
        }
        timer.tolerance = min(5, interval / 10)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        store.nextFetch = Date().addingTimeInterval(interval)
    }

    private func observe() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // The network comes back a few seconds after the lid opens.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                MainActor.assumeIsolated { self?.fetchNow() }
            }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.updateHotKey()
                if Settings.interval != self.lastInterval {
                    self.schedule()
                }
            }
        })
    }

    // MARK: Menu bar item

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        let badge = store.badge
        button.image = StatusIcon.image(for: badge, loaded: store.report != nil || store.error != nil)
        button.setAccessibilityLabel(badge.accessibilityLabel)
        var tooltip = store.report?.summary ?? "Fetching your merge requests…"
        if let error = store.error {
            tooltip += "\nLast fetch failed: \(error)"
        }
        button.toolTip = tooltip
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showMenu()
        } else {
            togglePopover(fromItem: true)
        }
    }

    private static let log = Logger(subsystem: "io.github.tomycesaille.PrtopBar", category: "menu bar")

    /// The item hides when the menu bar is full, which a notch makes common,
    /// when PrtopBar is not allowed in it, or when a menu bar manager hides it.
    private var itemIsVisible: Bool {
        guard let window = statusItem.button?.window else { return false }
        return window.occlusionState.contains(.visible) && window.frame.height > 0
    }

    private func logPlacement() {
        let frame = statusItem.button?.window.map { NSStringFromRect($0.frame) } ?? "none"
        Self.log.notice("menu bar item \(self.itemIsVisible ? "shown" : "hidden", privacy: .public) at \(frame, privacy: .public)")
    }

    /// Where the popover drops from when the item is hidden: the top centre of
    /// the screen under the pointer.
    private lazy var anchor: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient]
        return panel
    }()

    private func showAnchor() -> NSView? {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(pointer, $0.frame, false) })
            ?? NSScreen.main else { return nil }
        anchor.setFrameOrigin(NSPoint(x: screen.frame.midX, y: screen.visibleFrame.maxY - 1))
        anchor.orderFrontRegardless()
        return anchor.contentView
    }

    /// A click proves the item is on screen; the hot key works without it.
    private func togglePopover(fromItem: Bool = false) {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let view = fromItem || itemIsVisible ? statusItem.button : showAnchor() else { return }
        if let fetched = store.lastFetched, Date().timeIntervalSince(fetched) > 15 {
            fetchNow()
        }
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate()
        Task {
            let blocked = await notifier.isBlocked()
            store.bannersBlocked = blocked
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Fetch Now", action: #selector(menuFetch), keyEquivalent: "r").target = self
        menu.addItem(withTitle: "Open prtop in Terminal", action: #selector(menuTerminal), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Set the prtop Command…", action: #selector(menuCommand), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit PrtopBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuFetch() { fetchNow() }
    @objc private func menuTerminal() { openInTerminal() }
    @objc private func menuCommand() { editCommand() }

    // MARK: NSPopoverDelegate

    func popoverDidClose(_ notification: Notification) {
        store.markSeen()
        anchor.orderOut(nil)
    }

    /// Dragging the popover away leaves it open as a window of its own.
    func popoverShouldDetach(_ popover: NSPopover) -> Bool { true }

    // MARK: Actions

    private func open(_ url: URL) {
        NSWorkspace.shared.open(url)
        if popover.isShown && !popover.isDetached {
            popover.performClose(nil)
        }
    }

    private func editCommand() {
        let alert = NSAlert()
        alert.messageText = "The prtop command"
        alert.informativeText = "PrtopBar runs this command with --json added, through /bin/sh, with your login shell's PATH. Leave it empty for prtop."
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 380, height: 24))
        field.stringValue = UserDefaults.standard.string(forKey: Settings.Key.command) ?? ""
        field.placeholderString = "prtop"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        UserDefaults.standard.set(field.stringValue.trimmingCharacters(in: .whitespaces), forKey: Settings.Key.command)
        fetchNow()
    }

    /// prtop's live view in iTerm when it is installed, in Terminal otherwise,
    /// through a `.command` file: opening a file needs no Automation permission.
    private func openInTerminal() {
        let script = FileManager.default.temporaryDirectory.appendingPathComponent("prtop.command")
        let body = "#!/bin/zsh -l\nclear\n\(Settings.command)\n"
        do {
            try body.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        } catch {
            return
        }
        let workspace = NSWorkspace.shared
        let terminal = workspace.urlForApplication(withBundleIdentifier: "com.googlecode.iterm2")
            ?? workspace.urlForApplication(withBundleIdentifier: "com.apple.Terminal")
        guard let terminal else { return }
        workspace.open([script], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }

    private func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private func anotherInstanceRuns() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        let mine = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .contains { $0.processIdentifier != mine }
    }
}
