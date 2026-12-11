# Agents.md — Instrucciones para Agentes de IA

Este documento define las reglas, convenciones y comandos clave para cualquier agente de IA que trabaje en **CleanMac** (`clean-mac-os`).

## 1. Contexto del Proyecto y Toolchain

- **Lenguaje y UI:** Swift 6 (`swift-tools-version: 6.0`) + SwiftUI + AppKit (`macOS 14.0+`, Apple Silicon `arm64`).
- **Estructura SwiftPM:**
  - `Sources/CleanMacCore`: Lógica pura, modelos, seguridad (`PathGuard`) y servicios. **Sin dependencias de UI** (salvo `AppKit` opcional en `SoundService` bajo `#if canImport(AppKit)`).
  - `Sources/CleanMacApp`: Interfaz SwiftUI (`NavigationSplitView`), `MainViewModel` (`@Observable`) y vistas.
  - `Tests/CleanMacCoreTests`: Pruebas unitarias con **Swift Testing** (`import Testing`) sobre directorios temporales.
- **Nota crítica de entorno (Command Line Tools sin Xcode.app):**
  - En este Mac no está instalado `Xcode.app` (`xcodebuild` no está disponible).
  - Para compilar targets SwiftUI (`@State`, `@Bindable`) con Command Line Tools 27.2, **usa `MacOSX26.5.sdk`** para evitar el error `plugin for module 'SwiftUIMacros' not found`:
    ```bash
    SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift test
    ```
  - Para compilar, generar `.icns`, firmar ad-hoc e instalar en `/Applications/CleanMac.app`:
    ```bash
    ./scripts/build_app.sh
    ```

## 2. Reglas de Seguridad Obligatorias

1. **Nunca omitir `PathGuard`:** Toda ruta escaneada o eliminada debe validarse con `PathGuard.canScan(path:config:)` y `PathGuard.canDelete(path:config:)`.
2. **Rutas protegidas por defecto:** `~/Documents`, `~/Desktop`, `~/Library/CloudStorage`, `~/Pictures`, `~/Library/Keychains`, `~/.ssh` y rutas críticas del sistema (`/System`, `/usr`, `/bin`, `/sbin`, `/Library/Apple`, `/private/var/vm`) nunca se escanean ni eliminan salvo autorización explícita en `ScanConfig.explicitlyAllowedProtectedPaths`.
3. **Sin borrados automáticos:** Ninguna acción de diagnóstico debe borrar archivos. Toda limpieza requiere confirmación explícita (*Dry Run*) y debe enviar a la Papelera (`trashItem`) por defecto.
4. **Categorías sensibles desmarcadas:** `~/Downloads`, `/Applications`, `~/Library/Application Support`, `tmutil` snapshots y archivos ≥ `largeFileThresholdMB` deben iniciar con `isSelected = false`.
5. **Pruebas obligatorias:** Todo cambio en `CleanMacCore` debe incluir o actualizar pruebas unitarias en `Tests/CleanMacCoreTests` usando directorios temporales (`FileManager.default.temporaryDirectory`), nunca rutas reales del usuario.

## 3. Convenciones de Código

- Mantener `CleanMacCore` `Sendable` y compatible con Swift 6 strict concurrency.
- Usar `@MainActor` para `MainViewModel` y `SoundService`.
- Preservar la identidad nativa de macOS (modo claro/oscuro automático, `NavigationSplitView`, `ByteCountFormatter`).
