import Carbon
import Foundation

/// Global hotkey manager using Carbon `RegisterEventHotKey`.
/// Works in the background without requiring Accessibility permissions.
public final class HotkeyManager {
    public enum Action: UInt32, CaseIterable {
        case captureScreen = 1
        case captureClipboard = 2
        case toggleSpeech = 3
    }

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [Action: EventHotKeyRef] = [:]
    private var callbacks: [Action: () -> Void] = [:]

    public init() {
        installHandler()
    }

    deinit {
        unregisterAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    public func registerDefaultHotkeys(
        onCaptureScreen: @escaping () -> Void,
        onCaptureClipboard: @escaping () -> Void,
        onToggleSpeech: @escaping () -> Void
    ) {
        callbacks[.captureScreen] = onCaptureScreen
        callbacks[.captureClipboard] = onCaptureClipboard
        callbacks[.toggleSpeech] = onToggleSpeech

        // Cmd+Shift+2 (screen), Cmd+Shift+O (clipboard OCR), Cmd+Shift+D (dictate)
        register(action: .captureScreen, keyCode: UInt32(kVK_ANSI_2), modifiers: UInt32(cmdKey | shiftKey))
        register(action: .captureClipboard, keyCode: UInt32(kVK_ANSI_O), modifiers: UInt32(cmdKey | shiftKey))
        register(action: .toggleSpeech, keyCode: UInt32(kVK_ANSI_D), modifiers: UInt32(cmdKey | shiftKey))
    }

    public func register(action: Action, keyCode: UInt32, modifiers: UInt32) {
        if let existing = hotKeyRefs[action] {
            UnregisterEventHotKey(existing)
            hotKeyRefs.removeValue(forKey: action)
        }

        let hotKeyID = EventHotKeyID(signature: FourCharCode(0x534E5054), id: action.rawValue) // 'SNPT'
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref = ref {
            hotKeyRefs[action] = ref
        }
    }

    public func unregisterAll() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func installHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let userData = userData, let event = event else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                if status == noErr, let action = Action(rawValue: hotKeyID.id) {
                    DispatchQueue.main.async {
                        manager.callbacks[action]?()
                    }
                }
                return noErr
            },
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )
    }
}
