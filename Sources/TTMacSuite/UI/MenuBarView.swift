import SwiftUI

struct MenuBarView: View {
    @ObservedObject private var permissions = PermissionsManager.shared
    @ObservedObject private var launchAtLogin = LaunchAtLoginManager.shared
    @ObservedObject private var clipboard = ClipboardManager.shared
    @ObservedObject private var tweaks = SystemTweaks.shared

    @AppStorage(SettingsKeys.mouseEnabled) private var mouseEnabled = true
    @AppStorage(SettingsKeys.mouseReverse) private var mouseReverse = true
    @AppStorage(SettingsKeys.mouseLinear) private var mouseLinear = true
    @AppStorage(SettingsKeys.mouseLines) private var mouseLines = 3.0
    @AppStorage(SettingsKeys.dockEnabled) private var dockEnabled = true
    @AppStorage(SettingsKeys.dockMode) private var dockMode = "minimize"
    @AppStorage(SettingsKeys.windowEnabled) private var windowEnabled = true
    @AppStorage(SettingsKeys.clipboardEnabled) private var clipboardEnabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            Divider()
            modules
            Divider()
            systemTweaks
            if clipboardEnabled {
                Divider()
                clipboardHistory
            }
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 340)
        .toggleStyle(.switch)
        .controlSize(.small)
        .onAppear {
            permissions.refresh()
            launchAtLogin.refresh()
            tweaks.refresh()
        }
    }

    // MARK: - Bölümler

    private var header: some View {
        HStack {
            Text("TTMacSuite").font(.headline)
            Spacer()
            if permissions.isTrusted {
                Label("Erişilebilirlik açık", systemImage: "checkmark.shield.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else {
                Button {
                    permissions.requestAccess()
                } label: {
                    Label("İzin ver", systemImage: "exclamationmark.shield.fill")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .help("Sistem Ayarları > Gizlilik ve Güvenlik > Erişilebilirlik'i açar")
            }
        }
    }

    private var modules: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Modüller")

            row("Fare motoru (harici fare)", systemImage: "computermouse", isOn: $mouseEnabled, needsAX: true)
            if mouseEnabled {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Ters kaydırma", isOn: $mouseReverse)
                    Toggle("İvmesiz, sabit satır adımı", isOn: $mouseLinear)
                    if mouseLinear {
                        HStack {
                            Text("Satır: \(Int(mouseLines))")
                                .monospacedDigit()
                                .frame(width: 56, alignment: .leading)
                            Slider(value: $mouseLines, in: 1...10, step: 1)
                        }
                    }
                }
                .font(.callout)
                .padding(.leading, 26)
            }

            row("Dock'a tıkla → küçült / gizle", systemImage: "dock.rectangle", isOn: $dockEnabled, needsAX: true)
            if dockEnabled {
                Picker("", selection: $dockMode) {
                    Text("Küçült (animasyonlu)").tag("minimize")
                    Text("Gizle (⌘H gibi)").tag("hide")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.leading, 26)
            }
            row("Pencere yaslama  ⌃⌥ ← → ↩", systemImage: "rectangle.split.2x1", isOn: $windowEnabled, needsAX: true)
            row("Pano geçmişi", systemImage: "doc.on.clipboard", isOn: $clipboardEnabled, needsAX: false)
        }
    }

    private var systemTweaks: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Sistem ayarları")
            tweakRow("Basılı tutunca tuş tekrarı", note: "Uygulamaları yeniden açınca geçerli olur",
                     isOn: Binding(get: { tweaks.keyRepeat }, set: { tweaks.setKeyRepeat($0) }))
            tweakRow("Dock gecikmesi 0", note: "Dock yeniden başlatılır",
                     isOn: Binding(get: { tweaks.dockNoDelay }, set: { tweaks.setDockNoDelay($0) }))
            tweakRow("Finder: uzantılar + yol çubuğu", note: "Finder yeniden başlatılır",
                     isOn: Binding(get: { tweaks.finderExtras }, set: { tweaks.setFinderExtras($0) }))
        }
    }

    private var clipboardHistory: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                sectionTitle("Pano geçmişi")
                Spacer()
                if !clipboard.items.isEmpty {
                    Button("Temizle") { clipboard.clear() }
                        .buttonStyle(.link)
                        .font(.caption)
                }
            }
            if clipboard.items.isEmpty {
                Text("Henüz kopyalanan metin yok")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(clipboard.items, id: \.self) { item in
                            ClipboardRow(text: item) { clipboard.copy(item) }
                        }
                    }
                }
                .frame(maxHeight: 170)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Oturum açılışında başlat", isOn: Binding(
                get: { launchAtLogin.isEnabled },
                set: { launchAtLogin.setEnabled($0) }
            ))
            if launchAtLogin.needsApproval {
                Button("Giriş Öğeleri'nde onay ver…") { launchAtLogin.openLoginItemsSettings() }
                    .buttonStyle(.link)
                    .font(.caption)
            }
            if let error = launchAtLogin.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Text("v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Çıkış") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
    }

    // MARK: - Yardımcı görünümler

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func row(_ title: String, systemImage: String, isOn: Binding<Bool>, needsAX: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle(isOn: isOn) {
                Label(title, systemImage: systemImage)
            }
            if needsAX && isOn.wrappedValue && !permissions.isTrusted {
                Text("Erişilebilirlik izni bekleniyor")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.leading, 26)
            }
        }
    }

    private func tweakRow(_ title: String, note: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                Text(note).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ClipboardRow: View {
    let text: String
    let action: () -> Void
    // Not: macOS 27 SDK'da @State bir makro; eklentisi yalnızca Xcode'da var,
    // Command Line Tools ile derlenebilmesi için ObservableObject kullanılıyor.
    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            Text(text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " ⏎ "))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(hover.isOn ? Color.accentColor.opacity(0.18) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .font(.callout)
        .onHover { hover.isOn = $0 }
        .help("Panoya kopyala")
    }
}

private final class HoverState: ObservableObject {
    @Published var isOn = false
}
