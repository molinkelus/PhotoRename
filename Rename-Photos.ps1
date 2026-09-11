<#
.SYNOPSIS
    Zmienia nazwy zdjec na date i godzine wykonania w strefie czasowej miejsca,
    w ktorym zdjecie powstalo - strefa jest wyznaczana ze wspolrzednych GPS
    zapisanych w pliku.

.DESCRIPTION
    Dla kazdego pliku skrypt czyta:
      * DateTimeOriginal    - wskazanie zegara aparatu w chwili zdjecia
      * OffsetTimeOriginal  - przesuniecie UTC, na ktore byl ustawiony zegar
      * GPSLatitude/Longitude oraz GPSDateStamp/GPSTimeStamp

    Wspolrzedne sa sprawdzane wzgledem granic stref czasowych (plik tzdata.bin),
    co daje nazwe strefy IANA (np. Asia/Tokyo). Moment wykonania zdjecia jest
    nastepnie przeliczany na czas lokalny tej strefy, z uwzglednieniem czasu
    letniego obowiazujacego w tym konkretnym dniu.

    Dzieki temu zdjecie zrobione w Tokio telefonem, ktory wciaz mial ustawiony
    czas warszawski, dostanie poprawna nazwe z czasem tokijskim.

    Bez parametru -Commit skrypt niczego nie zmienia - pokazuje tylko podglad.
    Wykonana zmiana nazw zapisuje log, ktorym mozna ja cofnac.

.PARAMETER Path
    Pliki lub foldery do przetworzenia. Domyslnie biezacy katalog.

.PARAMETER Recurse
    Wchodz w podfoldery.

.PARAMETER Format
    Format nowej nazwy. Domyslnie '%u-yyyyMMdd_HHmmss-%m', co daje np.
    20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg

    Sam format .NET opisuje czas lokalny. Dodatkowe znaczniki:
      %u  czas UTC z milisekundami i litera Z, np. 20260819_040725644Z
      %m  model urzadzenia - z EXIF-u, a w filmach z atomow kontenera;
          spacje na podkreslnik, np. Pixel_10_Pro
      %z  przesuniecie strefy, np. +0300
      %Z  nazwa strefy, np. Europe-Athens

    Gdy w pliku nie ma tagu Model (np. w filmach), znacznik %m znika razem
    z poprzedzajacym go separatorem - nazwa nie konczy sie wiszacym myslnikiem.

    Znacznik %u jest jedynym sposobem na nazwy sortujace sie chronologicznie,
    gdy zdjecia pochodza z roznych stref czasowych - UTC to jedyna wspolna os
    czasu. Dlatego jest w domyslnym formacie. Offsetu (%z) nie trzeba dodawac:
    skoro w nazwie sa i UTC, i czas lokalny, offset jest ich roznica.

    Plik, ktorego nie da sie umiescic na osi UTC (brak wspolrzednych GPS i brak
    tagu OffsetTimeOriginal), zostaje przy %u pominiety - pierwszy czlon nazwy
    musialby klamac. Dla takich plikow uzyj krotkiego formatu bez %u:
      -Format 'yyyyMMdd_HHmmss'

.PARAMETER Prefix
    Tekst doklejany przed data, dosownie. Np. -Prefix 'PXL_'.

.PARAMETER Suffix
    Tekst doklejany po dacie, dosownie. Np. -Suffix '_PXL'.
    Warto uzywac tego zamiast wpisywania tekstu do -Format: w formacie daty
    litery sa interpretowane jako specyfikatory, wiec '_FOTO' daloby '_OTO'
    ('F' oznacza czesci sekundy), a '_DATA' zgubiloby 't'.

.PARAMETER ReferenceZone
    Wyraz czas wszystkich zdjec w jednej strefie IANA, np. 'Europe/Athens'.
    Nazwy z czasem lokalnym miejsca nie sortuja sie chronologicznie, gdy zdjecia
    pochodza z roznych stref: przy przejsciu z Grecji (UTC+3) do Albanii (UTC+2)
    czas lokalny cofa sie o godzine, wiec pozniejsze zdjecie dostaje wczesniejsza
    nazwe. Jedna strefa odniesienia to naprawia i jest stabilna przy dosypywaniu
    zdjec. Kolumna 'Miejsce' w raporcie nadal pokazuje strefe miejsca wykonania.

.PARAMETER Sequence
    Dodaj numer porzadkowy na poczatku nazwy, nadany wedlug czasu UTC. Zachowuje
    czas lokalny miejsca w nazwie i wymusza kolejnosc chronologiczna.
    Uwaga: numeracja dotyczy przetwarzanego zbioru, wiec dosypanie zdjec i
    ponowne uruchomienie przenumeruje wszystko od nowa.

.PARAMETER TimeSource
    Auto  (domyslnie) wspolrzedne GPS -> strefa; w razie braku offset z EXIF,
                      a na koncu DateTimeOriginal bez zmian.
    Gps               wymagaj wspolrzednych; pliki bez GPS pomin.
    Exif              ignoruj wspolrzedne, uzyj OffsetTimeOriginal.
    Local             uzyj DateTimeOriginal bez zadnej korekty.

.PARAMETER Commit
    Wykonaj zmiane nazw. Bez tego jest tylko podglad.

.PARAMETER Only
    Zmien nazwy tylko wskazanym plikom, mimo ze przetwarzany jest caly zbior
    z -Path. Podaje sie pelne sciezki plikow po STAREJ nazwie.

    Zawezenie dziala dopiero po ustaleniu nazw dla calego zbioru, wiec plik
    dostaje dokladnie te nazwe, ktora pokazal podglad. Gdyby zamiast tego zwezic
    -Path, kolizje rozstrzygnelyby sie inaczej i nazwa mogla by sie roznic.

    Pliki o wspolnej nazwie bazowej (IMG_1.jpg + IMG_1.dng) musza dostac te sama
    nowa nazwe, wiec wskazanie jednego z nich bierze cala grupe.

    Tego uzywa okno, gdy zaznaczysz w tabeli tylko czesc plikow.

.PARAMETER Inspect
    Wypisz wszystko, co udalo sie odczytac z kazdego pliku, i zakoncz.

