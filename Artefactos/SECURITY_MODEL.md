# Modelo de Seguridad de CleanMac

## 1. Protección de Rutas (`PathGuard`)

Todas las rutas pasan por normalización (`expandingTildeInPath` + `standardizedFileURL` + `resolvingSymlinksInPath`) antes de ser evaluadas:

- **Rutas protegidas del sistema:** `/System`, `/usr`, `/bin`, `/sbin`, `/Library/Apple`, `/private/var/vm`.
- **Rutas protegidas del usuario (por defecto):**
  - `~/Documents`
  - `~/Desktop`
  - `~/Library/CloudStorage`
  - `~/Pictures`
  - `~/Library/Keychains`
  - `~/.ssh`
- **Protección adicional:** `PathGuard.canDelete` rechaza explícitamente `/` y la raíz del usuario (`$HOME`).

## 2. Prevención de Borrados Accidentales

- El escáner es de **solo lectura**.
- Categorías sensibles (`~/Downloads`, `/Applications`, `~/Library/Application Support`, `Snapshots de Time Machine`) y archivos grandes (≥ umbral configurado, 500 MB por defecto) aparecen **desmarcados por defecto**.
- Toda limpieza exige confirmación en el modal **Dry Run** y utiliza `FileManager.default.trashItem` (Papelera) por defecto.

## 3. Elevación de Privilegios en Desinstalador

- Si una aplicación en `/Applications` pertenece a `root:wheel`, `UninstallerService` solicita autorización nativa de macOS mediante `osascript` (`with administrator privileges`) en lugar de almacenar credenciales.
