import SwiftUI
import AppKit

@main @MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var status: NSStatusItem!
    private let popover = NSPopover()
    private var model: Model!
    private var timer: Timer?
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        model = Model()
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.autosaveName = "LumaBarStatus"
        if let button = status.button {
            let mark = NSImage(systemSymbolName:"sparkles",accessibilityDescription:"澄空")
            mark?.isTemplate = true
            button.image = mark
            button.toolTip = "澄空 · 缓存清理"
            button.target = self
            button.action = #selector(toggle)
        }
        popover.delegate = self
        popover.behavior = .transient
        popover.appearance = NSAppearance(named:.darkAqua)
        let host = NSHostingController(rootView:Panel(model:model))
        host.sizingOptions = []
        popover.contentViewController = host
        popover.contentSize = NSSize(width:390,height:608)
        timer = Timer.scheduledTimer(withTimeInterval:1800,repeats:true) { [weak self] _ in
            Task { @MainActor in self?.model.tick() }
        }
        timer?.tolerance = 120
        NSWorkspace.shared.notificationCenter.addObserver(self, selector:#selector(wake), name:NSWorkspace.didWakeNotification,object:nil)
        model.tick()
        if !model.busy { model.start() }
    }
    @objc private func wake() { model.tick() }
    @objc private func toggle() {
        if popover.isShown { popover.performClose(nil) } else { show() }
    }
    func show() {
        guard let button = status?.button else { return }
        model.page = .home
        model.visible = true
        if Date().timeIntervalSince(model.stamp ?? .distantPast) > 60 { model.start() }
        popover.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
        popover.contentViewController?.view.window?.makeKey()
    }
    func popoverDidClose(_ notification:Notification) {
        model.visible = false
        model.page = .home
        model.tick()
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool) -> Bool {
        if !popover.isShown { show() }
        return false
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        model?.cleaning == true ? .terminateCancel : .terminateNow
    }
}
