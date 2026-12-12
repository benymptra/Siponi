import Foundation
import Carbon
import RenggangCore

@MainActor
public final class GlobalHotKeyManager {
    public enum Action: UInt32 {
        case togglePanel = 1
        case quickNote = 2
        case stopRecording = 3
    }

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [Action: EventHotKeyRef] = [:]
    private var handler: ((Action) -> Void)?

    private static weak var sharedInstance: GlobalHotKeyManager?

    public init() {
        Self.sharedInstance = self
    }

    public func start(settings: AppSettings, onAction: @escaping (Action) -> Void) {
        self.handler = onAction
        installEventHandlerIfNeeded()
        registerAll(from: settings)
    }

    public func registerAll(from settings: AppSettings) {
        unregisterAll()
        register(binding: settings.togglePanelHotKey, action: .togglePanel)
        register(binding: settings.quickNoteHotKey, action: .quickNote)
        register(binding: settings.stopRecordingHotKey, action: .stopRecording)
    }

    public func unregisterAll() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func register(binding: HotKeyBinding, action: Action) {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x524E4747), id: action.rawValue) // 'RNGG'
        let status = RegisterEventHotKey(
            binding.keyCode,
            binding.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let ref = hotKeyRef {
            hotKeyRefs[action] = ref
        }
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let callback: EventHandlerUPP = { _, eventRef, _ in
            guard let eventRef else { return noErr }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            if status == noErr, let action = GlobalHotKeyManager.Action(rawValue: hotKeyID.id) {
                Task { @MainActor in
                    GlobalHotKeyManager.sharedInstance?.handler?(action)
                }
            }
            return noErr
        }
        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
    }
}
