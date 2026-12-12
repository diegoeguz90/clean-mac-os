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

echo "==> 2. Compilando CleanMacApp y cleanmac CLI en modo release (arm64)..."
cd "$ROOT_DIR"
swift build -c release
RELEASE_BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$RELEASE_BIN_DIR/CleanMacApp"
CLI_BIN_PATH="$RELEASE_BIN_DIR/cleanmac"

echo "==> 3. Ensamblando $APP_NAME..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/CleanMacApp"
cp "$CLI_BIN_PATH" "$APP_BUNDLE/Contents/MacOS/cleanmac"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ICNS_OUT" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
printf "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"
chmod +x "$APP_BUNDLE/Contents/MacOS/CleanMacApp" "$APP_BUNDLE/Contents/MacOS/cleanmac"

echo "==> 4. Aplicando firma ad-hoc local..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> 5. Instalando en /Applications/$APP_NAME..."
rm -rf "/Applications/$APP_NAME"
ditto "$APP_BUNDLE" "/Applications/$APP_NAME"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/$APP_NAME" || true

mkdir -p "$HOME/.local/bin"
ln -sf "/Applications/$APP_NAME/Contents/MacOS/cleanmac" "$HOME/.local/bin/cleanmac"
if [[ -w "/usr/local/bin" ]]; then
    ln -sf "/Applications/$APP_NAME/Contents/MacOS/cleanmac" "/usr/local/bin/cleanmac"
fi

echo "✅ Listo: /Applications/$APP_NAME y CLI cleanmac instalados y firmados."
