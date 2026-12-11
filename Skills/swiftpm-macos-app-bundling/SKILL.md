---
name: swiftpm-macos-app-bundling
description: Compila, genera ícono .icns, empaqueta un .app nativo en SwiftUI y firma ad-hoc usando Swift Package Manager y Command Line Tools sin depender de Xcode.app.
---

# Empaquetado de `.app` macOS con SwiftPM (sin Xcode.app)

## Cuándo usar esta habilidad
Cuando necesites construir e instalar una app nativa de macOS en Swift + SwiftUI en un entorno que solo tiene **Command Line Tools** (`swift`, `sips`, `iconutil`, `codesign`) sin `Xcode.app`.

## Pasos clave

1. **Evitar fallo de `SwiftUIMacros` en SDK 27.2+ sin Xcode.app:**
   Si el SDK activo es `MacOSX27.2.sdk` y falta `libSwiftUIMacros.dylib`, exporta el SDK 26.x disponible antes de compilar:
   ```bash
   export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
   ```
2. **Generar `.icns` desde un script Swift + `sips` + `iconutil`:**
   - Renderiza un PNG de `1024x1024` con `NSBitmapImageRep`.
   - Crea los tamaños `16, 32, 128, 256, 512` (y sus versiones `@2x`) dentro de `AppIcon.iconset/`.
   - Convierte a `.icns` con `iconutil -c icns AppIcon.iconset -o AppIcon.icns`.
3. **Ensamblar el bundle `.app`:**
   - `Contents/MacOS/<Binary>` (compilado con `swift build -c release`)
   - `Contents/Info.plist` (`CFBundleExecutable`, `CFBundleIdentifier`, `CFBundleIconFile`, `NSPrincipalClass = NSApplication`)
   - `Contents/Resources/AppIcon.icns`
   - `Contents/PkgInfo` (`APPL????`)
4. **Firmar ad-hoc e instalar:**
   ```bash
   codesign --force --deep --sign - build/AppName.app
   codesign --verify --verbose=2 build/AppName.app
   ditto build/AppName.app /Applications/AppName.app
   ```
