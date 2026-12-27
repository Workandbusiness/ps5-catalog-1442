# Anade tu propio ZIP de app PS5 al catalogo y regenera la API.
# Ejemplo:
#   .\add-app.ps1 -Id PPSA99000 -ZipPath ..\ProsperoStore\PPSA99000.zip `
#       -Name 'ProsperoStore' -Kind app -Category utilities -Author 'BlackBearReloaded' `
#       -SourceRepo 'https://github.com/darkxex/ProsperoStore' `
#       -Description 'Tienda nativa de homebrew para PS5' -IconUrl 'https://raw.githubusercontent.com/darkxex/ProsperoStore/main/sce_sys/icon0.png'
param(
    [Parameter(Mandatory=$true)][string]$Id,
    [Parameter(Mandatory=$true)][string]$ZipPath,
    [Parameter(Mandatory=$true)][string]$Name,
    [string]$Kind = 'app',
    [string]$Category = 'utilities',
    [string]$Author = 'local',
    [string]$SourceRepo = '',
    [string]$Description = '',
    [string]$IconUrl = '',
    [string]$ArtifactUrl = '',
    [string]$Version = '',
    [string]$CatalogRoot = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = (Resolve-Path $ZipPath).Path
$sha = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
$size = (Get-Item $zip).Length
$artifactName = [System.IO.Path]::GetFileName($zip)

# Lee contentVersion del param.json dentro del ZIP (sce_sys/param.json)
$contentVersion = $Version
$archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
try {
    $paramEntry = $archive.Entries | Where-Object { $_.FullName -match '/?sce_sys/param\.json$' } | Select-Object -First 1
    if ($paramEntry) {
        $reader = New-Object System.IO.StreamReader($paramEntry.Open())
        try { $param = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
        if (-not $contentVersion -and $param.contentVersion) { $contentVersion = [string]$param.contentVersion }
        if (-not $Description -and $param.localizedParameters.'en-US'.description) { $Description = $param.localizedParameters.'en-US'.description }
    }
} finally { $archive.Dispose() }
if (-not $contentVersion) { $contentVersion = '01.000.000' }
if (-not $ArtifactUrl) {
    throw 'Indica -ArtifactUrl HTTPS de una GitHub Release o del mismo host que publica la API'
}
if ($ArtifactUrl -notmatch '^https://') { throw 'ArtifactUrl debe usar HTTPS' }

$now = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
$record = [ordered]@{
    schema          = 3
    id              = $Id
    titleid         = $Id
    name            = $Name
    kind            = $Kind
    category        = $Category
    description     = $Description
    license         = ''
    author          = $Author
    version         = $contentVersion
    source_repo     = $SourceRepo
    artifact_url    = $ArtifactUrl
    sha256          = $sha
    icon_url        = $IconUrl
    status          = 'available'
    content_version = $contentVersion
    format          = 'zip'
    artifact_name   = $artifactName
    size            = $size
    tag             = 'local'
    released        = $now
    prerelease      = $false
    release_url     = if ($SourceRepo) { "$SourceRepo/releases" } else { $ArtifactUrl }
    release_notes   = ''
    release_notes_truncated = $null
    safety          = $null
    updated         = $now
    added           = $now
    page            = ''
    icon            = $IconUrl
    icon_small      = $IconUrl
    icon_hash       = ''
    backdrop        = $null
    backdrop_hash   = $null
    conflicts_with  = @()
    downloads       = $null
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$appsDir = Join-Path $CatalogRoot 'api/v1/apps'
New-Item -ItemType Directory -Force -Path $appsDir | Out-Null
$dest = Join-Path $appsDir "$Id.json"
[System.IO.File]::WriteAllText($dest, ($record | ConvertTo-Json -Depth 20 -Compress) + "`n", $utf8)
Write-Host "Anadido $Id ($Name) sha256=$sha size=$size"

& (Join-Path $PSScriptRoot 'build-catalog.ps1') -CatalogRoot $CatalogRoot