.PARAMETER IncludeVideo
    Obejmij takze pliki mp4/mov/3gp.

.PARAMETER NoGroupSidecars
    Nie wiaz plikow o tej samej nazwie bazowej (np. .dng + .jpg) w jedna grupe.

.PARAMETER PassThru
    Zamiast raportu tekstowego zwroc obiekt z wynikiem: Actions (planowane
    zmiany nazw), Unchanged, Problems, licznikami i - po -Commit - LogPath.
    Uzywa tego PhotoRename-GUI.ps1, zeby nie dublowac logiki ani nie parsowac
    tekstu z konsoli. Przydatne tez we wlasnych skryptach.

.EXAMPLE
    .\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse
    Tylko podglad.

.EXAMPLE
    .\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse -Commit
    Zmiana nazw plus log do cofniecia.

.EXAMPLE
    .\Rename-Photos.ps1 -Path D:\Wycieczka -Recurse -Suffix '-PXL' -Commit
    Nazwy w postaci 20260819_040725644Z-20260819_070725-PXL.jpg
    Pierwszy czlon to UTC - daje kolejnosc chronologiczna nawet przy zdjeciach
    z kilku stref. Drugi czlon to czas lokalny miejsca wykonania.

.EXAMPLE
    .\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse -Format 'yyyyMMdd_HHmmss' -Commit
    Krotkie nazwy z samym czasem lokalnym: 20260819_150007.jpg
    Bez czlonu UTC, wiec przy zdjeciach z kilku stref moga nie sortowac sie
    chronologicznie.

.EXAMPLE
    .\Rename-Photos.ps1 -Path D:\Zdjecia\IMG_0001.jpg -Inspect
    Sprawdzenie, co skrypt widzi w konkretnym pliku.

.EXAMPLE
    .\Rename-Photos.ps1 -Undo .\rename-log-20260907-101500.csv
    Cofniecie wykonanej zmiany nazw.
