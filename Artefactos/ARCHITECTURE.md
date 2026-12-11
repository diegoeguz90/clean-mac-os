# Arquitectura de CleanMac

## Diagrama de Capas

```mermaid
flowchart TD
    UI["CleanMacApp (SwiftUI NavigationSplitView)"] --> VM["MainViewModel (@MainActor @Observable)"]
    VM --> Disk["DiskSpaceService (APFS)"]
    VM --> Scan["ScannerService (TaskGroup + tmutil)"]
    VM --> Clean["CleanerService (Dry Run + Trash)"]
    VM --> Uninst["UninstallerService (Info.plist + osascript)"]
    VM --> Health["HealthService (LaunchAgents + brew/uv/npm)"]
    VM --> Sound["SoundService (NSSound)"]

    Scan --> Guard["PathGuard (Seguridad y Exclusiones)"]
    Clean --> Guard
    Uninst --> Guard
```

## Módulos

- **`CleanMacCore`**: Biblioteca Swift independiente de la UI con modelos (`ScanCategory`, `FileNode`, `ScanConfig`, `DiskSpaceInfo`, `AppBundleInfo`, `LaunchItem`), seguridad (`PathGuard`) y servicios.
- **`CleanMacApp`**: Aplicación macOS con barra lateral (`NavigationSplitView`), soporte automático claro/oscuro, barra de progreso en tiempo real, árbol expandible con checkboxes y modal *Dry Run*.
- **`CleanMacCoreTests`**: Suite de pruebas unitarias con Swift Testing sobre directorios temporales.
