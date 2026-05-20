import AppKit
import Carbon.HIToolbox

/// Registers a single global hotkey via Carbon (works on Apple Silicon, no entitlements needed).
final class HotKey {
    struct Combo: Codable, Equatable {
        var keyCode: UInt32       // Carbon virtual key code (e.g. kVK_ANSI_N)
        var modifiers: UInt32     // Carbon mod mask (cmdKey, optionKey, ...)

        static let optionCommandN = Combo(
            keyCode: UInt32(kVK_ANSI_N),
            modifiers: UInt32(cmdKey | optionKey)
        )
    }

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var onFire: (() -> Void)?
    private static var nextID: UInt32 = 1
    private let id: UInt32

    init() {
        id = HotKey.nextID
        HotKey.nextID += 1
    }

    func register(_ combo: Combo, handler: @escaping () -> Void) {
        unregister()
        self.onFire = handler

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            { (_, eventRef, userData) -> OSStatus in
                guard let userData = userData else { return noErr }
                let me = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
                var hkID = EventHotKeyID()
                GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hkID
                )
                if hkID.id == me.id { me.onFire?() }
                return noErr
            },
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )

        let hkID = EventHotKeyID(signature: OSType(0x4E424152) /* 'NBAR' */, id: id)
        RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers,
            hkID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let handler = handlerRef {
            RemoveEventHandler(handler)
            handlerRef = nil
        }
        onFire = nil
    }

    deinit { unregister() }
}
