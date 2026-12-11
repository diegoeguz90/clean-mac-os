# CleanMac

Aplicación nativa de macOS (Apple Silicon) construida en **Swift 6** y **SwiftUI** para diagnóstico, limpieza granular y mantenimiento seguro a nivel de software, compilable como bundle `.app` listo para `/Applications`.

## Características principales

- **Identidad nativa macOS:** Barra lateral con `NavigationSplitView`, soporte automático de modo claro/oscuro, ícono personalizado `.icns`, barra de progreso en tiempo real y efectos de sonido sutiles desactivables (`NSSound`).
- **Diagnóstico configurable y concurrente:** Escanea con `TaskGroup` las rutas:
  - `~/Library/Caches`
  - `~/Library/Application Support`
  - `~/Library/Logs`
  - `~/Downloads`
  - `/Applications`
  - Cachés de desarrollo (`Homebrew`, `pip`/`uv`, `npm`, `Hugging Face`, `OrbStack`/`Docker`)
  - Snapshots locales de Time Machine (`tmutil listlocalsnapshots /`)
- **Vista APFS:** Espacio usado, disponible y purgable, más desglose por categoría.
- **Selección granular y Dry Run:** Árbol expandible por categoría, carpeta y archivo con checkboxes y cálculo en tiempo real del espacio a liberar. Las categorías sensibles (`~/Downloads`, `/Applications`, `Application Support`, snapshots) y archivos grandes aparecen **desmarcados por defecto**. Nada se borra sin confirmación explícita (*Dry Run*), enviando a la Papelera por defecto.
- **Desinstalador limpio:** Selecciona o arrastra una `.app` para detectar sus restos en `~/Library` (`Application Support`, `Caches`, `Preferences`, `Logs`, `LaunchAgents`, `Containers`, `Saved State`) con checkboxes individuales y solicitud de permisos de administrador si pertenece a `root:wheel`.
- **Salud del sistema:** Inspector de `LaunchAgents` y `LaunchDaemons` de terceros y acciones rápidas para mantenimiento de Homebrew (`autoremove` + `cleanup`) y cachés `uv`/`npm`.

## Seguridad

- **`PathGuard`** bloquea por defecto el escaneo y borrado en `~/Documents`, `~/Desktop`, `~/Library/CloudStorage`, `~/Pictures`, `~/Library/Keychains`, `~/.ssh` y rutas críticas del sistema (`/System`, `/usr`, `/bin`, `/sbin`, `/Library/Apple`, `/private/var/vm`), salvo autorización explícita del usuario.
- Soporte para lista personalizada de exclusiones y filtro por antigüedad mínima de archivos.

## Requisitos y Compilación

- macOS 14.0+ (Apple Silicon `arm64`)
- Swift 6 / Command Line Tools (no requiere `Xcode.app`)

### Compilar e instalar en `/Applications`

```bash
./scripts/build_app.sh
```

El script genera `Resources/AppIcon.icns`, compila `CleanMacApp` en modo `release`, ensambla `CleanMac.app`, aplica firma ad-hoc (`codesign`) e instala en `/Applications/CleanMac.app`.

### Ejecutar pruebas unitarias

> Si compilas solo con Command Line Tools 27.2 sin `Xcode.app`, exporta `MacOSX26.5.sdk` para resolver las macros de SwiftUI:

```bash
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift test
```

## Estructura del proyecto

```text
├── Package.swift
├── Sources/
│   ├── CleanMacCore/      # Modelos, PathGuard y servicios (sin dependencias de UI)
│   └── CleanMacApp/       # Interfaz SwiftUI y MainViewModel
├── Tests/CleanMacCoreTests/
├── Resources/Info.plist
├── scripts/
│   ├── build_app.sh
│   └── generate_icon.swift
├── Artefactos/            # Arquitectura y modelo de seguridad
├── Skills/                # Habilidades reutilizables del proyecto
├── Agents.md              # Reglas para agentes de IA
└── Logs.md                # Registro de actividad
```

## Licencia

Distribuido bajo la licencia **MIT**. Consulta [LICENSE](LICENSE) para más detalles.
