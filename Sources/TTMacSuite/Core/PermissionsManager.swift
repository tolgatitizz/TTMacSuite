import Cocoa
import ApplicationServices

/// Erişilebilirlik iznini izler; eksikse sistem istemini ve Sistem Ayarları ekranını açar.
final class PermissionsManager: ObservableObject {
    static let shared = PermissionsManager()

    @Published private(set) var isTrusted: Bool = AXIsProcessTrusted()

    private var timer: Timer?

    private init() {
        // İzin Sistem Ayarları'ndan verildiğinde uygulamayı yeniden başlatmadan algıla.
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted { isTrusted = trusted }
    }

    /// Sistem istemini gösterir ve Gizlilik ve Güvenlik > Erişilebilirlik ekranını açar.
    func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openAccessibilitySettings()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
