# TTMacSuite

Hafif, sıfır dış bağımlılıklı bir macOS menü çubuğu uygulaması. LinearMouse, AltTab ve benzeri yardımcı araçların ihtiyaç duyulan kısımlarını tek bir yerel uygulamada toplar.

## Modüller

| Modül | Ne yapar |
| --- | --- |
| Fare motoru | Yalnızca harici farede ters kaydırma ve ivmesiz, sabit satır adımı (1–10 satır). Trackpad'e ve Magic Mouse'a dokunmaz. |
| Dock'a tıkla | Öndeki uygulamanın Dock simgesine tıklayınca pencereleri animasyonla küçültür, tekrar tıklayınca geri getirir. İsteğe bağlı olarak ⌘H gibi gizler. Tam ekran pencerelere dokunmaz (macOS buna izin vermez). |
| Pencere yaslama | `⌃⌥←` sol yarı, `⌃⌥→` sağ yarı, `⌃⌥↩` tam alan. |
| Pano geçmişi | Son 20 kopyalanan metni bellekte tutar (diske yazmaz). Parola yöneticilerinin gizli işaretli kopyalarını atlar. |
| Sistem ayarları | Basılı tutunca tuş tekrarı, Dock gizleme gecikmesi 0, Finder'da uzantılar ve yol çubuğu. |

Ayrıca: Erişilebilirlik izin rozeti, oturum açılışında başlatma (`SMAppService`).

## Gereksinimler

- macOS 14 veya üstü
- Swift araç zinciri: Xcode ya da yalnızca Command Line Tools (`xcode-select --install`)

## Yeni bir Mac'te kurulum

```bash
git clone https://github.com/tolgatitizz/TTMacSuite.git ~/Projeler/TTMacSuite
cd ~/Projeler/TTMacSuite
./tools/create-signing-cert.sh   # bir kez: yerel imzalama sertifikası
./build.sh                       # derle, /Applications'a kur, başlat
```

Sonra **Sistem Ayarları › Gizlilik ve Güvenlik › Erişilebilirlik** altından TTMacSuite'e izin verin.

### Neden yerel sertifika?

Ad-hoc imzalı (`codesign --sign -`) uygulamaların kimliği her derlemede değişir. Bu yüzden macOS her yeniden derlemede Erişilebilirlik iznini geçersiz sayar. `tools/create-signing-cert.sh` giriş anahtar zincirine yalnızca o Mac'te geçerli, kendinden imzalı bir kod imzalama sertifikası ekler. `build.sh` bu sertifika varsa onu kullanır, böylece izin bir kez verilir. Sertifika yoksa ad-hoc imzaya döner.

Sertifikanın özel anahtarı depoda değildir; her Mac kendi sertifikasını üretir.

## Proje yapısı

```
Package.swift                 SwiftPM, harici paket yok
Resources/                    Info.plist, uygulama ikonu, menü çubuğu logosu
Sources/TTMacSuite/
  TTMacSuiteApp.swift         MenuBarExtra giriş noktası (LSUIElement)
  Core/                       İzinler, oturum açılışı, olay yakalayıcı, ayarlar
  Modules/                    Fare, Dock, pencere, pano, sistem ayarları
  UI/MenuBarView.swift        340 pt genişliğinde SwiftUI panel
tools/                        İkon üretici, imzalama sertifikası betiği
build.sh                      Derle → paketle → imzala → kur → başlat
```

## Notlar

- Kayıtlar: `/usr/bin/log show --last 10m --predicate 'subsystem == "com.ttmacsuite.app"'` (zsh'de `log` yerleşik bir komut olduğu için tam yol gerekir).
- Command Line Tools ile derlerken macOS 27 SDK'sındaki `@State` makrosunun eklentisi bulunmaz; arayüz kodu bu yüzden `@State` kullanmaz.
- Logo: AgensTown markasına aittir.
