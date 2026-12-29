import Carbon
import AppKit

final class HotKey {
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void
    private(set) var symbols = [String]()

    init(action: @escaping () -> Void) {
        self.action = action
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let status = InstallEventHandler(target, { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                id.signature == 0x50414E47 else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue().action()
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return }
        let id = EventHotKeyID(signature: 0x50414E47, id: 1)
        for (modifiers, keys) in [(controlKey | optionKey, ["⌃", "⌥", "R"]),
                                  (controlKey | optionKey | cmdKey, ["⌃", "⌥", "⌘", "R"])] {
            if RegisterEventHotKey(UInt32(kVK_ANSI_R), UInt32(modifiers), id, target, 0, &key) == noErr {
                symbols = keys
                break
            }
        }
    }

    // A key sent directly to the floating panel may bypass the system-wide handler.
    func handleLocal(_ event: NSEvent) -> Bool {
        var modifiers: NSEvent.ModifierFlags = [.control, .option]
        if symbols.contains("⌘") { modifiers.insert(.command) }
        guard !symbols.isEmpty, event.keyCode == kVK_ANSI_R,
              event.modifierFlags.intersection([.control, .option, .command, .shift]) == modifiers else {
            return false
        }
        if !event.isARepeat { action() }
        return true
    }

    deinit {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
    }
}
