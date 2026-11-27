import Cocoa
import ApplicationServices
import Carbon

/// ⌃⌥← sol yarı, ⌃⌥→ sağ yarı, ⌃⌥↩ tam ekran (menü çubuğu ve Dock hariç alan).
final class WindowManager {
    static let shared = WindowManager()

    enum Action: UInt32 {
        case leftHalf = 1
        case rightHalf = 2
        case maximize = 3
    }

    fileprivate static let signature: OSType = 0x5454_4D53 // "TTMS"

    private var hotKeys: [EventHotKeyRef] = []
    private var handlerRef: EventHandlerRef?

    var isRunning: Bool { !hotKeys.isEmpty }

    func start() {
        guard hotKeys.isEmpty else { return }
        installHandlerIfNeeded()
        let modifiers = UInt32(controlKey | optionKey)
        register(kVK_LeftArrow, modifiers, .leftHalf)
        register(kVK_RightArrow, modifiers, .rightHalf)
        register(kVK_Return, modifiers, .maximize)
        register(kVK_ANSI_KeypadEnter, modifiers, .maximize)
    }

    func stop() {
        hotKeys.forEach { UnregisterEventHotKey($0) }
        hotKeys.removeAll()
    }

    private func register(_ keyCode: Int, _ modifiers: UInt32, _ action: Action) {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: action.rawValue)
        let status = RegisterEventHotKey(UInt32(keyCode), modifiers, id, GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref {
            hotKeys.append(ref)
        } else {
            NSLog("TTMacSuite: kısayol kaydedilemedi (tuş \(keyCode), hata \(status))")
        }
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id
            )
            guard status == noErr, id.signature == WindowManager.signature,
                  let action = WindowManager.Action(rawValue: id.id) else { return OSStatus(eventNotHandledErr) }
            WindowManager.shared.perform(action)
            return noErr
        }, 1, &spec, nil, &handlerRef)
    }

    // MARK: - Pencere taşıma

    func perform(_ action: Action) {
        guard AXIsProcessTrusted() else {
            PermissionsManager.shared.requestAccess()
            return
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return }
        let window = value as! AXUIElement

        guard let primary = NSScreen.screens.first,
              let screen = screen(for: window, primaryHeight: primary.frame.height) ?? NSScreen.main
        else { return }

        // Cocoa (sol alt köken) → AX (sol üst köken)
        let visible = screen.visibleFrame
        var target = CGRect(
            x: visible.minX,
            y: primary.frame.height - visible.maxY,
            width: visible.width,
            height: visible.height
        )
        switch action {
        case .leftHalf:
            target.size.width = (visible.width / 2).rounded(.down)
        case .rightHalf:
            let half = (visible.width / 2).rounded(.down)
            target.origin.x = visible.maxX - half
            target.size.width = half
        case .maximize:
            break
        }

        // Boyut → konum → boyut: ekran kenarında boyut sınırlamasına takılmamak için.
        setSize(window, target.size)
        setPosition(window, target.origin)
        setSize(window, target.size)
    }

    private func screen(for window: AXUIElement, primaryHeight: CGFloat) -> NSScreen? {
        guard let origin = pointAttribute(window, kAXPositionAttribute),
              let size = sizeAttribute(window, kAXSizeAttribute) else { return nil }
        let center = CGPoint(x: origin.x + size.width / 2, y: primaryHeight - (origin.y + size.height / 2))
        return NSScreen.screens.first { $0.frame.contains(center) }
    }

    private func pointAttribute(_ element: AXUIElement, _ name: String) -> CGPoint? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success, let value else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    private func sizeAttribute(_ element: AXUIElement, _ name: String) -> CGSize? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success, let value else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }

    private func setPosition(_ window: AXUIElement, _ point: CGPoint) {
        var p = point
        if let value = AXValueCreate(.cgPoint, &p) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
        }
    }

    private func setSize(_ window: AXUIElement, _ size: CGSize) {
        var s = size
        if let value = AXValueCreate(.cgSize, &s) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
        }
    }
}
