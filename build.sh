#!/bin/zsh
# TTMacSuite: derle → .app paketle → ad-hoc imzala → /Applications'a kur → başlat
set -euo pipefail

cd "${0:A:h}"

APP_NAME="TTMacSuite"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"
DEST="/Applications/$APP_NAME.app"

echo "==> swift build -c release"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "==> $APP paketleniyor"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns Resources/MenuBarIcon.svg "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"
chmod 755 "$APP/Contents/MacOS/$APP_NAME"

# Yerel sertifika varsa onunla imzala (izinler yeniden derlemede korunur),
# yoksa ad-hoc imzala. Sertifika için: tools/create-signing-cert.sh
SIGN_ID="TTMacSuite Local Signing"
if security find-identity -p codesigning | grep -q "$SIGN_ID"; then
    echo "==> \"$SIGN_ID\" ile imzalanıyor"
    codesign --force --deep --timestamp=none --identifier com.ttmacsuite.app --sign "$SIGN_ID" "$APP"
else
    echo "==> Ad-hoc imzalanıyor (her derlemede Erişilebilirlik izni yenilenmeli)"
    codesign --force --deep --sign - "$APP"
fi
codesign --verify --strict "$APP" 2>/dev/null || codesign -dv "$APP"

echo "==> $DEST konumuna kuruluyor"
if pgrep -x "$APP_NAME" >/dev/null; then
    pkill -x "$APP_NAME" || true
    sleep 1
fi
rm -rf "$DEST"
mv "$APP" "$DEST"

echo "==> Başlatılıyor"
open "$DEST"
echo "Tamam. Sistem Ayarları > Gizlilik ve Güvenlik > Erişilebilirlik altından TTMacSuite'e izin verin."
