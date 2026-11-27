import Foundation

/// `defaults` ile birkaç macOS ayarını okur/yazar ve ilgili servisi yeniden başlatır.
/// Doğruluk kaynağı sistemin kendisidir; arayüz her açılışta buradan okur.
final class SystemTweaks: ObservableObject {
    static let shared = SystemTweaks()

    /// Harf tuşuna basılı tutunca aksan menüsü yerine tekrar (ApplePressAndHoldEnabled = false).
    @Published private(set) var keyRepeat = false
    /// Dock otomatik gizleme gecikmesi 0.
    @Published private(set) var dockNoDelay = false
    /// Finder: tüm uzantılar + yol çubuğu.
    @Published private(set) var finderExtras = false

    private init() { refresh() }

    func refresh() {
        keyRepeat = readBool("-g", "ApplePressAndHoldEnabled") == false
        dockNoDelay = readDouble("com.apple.dock", "autohide-delay") == 0
        finderExtras = readBool("-g", "AppleShowAllExtensions") == true
            && readBool("com.apple.finder", "ShowPathbar") == true
    }

    func setKeyRepeat(_ on: Bool) {
        defaults(["write", "-g", "ApplePressAndHoldEnabled", "-bool", on ? "false" : "true"])
        refresh()
    }

    func setDockNoDelay(_ on: Bool) {
        if on {
            defaults(["write", "com.apple.dock", "autohide-delay", "-float", "0"])
        } else {
            defaults(["delete", "com.apple.dock", "autohide-delay"])
        }
        run("/usr/bin/killall", ["Dock"])
        refresh()
    }

    func setFinderExtras(_ on: Bool) {
        defaults(["write", "-g", "AppleShowAllExtensions", "-bool", on ? "true" : "false"])
        defaults(["write", "com.apple.finder", "ShowPathbar", "-bool", on ? "true" : "false"])
        run("/usr/bin/killall", ["Finder"])
        refresh()
    }

    // MARK: - Yardımcılar

    private func readBool(_ domain: String, _ key: String) -> Bool? {
        guard let out = read(domain, key) else { return nil }
        switch out.lowercased() {
        case "1", "true", "yes": return true
        case "0", "false", "no": return false
        default: return nil
        }
    }

    private func readDouble(_ domain: String, _ key: String) -> Double? {
        read(domain, key).flatMap(Double.init)
    }

    private func read(_ domain: String, _ key: String) -> String? {
        let (status, output) = run("/usr/bin/defaults", ["read", domain, key])
        guard status == 0 else { return nil }
        return output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func defaults(_ args: [String]) {
        run("/usr/bin/defaults", args)
    }

    @discardableResult
    private func run(_ path: String, _ args: [String]) -> (Int32, String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return (-1, "")
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}
