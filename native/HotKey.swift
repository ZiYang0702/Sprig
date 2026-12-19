import Carbon

final class HotKey {
    private static let identifier = EventHotKeyID(signature: 0x53505247, id: 1)
    private var registration: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var onPress: (() -> Void)?

    var isRegistered: Bool { registration != nil }

    func enable(onPress: @escaping () -> Void) -> OSStatus {
        if isRegistered { return noErr }
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        let target = GetApplicationEventTarget()
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(target, { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier
            )
            guard status == noErr, identifier.signature == HotKey.identifier.signature,
                  identifier.id == HotKey.identifier.id else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue().onPress?()
            return noErr
        }, 1, &event, context, &handler)
        guard handlerStatus == noErr else { return handlerStatus }

        self.onPress = onPress
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_Z), UInt32(shiftKey), Self.identifier, target,
            OptionBits(kEventHotKeyExclusive), &registration
        )
        if status != noErr { disable() }
        return status
    }

    func disable() {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registration = nil
        handler = nil
        onPress = nil
    }

    deinit { disable() }
}
