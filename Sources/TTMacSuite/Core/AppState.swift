import Foundation
import Combine

/// @AppStorage ile paylaşılan anahtarlar ve varsayılan değerleri.
enum SettingsKeys {
    static let mouseEnabled = "mouse.enabled"
    static let mouseReverse = "mouse.reverse"
    static let mouseLinear = "mouse.linear"
    static let mouseLines = "mouse.lines"
    static let dockEnabled = "dock.enabled"
    static let dockMode = "dock.mode"
    static let windowEnabled = "window.enabled"
    static let clipboardEnabled = "clipboard.enabled"

    static let defaults: [String: Any] = [
        mouseEnabled: true,
        mouseReverse: true,
        mouseLinear: true,
        mouseLines: 3.0,
        dockEnabled: true,
        dockMode: "minimize",
        windowEnabled: true,
        clipboardEnabled: true,
    ]

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: defaults)
    }
}

/// Ayarları modüllere uygular. Ayar ya da izin değiştiğinde modülleri açar/kapatır.
final class AppState {
    static let shared = AppState()

    private var cancellables = Set<AnyCancellable>()

    func start() {
        PermissionsManager.shared.$isTrusted
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyAll() }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .debounce(for: .milliseconds(50), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.applyAll() }
            .store(in: &cancellables)

        applyAll()
    }

    func applyAll() {
        let d = UserDefaults.standard
        let trusted = PermissionsManager.shared.isTrusted

        // Fare motoru (olay yakalayıcı Erişilebilirlik izni ister)
        let mouse = MouseEngine.shared
        mouse.reverse = d.bool(forKey: SettingsKeys.mouseReverse)
        mouse.linear = d.bool(forKey: SettingsKeys.mouseLinear)
        mouse.lines = Int64(max(1, min(10, d.double(forKey: SettingsKeys.mouseLines).rounded())))
        if d.bool(forKey: SettingsKeys.mouseEnabled) && trusted { mouse.start() } else { mouse.stop() }

        // Dock'a tıkla → küçült/gizle (olay yakalayıcı + AX)
        DockClickToHide.shared.mode = DockClickToHide.Mode(rawValue: d.string(forKey: SettingsKeys.dockMode) ?? "") ?? .minimize
        if d.bool(forKey: SettingsKeys.dockEnabled) && trusted {
            DockClickToHide.shared.start()
        } else {
            DockClickToHide.shared.stop()
        }

        // Pencere yaslama: kısayollar izinsiz kaydedilir, pencereyi taşımak için izin gerekir.
        if d.bool(forKey: SettingsKeys.windowEnabled) {
            WindowManager.shared.start()
        } else {
            WindowManager.shared.stop()
        }

        // Pano geçmişi izin istemez.
        if d.bool(forKey: SettingsKeys.clipboardEnabled) {
            ClipboardManager.shared.start()
        } else {
            ClipboardManager.shared.stop()
        }
    }

    func stopAll() {
        MouseEngine.shared.stop()
        DockClickToHide.shared.stop()
        WindowManager.shared.stop()
        ClipboardManager.shared.stop()
    }
}
