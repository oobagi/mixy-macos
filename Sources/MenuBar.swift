import Combine
import SwiftUI
import ServiceManagement

@main
struct Mixy: App {
    @NSApplicationDelegateAdaptor(MenuBar.self) private var menuBar
    var body: some Scene { Settings { EmptyView() } }
}

@MainActor
final class MenuBar: NSObject, NSApplicationDelegate {
    private let mixer = Mixer()
    private let updater = Updater()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var iconObserver: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        iconObserver = updater.$release.sink { [weak button] release in
            button?.image = release == nil ? MixyMark.menuIcon : MixyMark.updateIcon
            button?.setAccessibilityLabel(release == nil ? "Mixy" : "Mixy, update available")
        }
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView:
            Panel(mixer: mixer, updater: updater) { [weak self] in
                self?.menu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
            })
    }

    @objc private func clicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            popover.performClose(nil)
            item.menu = menu()
            defer { item.menu = nil }
            button.performClick(nil)
        } else if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func menu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            entry.target = self
            return entry
        }
        _ = add("About Mixy", #selector(about))
        add(updater.checking ? "Checking…" : "Check for Updates…", #selector(checkUpdates))
            .isEnabled = !updater.installing && !updater.checking
        menu.addItem(.separator())
        add("Launch at Login", #selector(toggleLogin)).state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        add("Quit Mixy", #selector(quit), key: "q").isEnabled = !updater.installing
        return menu
    }

    @objc private func about() {
        popover.performClose(nil)
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func checkUpdates() {
        popover.performClose(nil)
        Task {
            do {
                try await updater.check(manual: true)
                if let release = updater.release {
                    let alert = NSAlert()
                    alert.messageText = "Mixy \(release.version) is available"
                    alert.informativeText = "You’re using Mixy \(updater.version)."
                    alert.addButton(withTitle: "Install and Restart")
                    alert.addButton(withTitle: "Later")
                    NSApp.activate()
                    if alert.runModal() == .alertFirstButtonReturn { updater.install() }
                } else {
                    message("Mixy is up to date", "You’re using Mixy \(updater.version).")
                }
            } catch {
                message("Couldn’t check for updates", error.localizedDescription)
            }
        }
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                if service.status != .requiresApproval { try service.register() }
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch {
            message("Couldn’t change Launch at Login", error.localizedDescription)
        }
    }

    private func message(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate()
        alert.runModal()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) { mixer.stop() }
}
