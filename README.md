# Catálogo propio para ProsperoStore (PS5 14.42)

Catálogo **schema-3** listo para publicar en **GitHub Pages**, con 24 apps curadas
(todas en ZIP, con SHA-256 verificado y descarga desde GitHub Releases) y una versión
fijada de **ProsperoStore v1.000.124** (la que arregla la apertura en 14.23/14.40/14.42).

## Qué contiene

```text
.nojekyll                    # obligatorio para GitHub Pages
catalog.conf                 # RepoOwner / RepoName del repositorio
init-catalog.ps1             # descarga las 24 apps curadas del catálogo oficial
build-catalog.ps1            # regenera index.json, versions.json, manifest.json e iconos
add-app.ps1                  # añade tu propio ZIP al catálogo
README.md
api/v1/apps/<ID>.json        # una entrada por app (editables a mano)
api/v1/icons/*.png           # iconos servidos por tu propio GitHub Pages
api/v1/index.json
api/v1/versions.json
api/v1/manifest.json         # SHA-256 de cada JSON de la API
app/<ID>/index.html          # página mínima para el QR de cada app
```

## Publicar en GitHub Pages

1. Crea un repositorio **public** en GitHub, por ejemplo `Workandbusiness/ps5-catalog-1442`.
2. Copia **todo el contenido** de esta carpeta a la raíz del repositorio (`main`).
3. En GitHub: **Settings → Pages → Build and deployment → Source: Deploy from a branch → `main` / `/ (root)` → Save**.
4. Espera 1–2 minutos y comprueba que responde:
   `https://Workandbusiness.github.io/ps5-catalog-1442/api/v1/manifest.json`

Si tu usuario o nombre de repo es distinto, ejecuta antes de subir:

```powershell
.\build-catalog.ps1 -RepoOwner tu-usuario -RepoName tu-repo
```

Eso reescribe automáticamente todas las URLs de `icon`, `icon_small` y `page` a tu
GitHub Pages y recalcula `manifest.json`.

## Registrarlo en ProsperoStore (en la PS5)

1. Abre **ProsperoStore → Options (Ajustes) → Catalogs (Catálogos)**.
2. Activa **Custom catalogs** y añade: `Workandbusiness/ps5-catalog-1442`
   (o la URL completa `https://Workandbusiness.github.io/ps5-catalog-1442/api/v1/`).
3. Desactiva **Verify custom catalog signatures** (confirmando el aviso): tu catálogo
   no lleva `manifest.sig` porque no está firmado con la clave privada oficial.
   **Los SHA-256 de cada JSON y de cada descarga se siguen comprobando igual.**
4. Decide cómo usarlo:
   - **Official + Custom (recomendado al principio)**: se añaden las apps que no
     estén ya en `prosperostore.net` con el mismo ID; las repetidas se ocultan y
     prevalece la oficial.
   - **Solo Custom** (desactiva *Official catalog*): tu catálogo sustituye al oficial,
     ideal para tener una lista fija y versiones fijadas (por ejemplo ProsperoStore
     v1.000.124 sin actualizaciones automáticas).
5. Cierra y vuelve a abrir ProsperoStore para aplicar los cambios.

## Añadir tus propias apps

Tienes dos formas:

**A) Desde un ZIP de release (recomendado)**

```powershell
.\add-app.ps1 -Id PPSA99000 -ZipPath ..\ProsperoStore\PPSA99000.zip `
  -Name 'ProsperoStore' -Kind app -Category utilities `
  -Author 'BlackBearReloaded' -SourceRepo 'https://github.com/darkxex/ProsperoStore' `
  -Description 'Tienda nativa de homebrew para PS5' `
  -ArtifactUrl 'https://github.com/TU-USUARIO/mi-app/releases/download/v1.0/mi-app.zip' `
  -IconUrl 'https://raw.githubusercontent.com/TU-USUARIO/mi-app/main/icon0.png'
```

El script calcula el SHA-256 del ZIP, lee `contentVersion` de `sce_sys/param.json`,
escribe `api/v1/apps/<ID>.json` y regenera `index.json`, `versions.json` y `manifest.json`.
Antes crea/sube el ZIP a una GitHub Release y usa su URL HTTPS real en `-ArtifactUrl`; el script no publica el binario. Después sube los archivos JSON/iconos cambiados a GitHub.

**B) Editar a mano**

Edita o crea `api/v1/apps/<ID>.json` y ejecuta `.\build-catalog.ps1`.

Restricciones de ProsperoStore (importante):
- `artifact_url` debe ser **HTTPS**, y apuntar a **GitHub Releases** o al **mismo host y puerto** que tu API. No vale `http://` ni certificados autofirmados.
- `format` debe ser `zip` (carpeta de la app dentro del ZIP, con `sce_sys/param.json`).
- `sha256` debe coincidir exactamente con el ZIP; si no, la instalación se rechaza.
- `manifest.json` debe contener el SHA-256 de **todos** los JSON de `api/v1/` salvo `manifest.json` y `news.json`; `build-catalog.ps1` lo hace por ti.
- Máximo 8 catálogos personalizados.

## Notas

- Las apps instaladas desde tu catálogo quedan registradas por ShadowMount+ en la pantalla de inicio igual que las del oficial.
- Para volver al catálogo oficial: **Settings → Catalogs → Restore official catalog**.
- Si cambias el nombre del repositorio, vuelve a ejecutar `build-catalog.ps1 -RepoOwner ... -RepoName ...` antes de subir.
