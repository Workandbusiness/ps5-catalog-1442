# Descarga una seleccion curada de apps del catalogo oficial (con SHA-256 y URL de GitHub Releases)
# y genera la API lista para publicar en GitHub Pages.
param(
    [string]$RepoOwner = '',
    [string]$RepoName  = '',
    [string]$CatalogRoot = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$conf = Join-Path $CatalogRoot 'catalog.conf'
if ((Test-Path $conf) -and (-not $RepoOwner -or -not $RepoName)) {
    foreach ($line in (Get-Content $conf)) {
        if ($line -match '^RepoOwner=(.+)$' -and -not $RepoOwner) { $RepoOwner = $Matches[1] }
        if ($line -match '^RepoName=(.+)$' -and -not $RepoName) { $RepoName = $Matches[1] }
    }
}
if (-not $RepoOwner) { $RepoOwner = 'Workandbusiness' }
if (-not $RepoName) { $RepoName = 'ps5-catalog-1442' }
$appsDir = Join-Path $CatalogRoot 'api/v1/apps'
New-Item -ItemType Directory -Force -Path $appsDir | Out-Null

[System.IO.File]::WriteAllText($conf, "RepoOwner=$RepoOwner`nRepoName=$RepoName`n", $utf8)

$ids = @(
    'PPSA99000','PPSA99016','PPSA99923','PPSA99257','PPSA99207','PPSA97979',
    'PPSA99930','PPSA99700','PPSA96024','PPSA99842','PPSA99039','PPSA99015',
    'PPSA99420','PPSA99169','PPSA99203','PPSA50011','PPSA98510','PPSA99131',
    'PPSA99921','PPSA99924','PPSA99064','PPSA98427','FAKE77031','PPSA99874'
)

foreach ($id in $ids) {
    $dest = Join-Path $appsDir "$id.json"
    try {
        $json = (Invoke-WebRequest -Uri "https://prosperostore.net/api/v1/apps/$id.json" -UseBasicParsing -TimeoutSec 30).Content
        $obj = $json | ConvertFrom-Json
        if ($obj.format -ne 'zip' -or -not $obj.sha256 -or -not $obj.artifact_url) {
            Write-Warning "$id no es ZIP con SHA-256, se omite"
            continue
        }
        [System.IO.File]::WriteAllText($dest, $json.TrimEnd("`r", "`n") + "`n", $utf8)
        Write-Host "$id  $($obj.name)  $($obj.version)"
    } catch {
        Write-Warning "Fallo al descargar $id : $($_.Exception.Message)"
    }
}

& (Join-Path $CatalogRoot 'build-catalog.ps1') -RepoOwner $RepoOwner -RepoName $RepoName -CatalogRoot $CatalogRoot
