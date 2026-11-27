import SwiftUI
import Cocoa

@main
struct TTMacSuiteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
        } label: {
            if let logo = Self.menuBarLogo {
                Image(nsImage: logo)
            } else {
                Image(systemName: "command.square")
            }
        }
        .menuBarExtraStyle(.window)
    }

    /// Beyaz AgensTown logosu. Şablon (template) görüntü olduğu için macOS onu
    /// koyu menü çubuğunda beyaz, açık menü çubuğunda siyah çizer.
    private static let menuBarLogo: NSImage? = {
        guard let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "svg"),
              let image = NSImage(contentsOf: url), image.size.height > 0 else { return nil }
        let height: CGFloat = 13
        image.size = NSSize(width: (height * image.size.width / image.size.height).rounded(), height: height)
        image.isTemplate = true
        image.accessibilityDescription = "TTMacSuite"
        return image
    }()
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Info.plist'teki LSUIElement'e ek olarak: paketsiz çalıştırmada da Dock'ta görünmesin.
        NSApp.setActivationPolicy(.accessory)
        SettingsKeys.registerDefaults()
        AppState.shared.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppState.shared.stopAll()
    }
}
