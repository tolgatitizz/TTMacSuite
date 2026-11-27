import Cocoa
import ApplicationServices
import os

/// Dock'ta zaten öndeki uygulamanın simgesine tıklanınca uygulamayı küçültür ya da gizler.
///
/// - Küçült (varsayılan): pencereler Dock'a animasyonla iner. Simgeye yeniden tıklanınca
///   hepsi animasyonla geri gelir.
/// - Gizle: ⌘H gibi anında gizler (macOS gizlemeyi animasyonsuz yapar).
final class DockClickToHide {
    static let shared = DockClickToHide()

    enum Mode: String {
        case minimize
        case hide
    }

    var mode: Mode = .minimize

    private let log = Logger(subsystem: "com.ttmacsuite.app", category: "dock")
    private let systemWide = AXUIElementCreateSystemWide()
    /// mouseDown yutulduysa eşleşen mouseUp da Dock'a ulaşmasın.
    private var swallowNextMouseUp = false

    private lazy var tap = EventTap(types: [.leftMouseDown, .leftMouseUp]) { [weak self] type, event in
        guard let self else { return event }
        return self.handle(type, event)
    }

    private init() {
        // Olay yakalayıcı içinde takılmamak için kısa AX zaman aşımı.
        AXUIElementSetMessagingTimeout(systemWide, 0.25)
    }

    var isRunning: Bool { tap.isRunning }

    @discardableResult func start() -> Bool { tap.start() }
    func stop() {
        tap.stop()
        swallowNextMouseUp = false
    }

    // MARK: - Olay işleme

    private func handle(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        if type == .leftMouseUp {
            if swallowNextMouseUp {
                swallowNextMouseUp = false
                return nil
            }
            return event
        }

        // Değiştirici tuşlu tıklamalar (⌘ ile Finder'da göster vb.) Dock'a aynen gitsin.
        let modifiers: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
        guard event.flags.intersection(modifiers).isEmpty else { return event }

        let point = event.location // Sol üst köşe kökenli global koordinat (AX ile aynı)
        guard let item = dockItem(at: point) else { return event }
        guard let itemURL = urlAttribute(item, kAXURLAttribute) else {
            log.notice("Dock öğesinin URL'si yok: \(self.stringAttribute(item, kAXTitleAttribute) ?? "?", privacy: .public)")
            return event
        }

        let itemPath = normalizedPath(itemURL)
        guard let app = NSWorkspace.shared.runningApplications.first(where: {
            $0.bundleURL.map(normalizedPath) == itemPath
        }) else {
            log.notice("Dock öğesi çalışmıyor: \(itemPath, privacy: .public)")
            return event
        }
        guard app.bundleIdentifier != Bundle.main.bundleIdentifier else { return event }

        let isFront = NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier
        let windows = standardWindows(of: app.processIdentifier)
        // Tam ekran pencereler macOS tarafından küçültülemez ve gizlenemez; hesaba katma.
        let fullScreen = windows.filter { isFullScreen($0) }
        let open = windows.filter { !isMinimized($0) && !isFullScreen($0) }
        let minimized = windows.filter { isMinimized($0) }

        log.notice("""
            Dock tıklaması: \(app.bundleIdentifier ?? "?", privacy: .public) \
            ön=\(isFront) mod=\(self.mode.rawValue, privacy: .public) \
            açık=\(open.count) küçük=\(minimized.count) tamEkran=\(fullScreen.count)
            """)

        // Tüm pencereler küçültülmüşse: tıklama Dock'a gitsin (uygulamayı öne alır),
        // biz de pencerelerin hepsini animasyonla geri getirelim.
        if mode == .minimize, open.isEmpty, fullScreen.isEmpty, !minimized.isEmpty {
            DispatchQueue.main.async {
                minimized.forEach { self.setMinimized($0, false) }
            }
            return event
        }

        // Yalnızca tam ekran pencere varsa yapılacak bir şey yok; Dock'un normal davranışı sürsün.
        guard isFront, open.count > 0 || (mode == .hide && fullScreen.isEmpty) else { return event }

        switch mode {
        case .hide:
            let ok = app.hide()
            log.notice("hide() → \(ok)")
            if !ok { return event }
        case .minimize:
            // AX çağrılarını yakalayıcı geri döndükten sonra yap ki tıklama gecikmesin.
            DispatchQueue.main.async {
                open.forEach { self.minimize($0) }
            }
        }
        swallowNextMouseUp = true
        return nil
    }

    // MARK: - Küçültme

    /// Önce AXMinimized'ı ayarlar; uygulama reddederse pencerenin sarı düğmesine basar.
    private func minimize(_ window: AXUIElement) {
        let result = setMinimized(window, true)
        guard result != .success else { return }
        var button: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXMinimizeButtonAttribute as CFString, &button) == .success,
           let button, CFGetTypeID(button) == AXUIElementGetTypeID() {
            let press = AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString)
            log.notice("AXMinimized hata \(result.rawValue); küçült düğmesi → \(press.rawValue)")
        } else {
            log.notice("AXMinimized hata \(result.rawValue); küçült düğmesi yok")
        }
    }

    // MARK: - AX yardımcıları

    /// Konumdaki Dock uygulama simgesi. Rozet gibi bir alt öğeye denk gelinirse üst öğelere bakar.
    private func dockItem(at point: CGPoint) -> AXUIElement? {
        var element: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &element)
        guard status == .success, var current = element else {
            log.notice("Konumdaki öğe alınamadı (\(Int(point.x)),\(Int(point.y))): AX hata \(status.rawValue)")
            return nil
        }
        var chain: [String] = []
        for _ in 0..<3 {
            if stringAttribute(current, kAXSubroleAttribute) == "AXApplicationDockItem" { return current }
            chain.append("\(stringAttribute(current, kAXRoleAttribute) ?? "?")/\(stringAttribute(current, kAXSubroleAttribute) ?? "-")/\(stringAttribute(current, kAXTitleAttribute) ?? "-")")
            guard let parent = elementAttribute(current, kAXParentAttribute) else { break }
            current = parent
        }
        // Yalnızca Dock'un kendi öğelerinde tanılama kaydı tut.
        var pid: pid_t = 0
        if AXUIElementGetPid(element!, &pid) == .success,
           NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.dock" {
            log.notice("Dock'ta uygulama simgesi bulunamadı: \(chain.joined(separator: " → "), privacy: .public)")
        }
        return nil
    }

    private func standardWindows(of pid: pid_t) -> [AXUIElement] {
        allWindows(of: pid).filter { stringAttribute($0, kAXSubroleAttribute) == (kAXStandardWindowSubrole as String) }
    }

    private func allWindows(of pid: pid_t) -> [AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return [] }
        return windows
    }


    private func isFullScreen(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &value) == .success else {
            return false
        }
        return (value as? Bool) ?? false
    }

    private func isMinimized(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &value) == .success else {
            return false
        }
        return (value as? Bool) ?? false
    }

    @discardableResult
    private func setMinimized(_ window: AXUIElement, _ minimized: Bool) -> AXError {
        AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, minimized as CFBoolean)
    }

    private func normalizedPath(_ url: URL) -> String {
        url.resolvingSymlinksInPath().standardizedFileURL.path
    }

    private func stringAttribute(_ element: AXUIElement, _ name: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func elementAttribute(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func urlAttribute(_ element: AXUIElement, _ name: String) -> URL? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? URL
    }
}
