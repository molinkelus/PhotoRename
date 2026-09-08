<#
.SYNOPSIS
    Przebudowuje tzdata.bin z aktualnych zrodel.

.DESCRIPTION
    Reguly stref czasowych IANA zmieniaja sie kilka razy w roku (panstwa
    przesuwaja daty zmiany czasu albo w ogole z niej rezygnuja). Ten skrypt
    sciaga swieze dane i generuje nowy plik tzdata.bin.

    Sciaga dwie rzeczy:
      1. granice stref czasowych (GeoJSON, ~48 MB) z projektu
         timezone-boundary-builder na GitHubie
      2. reguly przejsc czasu (~0,7 MB) z pakietu moment-timezone przez CDN
         jsdelivr

    Oba zrodla sa publiczne i na licencjach otwartych (odpowiednio ODbL i MIT).
    Do dzialania potrzebny jest internet i ok. 250 MB wolnego miejsca na dane
    tymczasowe. Samo tzdata.bin ma niecale 3 MB.

    Warto sprawdzic, czy wersje obu zrodel sa zgodne - skrypt to wypisuje.

.PARAMETER OutFile
    Gdzie zapisac wynik. Domyslnie tzdata.bin w folderze nadrzednym.

.PARAMETER WorkDir
    Folder na pliki tymczasowe. Domyslnie podfolder w katalogu TEMP.

.PARAMETER Scale
    Rozdzielczosc siatki, na ktora sa zaokraglane wspolrzedne granic.
    1000 (domyslnie) to 0,001 stopnia, czyli ok. 111 m. Wieksza wartosc daje
    dokladniejsze granice i wieksze tzdata.bin.

.PARAMETER KeepDownloads
    Nie usuwaj plikow tymczasowych (przydatne przy powtornym uruchomieniu).

.EXAMPLE
    .\Update-TzData.ps1
#>
[CmdletBinding()]
param(
    [string]$OutFile,
    [string]$WorkDir,
    [int]$Scale = 1000,
    [switch]$KeepDownloads
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutFile) { $OutFile = Join-Path (Split-Path -Parent $here) 'tzdata.bin' }
if (-not $WorkDir) { $WorkDir = Join-Path $env:TEMP 'PhotoRename-tzbuild' }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# ------------------------------------------------ 1. granice stref czasowych

Write-Host 'Sprawdzam najnowsze wydanie timezone-boundary-builder...'
$rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/evansiroky/timezone-boundary-builder/releases/latest' `
    -Headers @{ 'User-Agent' = 'PhotoRename' }
$tag = $rel.tag_name
Write-Host ("  wydanie: {0}" -f $tag)

$assetName = 'timezones-with-oceans-1970.geojson.zip'
$asset = $rel.assets | Where-Object { $_.name -eq $assetName }
if (-not $asset) { throw "Wydanie $tag nie zawiera pliku $assetName" }

$zipPath = Join-Path $WorkDir $assetName
$geoJson = Join-Path $WorkDir 'combined-with-oceans-1970.json'

if (Test-Path -LiteralPath $geoJson) {
    Write-Host '  GeoJSON juz rozpakowany, pomijam pobieranie'
} else {
    if (-not (Test-Path -LiteralPath $zipPath)) {
        Write-Host ("  pobieram {0} ({1:N0} MB)..." -f $assetName, ($asset.size / 1MB))
        Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath -UseBasicParsing
    }
    Write-Host '  rozpakowuje...'
    Expand-Archive -LiteralPath $zipPath -DestinationPath $WorkDir -Force
}
if (-not (Test-Path -LiteralPath $geoJson)) {
    # nazwa pliku w archiwum moze sie zmienic miedzy wydaniami
    $cand = @(Get-ChildItem $WorkDir -Filter 'combined*.json')
    if ($cand.Count -eq 0) { throw "Nie znalazlem GeoJSON-a w $WorkDir" }
    $geoJson = $cand[0].FullName
}

# --------------------------------------------------- 2. reguly przejsc czasu

$momentJson = Join-Path $WorkDir 'moment-tz-packed.json'
Write-Host 'Pobieram reguly przejsc czasu (moment-timezone)...'
Invoke-WebRequest -Uri 'https://cdn.jsdelivr.net/npm/moment-timezone@latest/data/packed/latest.json' `
    -OutFile $momentJson -UseBasicParsing

$ver = (Get-Content -LiteralPath $momentJson -TotalCount 3) -join ' '
if ($ver -match '"version"\s*:\s*"([^"]+)"') {
    Write-Host ("  wersja tzdata: {0}" -f $Matches[1])
    if ($tag -notlike "$($Matches[1])*" -and $Matches[1] -notlike "$tag*") {
        Write-Warning ("Granice sa z wydania {0}, a reguly z tzdata {1}. Zwykle nie ma to znaczenia (granice zmieniaja sie rzadko), ale warto wiedziec." -f $tag, $Matches[1])
    }
}

# ------------------------------------------------------------ 3. kompilacja

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) {
    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $csc)) { throw 'Nie znalazlem csc.exe (.NET Framework 4).' }

$exe = Join-Path $WorkDir 'TzBuild.exe'
Write-Host 'Kompiluje TzBuild.cs...'
& $csc -nologo -optimize+ -platform:x64 "-out:$exe" (Join-Path $here 'TzBuild.cs')
if ($LASTEXITCODE -ne 0) { throw 'Kompilacja TzBuild.cs nie udala sie.' }

# ------------------------------------------------------------ 4. generowanie

Write-Host 'Generuje tzdata.bin (to potrwa kilkadziesiat sekund)...'
& $exe $geoJson $momentJson $OutFile $Scale
if ($LASTEXITCODE -ne 0) { throw 'TzBuild.exe zakonczyl sie bledem.' }

Write-Host ''
Write-Host ("Gotowe: {0} ({1:N0} KB)" -f $OutFile, ((Get-Item -LiteralPath $OutFile).Length / 1KB)) -ForegroundColor Green

if (-not $KeepDownloads) {
    Write-Host 'Usuwam pliki tymczasowe...'
    Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
} else {
    Write-Host ("Pliki tymczasowe zostaly w {0}" -f $WorkDir)
}
