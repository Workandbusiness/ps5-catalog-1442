# Regenera la API schema-3 de ProsperoStore a partir de api/v1/apps/*.json
# Uso: .\build-catalog.ps1 [-RepoOwner TU-USUARIO] [-RepoName ps5-catalog-1442]
param(
    [string]$RepoOwner,
    [string]$RepoName,
    [string]$CatalogRoot = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
$conf = Join-Path $CatalogRoot 'catalog.conf'
if ((Test-Path $conf) -and (-not $RepoOwner -or -not $RepoName)) {
    foreach ($line in (Get-Content $conf)) {
        if ($line -match '^RepoOwner=(.+)$' -and -not $RepoOwner) { $RepoOwner = $Matches[1] }
        if ($line -match '^RepoName=(.+)$' -and -not $RepoName) { $RepoName = $Matches[1] }
    }
}
if (-not $RepoOwner) { $RepoOwner = 'TU-USUARIO' }
if (-not $RepoName) { $RepoName = 'ps5-catalog-1442' }

$utf8 = New-Object System.Text.UTF8Encoding($false)
$site = "https://$RepoOwner.github.io/$RepoName"
$apiUrl = "$site/api/v1/"
$apiDir = Join-Path $CatalogRoot 'api/v1'
$appsDir = Join-Path $apiDir 'apps'
$iconsDir = Join-Path $apiDir 'icons'
New-Item -ItemType Directory -Force -Path $appsDir, $iconsDir | Out-Null
Set-Content -Path (Join-Path $CatalogRoot '.nojekyll') -Value '' -Encoding ascii -NoNewline

function Write-Json([string]$Path, $Obj) {
    $json = $Obj | ConvertTo-Json -Depth 30 -Compress
    [System.IO.File]::WriteAllText($Path, $json, $utf8)
}

function Get-SHA256([string]$Path) {
    return (Get-FileHash -Path $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

# 1. Normaliza URLs de iconos/pagina al propio GitHub Pages y descarga los iconos
$appFiles = Get-ChildItem -Path $appsDir -Filter '*.json' -File | Sort-Object Name
if (-not $appFiles) { throw 'No hay archivos en api/v1/apps/*.json' }

$indexApps = @()
$sharedIndex = @()
$versions = [ordered]@{}
$sharedVersions = [ordered]@{}
$sharing = @{}

# Conteo previo de ID por titleid para conflicts_with
foreach ($f in $appFiles) {
    $raw = Get-Content -Path $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    $tid = [string]$raw.titleid
    if (-not $sharing.ContainsKey($tid)) { $sharing[$tid] = @() }
    $sharing[$tid] += [string]$raw.id
}

foreach ($f in $appFiles) {
    $app = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    $data = Get-Content -Path $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($prop in $data.PSObject.Properties) { $app[$prop.Name] = $prop.Value }
    $id = [string]$app['id']
    $titleid = [string]$app['titleid']
    if (-not $sharing.ContainsKey($titleid)) { $sharing[$titleid] = @() }
    $sharing[$titleid] += $id

    $iconHash = if ($app.ContainsKey('icon_hash') -and $app['icon_hash']) { [string]$app['icon_hash'] } else { '' }
    $q = if ($iconHash) { "?v=$iconHash" } else { '' }
    foreach ($pair in @(@('icon', ''), @('icon_small', '-256'))) {
        $key = $pair[0]; $suffix = $pair[1]
        $oldUrl = if ($app.ContainsKey($key)) { [string]$app[$key] } else { '' }
        $iconFile = Join-Path $iconsDir "$id$suffix.png"
        if ($oldUrl -and -not (Test-Path $iconFile)) {
            try {
                Invoke-WebRequest -Uri ($oldUrl -replace '\?v=[0-9a-f]+$', '') -OutFile $iconFile -UseBasicParsing -TimeoutSec 30
            } catch {
                Write-Warning "No se pudo descargar icono de $id ($key): $($_.Exception.Message)"
            }
        }
        if (Test-Path $iconFile) {
            $app[$key] = "$($apiUrl)icons/$id$suffix.png$q"
        } else {
            $app[$key] = $null
        }
    }
    $app['page'] = if ($app.ContainsKey('source_repo') -and $app['source_repo']) { [string]$app['source_repo'] } elseif ($app.ContainsKey('release_url') -and $app['release_url']) { [string]$app['release_url'] } else { $site }
    $app['schema'] = 3
    $app['status'] = if ($app.ContainsKey('status')) { [string]$app['status'] } else { 'available' }
    $app['conflicts_with'] = @(@($sharing[$titleid] | Select-Object -Unique | Where-Object { $_ -ne $id }) | Sort-Object)

    # Pagina minima para el codigo QR
    $pageDir = Join-Path $CatalogRoot "app/$id"
    New-Item -ItemType Directory -Force -Path $pageDir | Out-Null
    $title = if ($app.ContainsKey('name')) { [string]$app['name'] } else { $id }
    $repo = if ($app.ContainsKey('source_repo') -and $app['source_repo']) { [string]$app['source_repo'] } else { '' }
    $html = "<!doctype html><meta charset=utf-8><title>$title</title><h1>$title</h1><p>$id</p><p><a href=`"$repo`">Repositorio del autor</a></p>"
    [System.IO.File]::WriteAllText((Join-Path $pageDir 'index.html'), $html, $utf8)

    Write-Json $f.FullName $app

    $compactKeysSingle = @('id','titleid','status','conflicts_with','name','kind','category','description','author','version','content_version','format','size','released','updated','added','icon_small','icon_hash','backdrop','backdrop_hash')
    $entry = [ordered]@{}
    foreach ($k in $compactKeysSingle) {
        if ($app.ContainsKey($k)) { $entry[$k] = $app[$k] } else { $entry[$k] = $null }
    }
    $safety = if ($app.ContainsKey('safety') -and $app['safety']) { $app['safety'].sandbox } else { $null }
    $owner = if ($app.ContainsKey('source_repo') -and $app['source_repo']) {
        try { ([uri]$app['source_repo']).Segments[1].Trim('/') } catch { $null }
    } else { $null }
    $entry['sandbox'] = $safety
    $entry['owner'] = $owner
    $entry['downloads'] = if ($app.ContainsKey('downloads')) { $app['downloads'] } else { $null }

    $inMain = ($id -eq $titleid) -and $titleid.StartsWith('PPSA')
    if ($inMain) {
        $indexApps += $entry
        if ($app['status'] -eq 'available') {
            $versions[$id] = [ordered]@{
                content_version = if ($app.ContainsKey('content_version')) { $app['content_version'] } else { $null }
                version         = if ($app.ContainsKey('version')) { $app['version'] } else { $null }
            }
        }
    } else {
        $sharedIndex += $entry
        if ($app['status'] -eq 'available') {
            $sharedVersions[$id] = [ordered]@{
                content_version = if ($app.ContainsKey('content_version')) { $app['content_version'] } else { $null }
                version         = if ($app.ContainsKey('version')) { $app['version'] } else { $null }
            }
        }
    }
}

$idx = [ordered]@{
    schema    = 3
    generated = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
    commit    = 'local'
    count     = $indexApps.Count + $sharedIndex.Count
    apps      = @($indexApps)
}
if ($sharedIndex.Count -gt 0) { $idx['shared'] = @($sharedIndex) }
Write-Json (Join-Path $apiDir 'index.json') $idx

$ver = [ordered]@{ schema = 3; apps = $versions }
if ($sharedVersions.Count -gt 0) { $ver['shared'] = $sharedVersions }
Write-Json (Join-Path $apiDir 'versions.json') $ver

# 2. manifiesto con SHA-256 de cada JSON de la API (sin manifest.json ni news.json)
$files = [ordered]@{}
Get-ChildItem -Path $apiDir -Recurse -Filter '*.json' -File | Sort-Object FullName | ForEach-Object {
    $rel = $_.FullName.Substring($apiDir.Length + 1).Replace('\', '/')
    if ($rel -ne 'manifest.json' -and $rel -ne 'news.json') { $files[$rel] = Get-SHA256 $_.FullName }
}
$tmp = [System.IO.Path]::GetTempFileName()
[System.IO.File]::WriteAllText($tmp, (($files.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join "`n"), $utf8)
$commit = Get-SHA256 $tmp
Remove-Item $tmp
$manifest = [ordered]@{
    schema   = 3
    sequence = 1
    commit   = $commit
    files    = $files
}
Write-Json (Join-Path $apiDir 'manifest.json') $manifest

# 3. Verificacion
$check = Get-Content (Join-Path $apiDir 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$bad = @()
foreach ($p in $check.files.PSObject.Properties) {
    $full = Join-Path $apiDir ($p.Name.Replace('/', '\'))
    if (-not (Test-Path $full) -or (Get-SHA256 $full) -ne $p.Value) { $bad += $p.Name }
}
if ($bad.Count -gt 0) { throw " hashes incorrectos: $($bad -join ', ')" }
Write-Host "Catalogo OK: $($indexApps.Count + $sharedIndex.Count) apps, $($files.Count) archivos en manifest.json"
Write-Host "URL a anadir en ProsperoStore: $RepoOwner/$RepoName  (o $apiUrl)"
Write-Host "IMPORTANTE: en ProsperoStore > Ajustes > Catalogos, desactiva 'Verificar firmas de catalogos personalizados' (tu catalogo no tiene manifest.sig; los SHA-256 si se comprueban)."
