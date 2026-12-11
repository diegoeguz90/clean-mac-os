#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="CleanMac.app"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
ICON_PNG="$BUILD_DIR/AppIcon_1024.png"
ICNS_OUT="$ROOT_DIR/Resources/AppIcon.icns"

# Use MacOSX26.5.sdk when available in CommandLineTools (avoids SwiftUIMacros dependency in 27.2 SDK without Xcode.app)
if [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi

echo "==> 1. Generando ícono personalizado (.icns)..."
mkdir -p "$BUILD_DIR" "$ICONSET_DIR"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICON_PNG"

for sz in 16 32 128 256 512; do
    sips -z "$sz" "$sz" "$ICON_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z "$sz2" "$sz2" "$ICON_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET_DIR" -o "$ICNS_OUT"
rm -rf "$ICONSET_DIR" "$ICON_PNG"

echo "==> 2. Compilando CleanMacApp en modo release (arm64)..."
cd "$ROOT_DIR"
swift build -c release
BIN_PATH="$(swift build -c release --show-bin-path)/CleanMacApp"

echo "==> 3. Ensamblando $APP_NAME..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/CleanMacApp"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ICNS_OUT" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
printf "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"
chmod +x "$APP_BUNDLE/Contents/MacOS/CleanMacApp"

echo "==> 4. Aplicando firma ad-hoc local..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> 5. Instalando en /Applications/$APP_NAME..."
rm -rf "/Applications/$APP_NAME"
ditto "$APP_BUNDLE" "/Applications/$APP_NAME"

echo "✅ Listo: /Applications/$APP_NAME instalado y firmado."