#>
[CmdletBinding(DefaultParameterSetName = 'Rename')]
param(
    [Parameter(ParameterSetName = 'Rename', Position = 0)]
    [string[]]$Path = '.',

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$Recurse,

    [Parameter(ParameterSetName = 'Rename')]
    [string]$Format = '%u-yyyyMMdd_HHmmss-%m',

    [Parameter(ParameterSetName = 'Rename')]
    [string]$Prefix = '',

    [Parameter(ParameterSetName = 'Rename')]
    [string]$Suffix = '',

    [Parameter(ParameterSetName = 'Rename')]
    [string]$ReferenceZone,

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$Sequence,

    [Parameter(ParameterSetName = 'Rename')]
    [ValidateSet('Auto', 'Gps', 'Exif', 'Local')]
    [string]$TimeSource = 'Auto',

    [Parameter(ParameterSetName = 'Rename')]
    [string[]]$Extension,

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$IncludeVideo,

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$Commit,

    [Parameter(ParameterSetName = 'Rename')]
    [string[]]$Only,

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$Inspect,

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$NoGroupSidecars,

    [Parameter(ParameterSetName = 'Rename')]
    [switch]$PassThru,

    [Parameter(ParameterSetName = 'Rename')]
    [string]$LogPath,

    [Parameter(ParameterSetName = 'Undo', Mandatory = $true)]
    [string]$Undo,

    [Parameter(ParameterSetName = 'Version', Mandatory = $true)]
    [switch]$Version,

    [string]$DataFile
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$inv = [System.Globalization.CultureInfo]::InvariantCulture

# Numer wersji trzymamy w jednym pliku, zeby nie rozjechal sie miedzy skryptem,
# oknem i changelogiem.
$toolVersion = 'nieznana'
$versionFile = Join-Path $scriptDir 'VERSION'
if (Test-Path -LiteralPath $versionFile) {
    $toolVersion = ([string](Get-Content -LiteralPath $versionFile -TotalCount 1)).Trim()
}

if ($PSCmdlet.ParameterSetName -eq 'Version') {
    Write-Host ("PhotoRename {0}" -f $toolVersion)
    return
}

foreach ($pair in @(@('Prefix', $Prefix), @('Suffix', $Suffix))) {
    if ($pair[1] -match '[\\/:*?"<>|]') {
        throw "-$($pair[0]) '$($pair[1])' zawiera znak niedozwolony w nazwie pliku."
    }
}

# ================================================================ functions

function Format-Offset([int]$seconds, [string]$style) {
    $sign = '+'
    if ($seconds -lt 0) { $sign = '-' }
    $a = [Math]::Abs($seconds)
    # Floor, nie [int]. PowerShell przy rzutowaniu [int] ZAOKRAGLA, wiec
    # [int](20700 / 3600) dawalo 6 zamiast 5 i strefa +05:45 wypisywala sie
    # jako +0645. Dotyczy kazdej strefy o niepelnej godzinie: Indie +05:30,
    # Nepal +05:45, Iran +03:30, Nowa Fundlandia -03:30, Chatham +12:45.
    $h = [int][Math]::Floor($a / 3600)
    $m = [int][Math]::Floor(($a % 3600) / 60)
    if ($style -eq 'compact') { return '{0}{1:00}{2:00}' -f $sign, $h, $m }
    return '{0}{1:00}:{2:00}' -f $sign, $h, $m
}

# Zwraca $null, gdy format wymaga znacznika %u, a pliku nie da sie umiescic na
# osi UTC (brak GPS-u i brak tagu offsetu). Wolajacy musi to obsluzyc.
function New-BaseName($resolved, [string]$fmt, [string]$pre, [string]$suf) {
    # Podstawiane teksty musza byc w apostrofach, inaczej ToString potraktuje
    # ich litery jako specyfikatory formatu (np. 's' w 'Warsaw' -> sekundy).
    $f = $fmt
    if ($f.Contains('%u')) {
        if (-not $resolved.UtcStamp) { return $null }
        $f = $f.Replace('%u', "'" + $resolved.UtcStamp + "Z'")
    }
    if ($f.Contains('%z')) {
        $f = $f.Replace('%z', "'" + (Format-Offset ([int]$resolved.OffsetSeconds) 'compact') + "'")
    }
    if ($f.Contains('%Z')) {
        $z = 'brak-strefy'
        if ($resolved.Zone) { $z = $resolved.Zone.Replace('/', '-').Replace("'", '') }
        $f = $f.Replace('%Z', "'" + $z + "'")
    }
    if ($f.Contains('%m')) {
        $model = Format-ModelForName $resolved.Model
        if ($model) {
            $f = $f.Replace('%m', "'" + $model + "'")
        } else {
            # Brak modelu w EXIF-ie: usuwamy tez separator przed znacznikiem,
            # zeby nazwa nie konczyla sie wiszacym myslnikiem.
            $f = $f -replace '[-_]?%m', ''
        }
    }
    # Prefiks i sufiks doklejamy po sformatowaniu daty, a nie do samego formatu -
    # inaczej ich litery tez zostalyby zinterpretowane ('_FOTO' zgubiloby 'F').
    return $pre + $resolved.Local.ToString($f, $inv) + $suf
}

function Format-Coord($v) {
    if ($null -eq $v) { return '-' }
    return ([double]$v).ToString('F6', $inv)
}

# Model aparatu z EXIF-u ('Pixel 10 Pro') na czlon nazwy pliku ('Pixel_10_Pro').
# Spacje ida na podkreslnik, zeby myslnik zostal wylacznie separatorem czlonow.
# Zwraca '' gdy w pliku nie ma modelu.
function Format-ModelForName([string]$model) {
    if ([string]::IsNullOrWhiteSpace($model)) { return '' }
    $m = $model.Trim()
    $m = $m -replace '[\x00-\x1F]', ''          # znaki kontrolne
    $m = $m -replace '[\\/:*?"<>|]', ''         # zabronione w nazwach plikow
    $m = $m.Replace("'", '')                    # apostrof rozwalilby cytowanie w formacie
    $m = $m -replace '\s+', '_'
    return $m.Trim([char[]]'_-. ')              # Windows nie lubi konca na kropce ani spacji
}

# Sciezka podana na wejsciu potrafi przyjechac w kiepskim stanie: z koncowym
# backslashem, w cudzyslowach, albo - gdy poszla przez cmd.exe - z cudzyslowem
# wklejonym w srodek, bo koncowy backslash go zeskejpowal.
function Normalize-InputPath([string]$raw) {
    if ($null -eq $raw) { return '' }
    $p = $raw.Trim()

    if ($p.Contains('"')) {
        # W nazwach plikow Windows cudzyslow nie moze wystapic, wiec wszystko od
        # niego dalej to smieci po sklejeniu argumentow.
        $cut = $p.Substring(0, $p.IndexOf('"')).Trim()
        Write-Warning ("Sciezka zawierala cudzyslow (najpewniej przez koncowy backslash w cudzyslowach). Uzywam: {0}" -f $cut)
        $p = $cut
    }

    $p = $p.Trim("'")
    # Koncowy separator zdejmujemy, ale nie z korzenia dysku - 'C:' bez
    # backslasha oznacza katalog biezacy na tym dysku, a nie caly dysk.
    while ($p.Length -gt 3 -and ($p.EndsWith('\') -or $p.EndsWith('/'))) {
        $p = $p.Substring(0, $p.Length - 1)
    }
    return $p
}

# Wykonuje zestaw zmian nazw w jednym folderze lub wielu. Nazwa docelowa moze
# byc chwilowo zajeta przez inny plik z tej samej partii - stad kolejne przebiegi,
# a cykle (a->b, b->a) przerywamy nazwa tymczasowa.
# $jobs: obiekty z polami Current, Target, Label oraz IsTemp = $false.
function Invoke-RenameJobs($jobs, [bool]$quiet) {
    $okCount = 0
    $errCount = 0
    $done = [System.Collections.Generic.List[object]]::new()

    $queue = [System.Collections.Generic.List[object]]::new()
    foreach ($j in $jobs) { $queue.Add($j) }

    while ($queue.Count -gt 0) {
        $moved = 0
        $pending = [System.Collections.Generic.List[object]]::new()

        foreach ($job in $queue) {
            $caseOnly = ($job.Current -ne $job.Target) -and ($job.Current -ieq $job.Target)
            if ((Test-Path -LiteralPath $job.Target) -and -not $caseOnly) {
                $pending.Add($job)
                continue
            }
            try {
                if ($caseOnly) {
                    # Windows uznaje obie nazwy za te sama, wiec przez nazwe tymczasowa
                    $tmp = "$($job.Target).tmp-rename"
                    Rename-Item -LiteralPath $job.Current -NewName ([System.IO.Path]::GetFileName($tmp))
                    Rename-Item -LiteralPath $tmp -NewName ([System.IO.Path]::GetFileName($job.Target))
                } else {
                    Rename-Item -LiteralPath $job.Current -NewName ([System.IO.Path]::GetFileName($job.Target))
                }
                if (-not $quiet) {
                    Write-Host ("  {0}  ->  {1}" -f $job.Label, ([System.IO.Path]::GetFileName($job.Target)))
                }
                $done.Add($job)
                $okCount = $okCount + 1
                $moved = $moved + 1
            } catch {
                Write-Warning ("Nie udalo sie: {0} -> {1} : {2}" -f $job.Current, ([System.IO.Path]::GetFileName($job.Target)), $_.Exception.Message)
                $errCount = $errCount + 1
            }
        }

        if ($pending.Count -eq 0) { break }

        if ($moved -eq 0) {
            # Same blokady. Odsuwamy jeden plik na nazwe tymczasowa, zeby zwolnic
            # nazwe dla nastepnego w cyklu. Plik, ktory jest juz na nazwie
            # tymczasowej, pomijamy - inaczej krecilibysmy sie w kolko.
            $victim = $null
            foreach ($job in $pending) {
                if (-not $job.IsTemp) { $victim = $job; break }
            }
            if ($null -eq $victim) {
                foreach ($job in $pending) {
                    Write-Warning ("Nazwa docelowa jest zajeta przez plik z zewnatrz: {0}" -f $job.Target)
                    $errCount = $errCount + 1
                }
                break
            }
            $tmp = "$($victim.Current).__ren_tmp"
            $k = 0
            while (Test-Path -LiteralPath $tmp) { $k = $k + 1; $tmp = "$($victim.Current).__ren_tmp$k" }
            try {
                Rename-Item -LiteralPath $victim.Current -NewName ([System.IO.Path]::GetFileName($tmp))
                $victim.Current = $tmp
                $victim.IsTemp = $true
            } catch {
                Write-Warning ("Nie moge rozplatac kolejnosci dla {0}: {1}" -f $victim.Current, $_.Exception.Message)
                $pending.Remove($victim) | Out-Null
                $errCount = $errCount + 1
            }
        }

        $queue = $pending
    }

    return [pscustomobject]@{ Ok = $okCount; Err = $errCount; Done = $done }
}

function Show-Inspection($resolved, $file, [string]$fmt, [string]$pre, [string]$suf) {
    Write-Host ''
    Write-Host $file.FullName -ForegroundColor Cyan
    Write-Host ("  format         : {0}" -f $resolved.Kind)
    Write-Host ("  aparat         : {0}" -f (("{0} {1}" -f $resolved.Make, $resolved.Model).Trim()))
    Write-Host ("  wspolrzedne    : {0}, {1}" -f (Format-Coord $resolved.Lat), (Format-Coord $resolved.Lon))

    $zoneText = '(nie ustalono)'
    if ($resolved.LocationZone) { $zoneText = $resolved.LocationZone }
    Write-Host ("  strefa z GPS   : {0}" -f $zoneText)
    if ($resolved.Zone -and $resolved.Zone -ne $resolved.LocationZone) {
        Write-Host ("  strefa nazwy   : {0}" -f $resolved.Zone)
    }

    if ($null -ne $resolved.CameraOffsetSeconds) {
        Write-Host ("  zegar aparatu  : UTC{0}" -f (Format-Offset ([int]$resolved.CameraOffsetSeconds) 'colon'))
    }
    if ($resolved.Ok) {
        Write-Host ("  czas lokalny   : {0} {1}" -f $resolved.Local.ToString('yyyy-MM-dd HH:mm:ss', $inv), $resolved.OffsetText) -ForegroundColor Green
        if ($resolved.UtcStamp) { Write-Host ("  czas UTC       : {0}" -f $resolved.UtcStamp) }
        Write-Host ("  zrodlo czasu   : {0}" -f $resolved.TimeSource)
        $newBase = New-BaseName $resolved $fmt $pre $suf
        if ($null -eq $newBase) {
            Write-Host '  nowa nazwa     : (pominiete - format wymaga %u, a brak czasu UTC)' -ForegroundColor Yellow
        } else {
            Write-Host ("  nowa nazwa     : {0}{1}" -f $newBase, $file.Extension.ToLowerInvariant())
        }
    } else {
        Write-Host ("  BLAD           : {0}" -f $resolved.Error) -ForegroundColor Yellow
    }
    if ($resolved.Note) {
        Write-Host ("  uwaga          : {0}" -f $resolved.Note) -ForegroundColor DarkYellow
    }
}

# ================================================================ undo mode

if ($PSCmdlet.ParameterSetName -eq 'Undo') {
    # Logi trafiaja do podfolderu logs\, ale w starszym ukladzie lezaly obok
    # skryptu - a uzytkownik moze podac samo nazwe pliku. Szukamy po kolei.
    if (-not (Test-Path -LiteralPath $Undo)) {
        $leaf = Split-Path -Leaf $Undo
        $found = $null
        foreach ($cand in @((Join-Path (Join-Path $scriptDir 'logs') $leaf), (Join-Path $scriptDir $leaf))) {
            if (Test-Path -LiteralPath $cand) { $found = $cand; break }
        }
        if (-not $found) { throw "Nie ma pliku logu: $Undo" }
        Write-Verbose ("Log znaleziony jako {0}" -f $found)
        $Undo = $found
    }
    $rows = @(Import-Csv -LiteralPath $Undo)
    if ($rows.Count -eq 0) { Write-Host 'Log jest pusty, nic do cofania.'; return }

    $jobs = [System.Collections.Generic.List[object]]::new()
    $missing = 0
    # od konca, zeby lancuchy a->b, b->c rozwijaly sie w naturalnej kolejnosci
    for ($i = $rows.Count - 1; $i -ge 0; $i--) {
        $row = $rows[$i]
        if (-not (Test-Path -LiteralPath $row.New)) {
            Write-Warning "Pomijam (nie ma pliku): $($row.New)"
            $missing = $missing + 1
            continue
        }
        $jobs.Add([pscustomobject]@{
                Current = $row.New
                Target  = $row.Old
                Label   = [System.IO.Path]::GetFileName($row.New)
                IsTemp  = $false
            })
    }

    $res = Invoke-RenameJobs $jobs $false
    Write-Host ''
    Write-Host ("Cofnieto: {0}   Pominieto/blad: {1}" -f $res.Ok, ($res.Err + $missing))
    return
}

# ============================================================ load library

$csPath = Join-Path $scriptDir 'PhotoTime.cs'
$dllPath = Join-Path $scriptDir 'PhotoTime.dll'
if (-not (Test-Path -LiteralPath $csPath)) {
    throw "Brak pliku PhotoTime.cs obok skryptu ($scriptDir)."
}

if (-not ('PhotoTime.Resolver' -as [type])) {
    $needBuild = $true
    if (Test-Path -LiteralPath $dllPath) {
        $needBuild = (Get-Item -LiteralPath $csPath).LastWriteTimeUtc -gt (Get-Item -LiteralPath $dllPath).LastWriteTimeUtc
    }
    $loaded = $false
    if ($needBuild) {
        Write-Verbose 'Kompiluje PhotoTime.cs (tylko przy pierwszym uruchomieniu)...'
        try {
            Add-Type -Path $csPath -OutputAssembly $dllPath -OutputType Library
        } catch {
            # folder tylko do czytania albo DLL w uzyciu - kompilujemy w pamieci
            Write-Verbose "Nie moge zapisac DLL: $($_.Exception.Message). Kompiluje w pamieci."
            Add-Type -Path $csPath
            $loaded = $true
        }
    }
    if (-not $loaded) { Add-Type -Path $dllPath }
}

# =========================================================== timezone data

if (-not $DataFile) { $DataFile = Join-Path $scriptDir 'tzdata.bin' }
if (-not (Test-Path -LiteralPath $DataFile)) {
    throw "Brak pliku danych stref czasowych: $DataFile"
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$db = [PhotoTime.TzDb]::Load((Convert-Path -LiteralPath $DataFile))
$sw.Stop()

# -1 oznacza "czas lokalny miejsca wykonania"
$refZoneIdx = -1
if ($ReferenceZone) {
    $refZoneIdx = $db.ZoneIndexByName($ReferenceZone)
    if ($refZoneIdx -lt 0) {
        $hint = @($db.ZoneNames | Where-Object { $_ -like "*$ReferenceZone*" } | Sort-Object | Select-Object -First 12)
        $msg = "Nie znam strefy '$ReferenceZone'. Podaj nazwe IANA, np. Europe/Athens."
        if ($hint.Count -gt 0) { $msg += " Moze chodzilo o: " + ($hint -join ', ') }
        throw $msg
    }
    Write-Host ("Wszystkie nazwy w strefie {0}." -f $db.ZoneNames[$refZoneIdx]) -ForegroundColor Cyan
}
Write-Verbose ("PhotoRename {0}; strefy: tzdata {1}, {2} stref, {3} wielokatow, wczytane w {4} ms" -f `
        $toolVersion, $db.TzVersion, $db.ZoneNames.Count, $db.PolygonCount, $sw.ElapsedMilliseconds)

# =========================================================== collect files

$photoExt = @('.jpg', '.jpeg', '.heic', '.heif', '.dng', '.tif', '.tiff')
$videoExt = @('.mp4', '.mov', '.3gp')
$sidecarExt = @('.xmp', '.aae')

if ($Extension) {
    $mediaExt = @()
    foreach ($e in $Extension) {
        if ($e.StartsWith('.')) { $mediaExt += $e.ToLowerInvariant() } else { $mediaExt += '.' + $e.ToLowerInvariant() }
    }
} elseif ($IncludeVideo) {
    $mediaExt = $photoExt + $videoExt
} else {
    $mediaExt = $photoExt
}

$files = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
$sidecars = [System.Collections.Generic.List[System.IO.FileInfo]]::new()

foreach ($rawPath in $Path) {
    $p = Normalize-InputPath $rawPath
    if ([string]::IsNullOrWhiteSpace($p)) { continue }
    if (-not (Test-Path -LiteralPath $p)) { Write-Warning "Nie ma sciezki: $p"; continue }
    $item = Get-Item -LiteralPath $p
    if ($item.PSIsContainer) {
        $found = @(Get-ChildItem -LiteralPath $item.FullName -File -Recurse:$Recurse)
    } else {
        $found = @($item)
    }
    foreach ($f in $found) {
        $e = $f.Extension.ToLowerInvariant()
        if ($mediaExt -contains $e) { $files.Add($f) }
        elseif ($sidecarExt -contains $e) { $sidecars.Add($f) }
    }
}

if ($files.Count -eq 0) {
    Write-Host ("Nie znaleziono plikow o rozszerzeniach: {0}" -f ($mediaExt -join ', '))
    return
}
Write-Host ("Znaleziono {0} plikow." -f $files.Count)

# ================================================================= inspect

if ($Inspect) {
    foreach ($f in ($files | Sort-Object FullName)) {
        $r = [PhotoTime.Resolver]::Resolve($f.FullName, $db, $TimeSource, $refZoneIdx)
        Show-Inspection $r $f $Format $Prefix $Suffix
    }
    return
}

# =============================================== resolve, grouped by stem

# Pliki o tej samej nazwie bazowej w tym samym folderze (IMG_1.dng + IMG_1.jpg)
# musza dostac te sama nowa nazwe. Zdjecia i filmy trzymamy osobno: po pierwszym
# przebiegu zdjecie i film z tej samej sekundy maja te sama nazwe bazowa, a to
# sa dwa rozne ujecia, nie para plikow.
$groups = @{}
foreach ($f in $files) {
    if ($NoGroupSidecars) {
        $key = $f.FullName.ToLowerInvariant()
    } else {
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
        $class = 'foto'
        if ($videoExt -contains $f.Extension.ToLowerInvariant()) { $class = 'wideo' }
        $key = (([System.IO.Path]::Combine($f.DirectoryName, $stem)) + '|' + $class).ToLowerInvariant()
    }
    if (-not $groups.ContainsKey($key)) {
        $groups[$key] = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    }
    $groups[$key].Add($f)
}

# gdy grupa ma kilka plikow, pytamy najpierw ten, ktory najpewniej ma pelny EXIF
$extRank = @{ '.jpg' = 0; '.jpeg' = 0; '.heic' = 1; '.heif' = 1; '.dng' = 2; '.tif' = 3; '.tiff' = 3; '.mp4' = 8; '.mov' = 8; '.3gp' = 8 }

$plan = [System.Collections.Generic.List[object]]::new()
$problems = [System.Collections.Generic.List[object]]::new()
$countGps = 0
$countExif = 0
$countLocal = 0

$groupKeys = @($groups.Keys | Sort-Object)
$showProgress = $groupKeys.Count -gt 50
$progressEvery = [Math]::Max(1, [int][Math]::Floor($groupKeys.Count / 40))
$n = 0
foreach ($key in $groupKeys) {
    $n = $n + 1
    # Write-Progress odrysowuje pasek w konsoli i kosztuje ok. 4,5 ms na wywolanie.
    # Przy 915 plikach dawalo to 4,2 s z 6,8 s calego czasu dzialania - wiecej niz
    # samo czytanie EXIF-u. Dlatego odswiezamy najwyzej kilkadziesiat razy.
    if ($showProgress -and ($n % $progressEvery -eq 0)) {
        Write-Progress -Activity 'Czytam EXIF' -Status "$n / $($groupKeys.Count)" -PercentComplete ([int](100 * $n / $groupKeys.Count))
    }

    # Grupa jednoelementowa to zdecydowanie najczestszy przypadek - Sort-Object
    # kosztuje wtedy wiecej niz cala reszta petli.
    if ($groups[$key].Count -eq 1) {
        $members = @($groups[$key][0])
    } else {
        $members = @($groups[$key] | Sort-Object `
            @{ Expression = { $rank = $extRank[$_.Extension.ToLowerInvariant()]; if ($null -eq $rank) { 9 } else { $rank } } }, `
            @{ Expression = { $_.Name } })
    }

    $resolved = $null
    $usedFile = $null
    foreach ($m in $members) {
        $r = [PhotoTime.Resolver]::Resolve($m.FullName, $db, $TimeSource, $refZoneIdx)
        if ($r.Ok) { $resolved = $r; $usedFile = $m; break }
        if ($null -eq $resolved) { $resolved = $r; $usedFile = $m }
    }

    if (-not $resolved.Ok) {
        foreach ($m in $members) {
            $problems.Add([pscustomobject]@{
                    Plik   = $m.Name
                    Folder = $m.DirectoryName
                    Powod  = $resolved.Error
                })
        }
        continue
    }

    $base = New-BaseName $resolved $Format $Prefix $Suffix
    if ($null -eq $base) {
        foreach ($m in $members) {
            $problems.Add([pscustomobject]@{
                    Plik   = $m.Name
                    Folder = $m.DirectoryName
                    Powod  = 'format wymaga czasu UTC (%u), a tego pliku nie da sie umiescic na osi UTC'
                })
        }
        continue
    }
    if ($base -match '[\\/:*?"<>|]') {
        throw "Format '$Format' daje nazwe z niedozwolonym znakiem: $base"
    }

    if ($resolved.TimeSource -like 'GPS-zone*') { $countGps = $countGps + 1 }
    elseif ($resolved.TimeSource -eq 'ExifOffset') { $countExif = $countExif + 1 }
    else { $countLocal = $countLocal + 1 }

    $carry = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    foreach ($m in $members) { $carry.Add($m) }
    if (-not $NoGroupSidecars) {
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($members[0].Name)
        foreach ($s in $sidecars) {
            if ($s.DirectoryName -eq $members[0].DirectoryName -and
                [System.IO.Path]::GetFileNameWithoutExtension($s.Name) -eq $stem) { $carry.Add($s) }
        }
    }

    # Klucz porzadkowy to zawsze moment w UTC, a nie czas lokalny - tylko UTC
    # jest wspolna osia dla zdjec z roznych stref. Milisekundy sa w kluczu,
    # zeby seria zdjec z jednej sekundy tez ustawila sie w kolejnosci.
    if ($null -ne $resolved.UtcSeconds) {
        $sortKey = [long]$resolved.UtcSeconds * 1000 + $resolved.Local.Millisecond
    } else {
        $sortKey = [long](($resolved.Local - [datetime]'1970-01-01').TotalSeconds) * 1000 + $resolved.Local.Millisecond
    }

    $plan.Add([pscustomobject]@{
            Base     = $base
            Group    = $key
            Files    = $carry
            Resolved = $resolved
            Source   = $usedFile
            SortKey  = $sortKey
        })
}
if ($showProgress) { Write-Progress -Activity 'Czytam EXIF' -Completed }

# =========================================================== numer porzadkowy

# Numer nadajemy po kolejnosci w UTC, wiec sortowanie po nazwie jest zgodne z
# chronologia takze wtedy, gdy zdjecia pochodza z roznych stref czasowych.
if ($Sequence) {
    $ordered = @($plan | Sort-Object SortKey, @{ Expression = { $_.Source.Name } })
    $width = [Math]::Max(4, ([string]$ordered.Count).Length)
    $seq = 0
    foreach ($g in $ordered) {
        $seq = $seq + 1
        $g.Base = $seq.ToString($inv).PadLeft($width, '0') + '_' + $g.Base
    }
    Write-Host ("Numeracja porzadkowa wg czasu UTC: {0} pozycji, {1} cyfr." -f $ordered.Count, $width) -ForegroundColor Cyan
    Write-Host 'Uwaga: dosypanie zdjec do folderu i ponowne uruchomienie przenumeruje wszystko od nowa.' -ForegroundColor DarkYellow
}

# ===================================================== collision resolution

# Nazwy nalezace do nas - takie moga sie zwolnic w trakcie.
$ours = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($f in $files) { [void]$ours.Add($f.FullName) }
foreach ($s in $sidecars) { [void]$ours.Add($s.FullName) }

$claimed = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$actions = [System.Collections.Generic.List[object]]::new()

# Zawartosc katalogu czytamy raz i trzymamy w zbiorze, zamiast wolac Test-Path
# na kazda kandydujaca nazwe. Test-Path kosztowal 185 ms na 915 plikow, a zbior
# 11 ms. Kolizje rozstrzygamy przed jakakolwiek zmiana nazw, wiec zbior nie ma
# jak sie zdezaktualizowac.
$existingByDir = @{}

function Get-ExistingNames([string]$dir) {
    if (-not $existingByDir.ContainsKey($dir)) {
        $set = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($p in [System.IO.Directory]::GetFiles($dir)) { [void]$set.Add($p) }
        $existingByDir[$dir] = $set
    }
    return $existingByDir[$dir]
}

function Test-BaseFree($group, [string]$base, $claimedSet, $oursSet) {
    $dir = $group.Files[0].DirectoryName
    $existing = Get-ExistingNames $dir
    foreach ($f in $group.Files) {
        $target = [System.IO.Path]::Combine($dir, ($base + $f.Extension.ToLowerInvariant()))
        if ($claimedSet.Contains($target)) { return $false }
        if ($existing.Contains($target) -and -not $oursSet.Contains($target)) { return $false }
    }
    return $true
}

function Add-GroupActions($group, [string]$base, $claimedSet, $actionList) {
    $dir = $group.Files[0].DirectoryName
    foreach ($f in $group.Files) {
        $target = [System.IO.Path]::Combine($dir, ($base + $f.Extension.ToLowerInvariant()))
        [void]$claimedSet.Add($target)
        $actionList.Add([pscustomobject]@{
                Old      = $f.FullName
                New      = $target
                Same     = ($f.FullName -eq $target)
                # Pliki z jednej grupy musza dostac te sama nazwe. Okno wiaze po tym
                # polu zaznaczenia w tabeli, a -Only dobiera po nim reszte grupy.
                Group    = $group.Group
                Zone     = $group.Resolved.Zone
                Location = $group.Resolved.LocationZone
                Offset   = $group.Resolved.OffsetText
                Source   = $group.Resolved.TimeSource
                Note     = $group.Resolved.Note
            })
    }
}

# Najpierw grupy, ktore juz maja poprawna nazwe - inaczej mogloby im ja zabrac
# inne zdjecie z tej samej sekundy.
# Sortujemy po momencie w UTC, nie po czasie lokalnym. Przy cofnieciu zegara
# godzina 02:00-02:59 wystepuje dwa razy i ma ten sam czas lokalny - sortowanie
# po nim przydzielaloby sufiks _1 pozniejszemu albo wczesniejszemu zdjeciu
# zaleznie od nazwy pliku, czyli losowo.
$sorted = @($plan | Sort-Object @{ Expression = { $_.SortKey } }, @{ Expression = { $_.Source.Name } })
$pending = [System.Collections.Generic.List[object]]::new()

foreach ($g in $sorted) {
    $allSame = $true
    foreach ($f in $g.Files) {
        if ([System.IO.Path]::GetFileNameWithoutExtension($f.Name) -ne $g.Base) { $allSame = $false; break }
    }
    if ($allSame) { Add-GroupActions $g $g.Base $claimed $actions } else { $pending.Add($g) }
}

# Seria zdjec z tej samej sekundy zajmuje kolejne sufiksy _1, _2, ... Bez
# podpowiedzi, od ktorego numeru zaczac, kazde nastepne zdjecie przechodziloby
# cala zajeta liste od zera.
# Podpowiedz jest osobna dla kazdego zestawu rozszerzen: kolizja dotyczy pelnej
# nazwy pliku, wiec .heic moze uzyc bazy, ktora zajal juz .jpg.
$suffixHint = @{}

foreach ($g in $pending) {
    $extKey = (@($g.Files | ForEach-Object { $_.Extension.ToLowerInvariant() } | Sort-Object -Unique) -join ',')
    $hintKey = ($g.Files[0].DirectoryName + '|' + $g.Base + '|' + $extKey).ToLowerInvariant()

    # Typ jawnie int i zwiekszanie przez dodanie, a nie przez ++. Windows
    # PowerShell 5.1 wysypuje sie przy kompilacji na '$zmienna++' w petli while
    # wewnatrz foreach, gdy zmienna dostaje wartosci o roznych typach (tu: 0
    # oraz nietypowana wartosc z hashtablicy) - ArgumentException z
    # Compiler.CompileIncrementOrDecrement.
    [int]$suffix = 0
    if ($suffixHint.ContainsKey($hintKey)) { $suffix = [int]$suffixHint[$hintKey] }
    while ($true) {
        $base = $g.Base
        if ($suffix -gt 0) { $base = "$($g.Base)_$suffix" }
        if (Test-BaseFree $g $base $claimed $ours) { break }
        $suffix = $suffix + 1
        if ($suffix -gt 99999) {
            throw "Nie moge znalezc wolnej nazwy dla $($g.Base) w $($g.Files[0].DirectoryName)"
        }
    }
    $suffixHint[$hintKey] = [int]($suffix + 1)
    Add-GroupActions $g $base $claimed $actions
}

# ================================================================== report

$toDo = @($actions | Where-Object { -not $_.Same })
$already = @($actions | Where-Object { $_.Same })

# -Only zaweza zmiane nazw do wskazanych plikow, ale dopiero TU - po ustaleniu
# nazw dla calego zbioru. Dzieki temu plik dostaje dokladnie te nazwe, ktora
# pokazal podglad. Gdyby zamiast tego zwezic wejscie (-Path), kolizje
# rozstrzygnelyby sie w mniejszym zbiorze i nazwa mogla by wyjsc inna.
if ($Only) {
    $wanted = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($o in $Only) {
        $p = Normalize-InputPath $o
        if ([string]::IsNullOrWhiteSpace($p)) { continue }
        try { [void]$wanted.Add([System.IO.Path]::GetFullPath($p)) } catch { Write-Warning "Zla sciezka w -Only: $o" }
    }
    # Pliki o wspolnej nazwie bazowej (IMG_1.jpg + IMG_1.dng) musza dostac te
    # sama nowa nazwe, wiec wskazanie jednego z nich bierze cala grupe.
    $wantedGroups = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($a in $toDo) {
        if ($wanted.Contains($a.Old)) { [void]$wantedGroups.Add($a.Group) }
    }
    $before = $toDo.Count
    $toDo = @($toDo | Where-Object { $wanted.Contains($_.Old) -or $wantedGroups.Contains($_.Group) })
    if ($toDo.Count -eq 0) {
        Write-Warning 'Zaden z plikow podanych w -Only nie wymaga zmiany nazwy.'
    } else {
        Write-Host ("Zawezenie -Only: {0} z {1} plikow do zmiany." -f $toDo.Count, $before) -ForegroundColor Cyan
    }
}

# Obiekt zbiorczy dla wolajacego (GUI albo inny skrypt). Budujemy go zawsze,
# zwracamy tylko przy -PassThru.
function New-ResultObject([string]$phase, $renameResult) {
    # Kolekcje przepisujemy do tablic osobnymi instrukcjami. Windows PowerShell
    # 5.1 wywala ArgumentException z PSToObjectArrayBinder, gdy '@(...)' na
    # List[object] trafi wprost do literalu tablicy asocjacyjnej w funkcji.
    $problemsOut = $problems.ToArray()
    $r = [ordered]@{
        Phase     = $phase          # 'Preview' albo 'Commit'
        Actions   = $toDo
        Unchanged = $already
        Problems  = $problemsOut
        CountGps  = $countGps
        CountExif = $countExif
        CountLocal = $countLocal
        TzVersion = $db.TzVersion
        Format    = $Format
        Renamed   = 0
        Errors    = 0
        LogPath   = $null
    }
    if ($renameResult) {
        $r['Renamed'] = $renameResult.Ok
        $r['Errors'] = $renameResult.Err
        $r['LogPath'] = $renameResult.LogPath
    }
    return [pscustomobject]$r
}

if ($PassThru) { Write-Verbose 'Tryb -PassThru: raport tekstowy pominiety.' }

if (-not $PassThru) {

Write-Host ''
if ($toDo.Count -gt 0) {
    $rows = foreach ($a in $toDo) {
        $z = '-'
        if ($a.Zone) { $z = $a.Zone }
        $row = [ordered]@{
            'Stara nazwa' = [System.IO.Path]::GetFileName($a.Old)
            'Nowa nazwa'  = [System.IO.Path]::GetFileName($a.New)
            'Strefa nazwy' = $z
            'UTC'         = $a.Offset
        }
        # Przy -ReferenceZone czas w nazwie nie jest czasem miejsca, wiec warto
        # pokazac, gdzie zdjecie faktycznie powstalo.
        if ($ReferenceZone) {
            $loc = '-'
            if ($a.Location) { $loc = $a.Location }
            $row['Miejsce'] = $loc
        }
        $row['Zrodlo'] = $a.Source
        [pscustomobject]$row
    }
    $rows | Format-Table -AutoSize | Out-String -Width 240 | Write-Host
}

$withNotes = @($actions | Where-Object { $_.Note })
if ($withNotes.Count -gt 0) {
    Write-Host 'Uwagi:' -ForegroundColor DarkYellow
    foreach ($a in $withNotes) {
        Write-Host ("  {0}: {1}" -f ([System.IO.Path]::GetFileName($a.Old)), $a.Note) -ForegroundColor DarkYellow
    }
    Write-Host ''
}

if ($problems.Count -gt 0) {
    Write-Host 'Pominiete:' -ForegroundColor Yellow
    $problems | Format-Table -AutoSize | Out-String -Width 220 | Write-Host
    if (@($problems | Where-Object { $_.Powod -like '*%u*' }).Count -gt 0) {
        Write-Host 'Powyzsze pliki nie maja ani wspolrzednych GPS, ani tagu OffsetTimeOriginal, wiec nie' -ForegroundColor Yellow
        Write-Host 'wiadomo, w ktorej chwili UTC powstaly - a domyslny format zaczyna sie od czasu UTC.' -ForegroundColor Yellow
        Write-Host 'Zeby je nazwac samym czasem z EXIF-u, uzyj formatu bez znacznika %u:' -ForegroundColor Yellow
        Write-Host "    -Format 'yyyyMMdd_HHmmss'" -ForegroundColor Yellow
    }
}

Write-Host ("Do zmiany: {0}   Nazwa poprawna od razu: {1}   Pominiete: {2}" -f $toDo.Count, $already.Count, $problems.Count)
Write-Host ("Strefa z GPS: {0}   Offset z EXIF: {1}   Czas lokalny bez korekty: {2}" -f $countGps, $countExif, $countLocal)

}   # koniec bloku raportu tekstowego

if (-not $Commit) {
    if ($PassThru) { return (New-ResultObject 'Preview' $null) }
    Write-Host ''
    Write-Host 'To byl tylko podglad. Dodaj -Commit, zeby wykonac zmiane nazw.' -ForegroundColor Cyan
    return
}

# ================================================================== commit

if ($toDo.Count -eq 0) {
    if ($PassThru) { return (New-ResultObject 'Commit' $null) }
    Write-Host ''
    Write-Host 'Nic do zrobienia.'
    return
}

if (-not $LogPath) {
    $logName = 'rename-log-{0}.csv' -f (Get-Date -Format 'yyyyMMdd-HHmmss')
    $logDir = Join-Path $scriptDir 'logs'
    try {
        if (-not (Test-Path -LiteralPath $logDir)) {
            [void](New-Item -ItemType Directory -Path $logDir -ErrorAction Stop)
        }
        $LogPath = Join-Path $logDir $logName
    } catch {
        # folder narzedzia tylko do czytania - log ratujemy obok skryptu
        Write-Warning ("Nie moge utworzyc folderu {0}: {1}" -f $logDir, $_.Exception.Message)
        $LogPath = Join-Path $scriptDir $logName
    }
}

$jobs = [System.Collections.Generic.List[object]]::new()
foreach ($a in $toDo) {
    $jobs.Add([pscustomobject]@{
            Current = $a.Old
            Target  = $a.New
            Label   = [System.IO.Path]::GetFileName($a.Old)
            Origin  = $a.Old
            IsTemp  = $false
        })
}

$res = Invoke-RenameJobs $jobs $true

$log = [System.Collections.Generic.List[object]]::new()
$stamp = (Get-Date).ToString('s')
foreach ($j in $res.Done) {
    # Version tylko informacyjnie - cofanie czyta wylacznie Old i New, wiec
     # dodatkowa kolumna nie psuje starszych ani nowszych logow.
    $log.Add([pscustomobject]@{ When = $stamp; Version = $toolVersion; Old = $j.Origin; New = $j.Target })
}
$writtenLog = $null
if ($log.Count -gt 0) {
    $log | Export-Csv -LiteralPath $LogPath -NoTypeInformation -Encoding UTF8
    $writtenLog = $LogPath
}

if ($PassThru) {
    return (New-ResultObject 'Commit' ([pscustomobject]@{ Ok = $res.Ok; Err = $res.Err; LogPath = $writtenLog }))
}

Write-Host ''
Write-Host ("Zmieniono nazwy: {0}   Bledy: {1}" -f $res.Ok, $res.Err) -ForegroundColor Green
if ($writtenLog) {
    Write-Host ("Log do cofniecia: {0}" -f $writtenLog)
    Write-Host ("Cofniecie:  .\Rename-Photos.ps1 -Undo `"{0}`"" -f $writtenLog)
}
