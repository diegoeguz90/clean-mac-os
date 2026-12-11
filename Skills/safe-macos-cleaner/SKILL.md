---
name: safe-macos-cleaner
description: Patrón de seguridad para herramientas de mantenimiento en macOS: PathGuard centralizado, selección sensible desmarcada por defecto, Dry Run obligatorio y envío a Papelera primero.
---

# Patrón de Limpieza Segura en macOS

## Principios

1. **`PathGuard` centralizado:**
   - Normalizar y resolver symlinks antes de evaluar rutas (`URL.standardizedFileURL.resolvingSymlinksInPath().path`).
   - Bloquear por defecto `~/Documents`, `~/Desktop`, `~/Library/CloudStorage`, `~/Pictures`, `~/Library/Keychains`, `~/.ssh` y prefijos del sistema (`/System`, `/usr`, `/bin`, `/sbin`, `/Library/Apple`, `/private/var/vm`).
   - Evaluar exclusiones del usuario antes de escanear y antes de borrar.
2. **Sensibilidad por categoría y tamaño:**
   - Categorías con datos de usuario (`~/Downloads`, `/Applications`, `Application Support`, snapshots) y archivos mayores a un umbral (ej. 500 MB) deben iniciarse con `isSelected = false`.
3. **Confirmación explícita (*Dry Run*):**
   - Calcular y mostrar un resumen previo (conteo de elementos, bytes estimados, método de borrado) antes de ejecutar cualquier eliminación.
4. **Papelera por defecto:**
   - Usar `FileManager.default.trashItem(at:resultingItemURL:)` por defecto y reservar `removeItem(at:)` solo para confirmación explícita del usuario.
5. **Pruebas aisladas:**
   - Probar siempre con directorios temporales en `FileManager.default.temporaryDirectory` inyectando `homeDirectory`.
