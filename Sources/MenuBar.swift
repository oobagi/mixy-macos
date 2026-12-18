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
    private let panel = MixerPanel()
    private var iconObserver: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else { return }
        button.wantsLayer = true
        button.layer?.cornerRadius = button.bounds.height / 2
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        iconObserver = updater.$release.sink { [weak button] release in
            button?.image = release == nil ? MixyMark.menuIcon : MixyMark.updateIcon
            button?.setAccessibilityLabel(release == nil ? "Mixy" : "Mixy, update available")
        }
        panel.setContent(
            Panel(mixer: mixer, updater: updater) { [weak self] in
                self?.menu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
            }
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { [weak panel] size in
                panel?.resize(to: size)
            })
    }

    @objc private func clicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            panel.orderOut(nil)
            item.menu = menu()
            defer { item.menu = nil }
            button.performClick(nil)
        } else if panel.isVisible {
            panel.orderOut(nil)
        } else {
            mixer.refresh()
            panel.show(below: button)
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
        panel.orderOut(nil)
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func checkUpdates() {
        panel.orderOut(nil)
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

private final class MixerPanel: NSPanel {
    private weak var anchor: NSStatusBarButton?
    private let backdrop = NSVisualEffectView()

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        backdrop.material = .menu
        backdrop.blendingMode = .behindWindow
        backdrop.state = .active
        backdrop.wantsLayer = true
        backdrop.layer?.cornerRadius = 15
        backdrop.layer?.cornerCurve = .continuous
        backdrop.layer?.masksToBounds = true
        backdrop.layer?.borderWidth = 0.5
        backdrop.layer?.borderColor = NSColor.gray.withAlphaComponent(0.55).cgColor
        contentView = backdrop
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    }

    func setContent(_ content: some View) {
        let host = NSHostingView(rootView: content)
        host.autoresizingMask = [.width, .height]
        host.frame = backdrop.bounds
        backdrop.addSubview(host)
    }

    override var canBecomeKey: Bool { true }

    func show(below button: NSStatusBarButton) {
        anchor = button
        guard let host = backdrop.subviews.first else { return }
        resize(to: host.fittingSize)
        makeKeyAndOrderFront(nil)
        button.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.16).cgColor
    }

    func resize(to size: CGSize) {
        guard let window = anchor?.window, let screen = window.screen else { return }
        let bounds = screen.frame
        let x = min(max(window.frame.midX - size.width / 2, bounds.minX + 4), bounds.maxX - size.width - 4)
        let top = min(window.frame.minY, screen.visibleFrame.maxY)
        setFrame(NSRect(x: x.rounded(), y: top - size.height, width: size.width, height: size.height), display: true)
        invalidateShadow()
    }

    override func resignKey() {
        super.resignKey()
        anchor?.layer?.backgroundColor = nil
        anchor = nil
        if isVisible { orderOut(nil) }
    }

    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}
