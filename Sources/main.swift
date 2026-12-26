import Cocoa
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let c = Controller()
    var window: NSWindow!
    var status: NSStatusItem!
    var observers = [NSObjectProtocol]()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image =
            NSImage(
                systemSymbolName: "rectangle.and.hand.point.up.left", accessibilityDescription: "Glidepad")
            ?? NSImage(systemSymbolName: "hand.draw", accessibilityDescription: "Glidepad")
        status.button?.toolTip = "Glidepad"
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "Glidepad")
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(
            withTitle: "Quit Glidepad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        let editItem = NSMenuItem()
        main.addItem(editItem)
        editItem.submenu = edit
        for (name, action, key) in [
            ("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
            ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a"),
        ] {
            edit.addItem(withTitle: name, action: Selector(action), keyEquivalent: key)
        }
        NSApp.mainMenu = main
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 956, height: 695),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = "Glidepad"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(Color.bg)
        window.delegate = self
        window.contentView = NSHostingView(rootView: Shell(c: c))
        window.setContentSize(
            NSSize(width: 956, height: min(695, (NSScreen.main?.visibleFrame.height ?? 750) - 40)))
        window.center()
        window.setFrameAutosaveName("GlidepadWindow")
        let nc = NSWorkspace.shared.notificationCenter
        observers.append(
            nc.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main)
            { [weak self] _ in self?.c.actions.noteActivation() })
        observers.append(
            nc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) {
                [weak self] _ in self?.c.release()
            })
        observers.append(
            nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
                [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.c.updateConnection() }
            })
        c.start()
        showWindow()
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, _ key: String = "") {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            entry.target = self
        }
        add("Glidepad  ·  " + c.status, nil)
        add("Hold " + c.prefs.triggerName, nil)
        menu.addItem(.separator())
        add("Open Glidepad…", #selector(showWindow), ",")
        add(c.prefs.enabled ? "Pause" : "Resume", #selector(toggle))
        if !c.trusted {
            add("Allow Accessibility…", #selector(access))
        } else if c.prefs.enabled {
            add("Reconnect trackpads", #selector(reconnect))
        }
        menu.addItem(.separator())
        add("Quit Glidepad", #selector(quit), "q")
    }
    @objc func toggle() { c.prefs.enabled.toggle() }
    @objc func access() { c.requestAccess() }
    @objc func reconnect() { c.updateConnection() }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func showWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }
    func windowWillClose(_ notification: Notification) {
        c.page = .map
        c.release()
        c.flush()
    }
    func applicationDidResignActive(_ notification: Notification) { c.background() }
    func applicationWillTerminate(_ notification: Notification) {
        c.actions.stopSeek()
        c.shutdown()
    }
}
let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
