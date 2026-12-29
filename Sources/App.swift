import SwiftUI
import ServiceManagement

private final class ControlWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    var hotKey: HotKey?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if hotKey?.handleLocal(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}

@main
@MainActor
final class Pang: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let recorder = Recorder()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var hotKey: HotKey!
    private let panel = ControlWindow(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                      backing: .buffered, defer: false)
    private let toast = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    private var ticker: Timer?
    private var dismiss: Task<Void, Never>?

    static func main() {
        let app = NSApplication.shared
        let delegate = Pang()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        hotKey = HotKey { [weak self] in self?.recorder.toggle() }
        for window in [panel, toast] {
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.hidesOnDeactivate = false
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            window.isReleasedWhenClosed = false
        }
        panel.title = "Pang"
        panel.hotKey = hotKey
        panel.delegate = self
        panel.isMovableByWindowBackground = true
        let content = NSHostingView(rootView: Panel(recorder: recorder, keys: hotKey.symbols) { [weak self] in
            self?.panel.orderOut(nil)
        })
        panel.contentView = content
        panel.setContentSize(content.fittingSize)
        toast.ignoresMouseEvents = true
        status.button?.target = self
        status.button?.action = #selector(togglePanel)
        recorder.phaseChanged = { [weak self] in self?.updateStatus() }
        recorder.notify = { [weak self] message in self?.showToast(message) }
        recorder.problem = { [weak self] text, privacy in self?.alert(text, privacy: privacy) }
        updateStatus()
        if SMAppService.mainApp.status != .enabled {
            showPanel(centered: true)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel(centered: true)
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        recorder.phase == .idle ? .terminateNow : .terminateCancel
    }

    func windowDidResignKey(_ notification: Notification) {
        panel.orderOut(nil)
    }

    @objc private func togglePanel() {
        if panel.isVisible { panel.orderOut(nil) }
        else { showPanel(centered: false) }
    }

    private func showPanel(centered: Bool) {
        if recorder.phase == .idle { recorder.last = Clips.latest() }
        if !centered, let button = status.button, let window = button.window, let screen = window.screen {
            let buttonRect = window.convertToScreen(button.convert(button.bounds, to: nil))
            let frame = screen.visibleFrame
            let width = panel.frame.width
            let x = min(max(buttonRect.midX - width / 2, frame.minX + 8), frame.maxX - width - 8)
            panel.setFrameTopLeftPoint(NSPoint(x: x, y: buttonRect.minY - 6))
        } else { panel.center() }
        panel.makeKeyAndOrderFront(nil)
    }

    private func updateStatus() {
        ticker?.invalidate()
        ticker = nil
        let button = status.button
        button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        button?.title = ""
        button?.imagePosition = .imageLeading
        let symbol: String
        var hint = "Pang  " + hotKey.symbols.joined()
        switch recorder.phase {
        case .idle: symbol = "record.circle"
        case .choosing, .preparing:
            panel.orderOut(nil)
            toast.orderOut(nil)
            symbol = "ellipsis.circle"
        case .recording(let start):
            symbol = "stop.circle.fill"
            hint = "Stopp opptak  " + hotKey.symbols.joined()
            let timer = Timer(timeInterval: 1, repeats: true) { [weak button] _ in
                let elapsed = max(0, Int(-start.timeIntervalSinceNow))
                button?.title = String(format: " %02d:%02d", elapsed / 60, elapsed % 60)
            }
            ticker = timer
            RunLoop.main.add(timer, forMode: .common)
            timer.fire()
            showToast(recorder.mic ? "Opptak med mikrofon" : "Opptak uten lyd", recording: true)
        case .finishing:
            panel.orderOut(nil)
            symbol = "ellipsis.circle"
        }
        button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: hint)
        button?.contentTintColor = ticker != nil ? .systemRed : nil
        button?.toolTip = hint
    }

    private func showToast(_ message: String, recording: Bool = false) {
        dismiss?.cancel()
        let content = NSHostingView(rootView: Toast(message: message, recording: recording))
        toast.contentView = content
        toast.setContentSize(content.fittingSize)
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            toast.setFrameOrigin(NSPoint(x: frame.midX - toast.frame.width / 2, y: frame.minY + 42))
        }
        toast.orderFrontRegardless()
        dismiss = Task {
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            toast.orderOut(nil)
        }
    }

    private func alert(_ message: String, privacy: String?) {
        let box = NSAlert()
        box.messageText = "Pang"
        box.informativeText = message
        box.addButton(withTitle: privacy == nil ? "OK" : "Åpne Systeminnstillinger")
        if privacy != nil { box.addButton(withTitle: "Lukk") }
        NSApp.activate(ignoringOtherApps: true)
        if box.runModal() == .alertFirstButtonReturn, let privacy,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(privacy)") {
            NSWorkspace.shared.open(url)
        }
        showPanel(centered: true)
    }
}
