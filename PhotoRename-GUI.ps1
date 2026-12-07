<#
.SYNOPSIS
    A window for Rename-Photos.ps1.

.DESCRIPTION
    All the logic - reading EXIF, time zones, planning names, renaming, undoing -
    lives in Rename-Photos.ps1. This window only collects the parameters, runs
    that script with -PassThru in a separate runspace (so it does not freeze) and
    shows the objects it returns. No decision about a name is made here, so there
    are no two copies of the logic that could drift apart.

    Requires STA mode. Start it through PhotoRename-GUI.cmd, or:
        powershell.exe -STA -ExecutionPolicy Bypass -File .\PhotoRename-GUI.ps1

.PARAMETER Path
    A folder or a list of files. Several items come from dropping selected files
    onto PhotoRename-GUI.cmd.

.PARAMETER Language
    Interface language: auto (follows Windows), en or pl.
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Path,

    [ValidateSet('auto', 'en', 'pl')]
    [string]$Language = 'auto'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# Teksty siedza w tym samym pliku, co teksty silnika - jeden zestaw na caly
# program, zeby okno i konsola nie mowily dwoma roznymi glosami.
$stringsPath = Join-Path $scriptDir 'Strings.ps1'
if (-not (Test-Path -LiteralPath $stringsPath)) {
    throw "Missing Strings.ps1 next to this file ($scriptDir)."
}
. $stringsPath

# Jezyk wybrany na liscie w oknie zapisuje sie w PhotoRename.config.json obok
# skryptow i obowiazuje przy nastepnym uruchomieniu - takze w konsoli.
$configPath = Join-Path $scriptDir 'Config.ps1'
if (-not (Test-Path -LiteralPath $configPath)) {
    throw "Missing Config.ps1 next to this file ($scriptDir)."
}
. $configPath
$script:uiLang = Set-PhotoRenameLanguage (Resolve-PhotoRenameLanguage $Language)

$engine = Join-Path $scriptDir 'Rename-Photos.ps1'
if (-not (Test-Path -LiteralPath $engine)) {
    throw (T 'gui.err.noEngine' $scriptDir)
}

if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    Write-Warning (T 'gui.warn.notSta1')
    Write-Warning (T 'gui.warn.notSta2')
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ============================================================ stan aplikacji

$script:job = $null            # uruchomiony [powershell]
$script:jobHandle = $null
$script:jobKind = ''           # 'Preview' | 'Commit' | 'Undo'
$script:lastResult = $null
$script:zoneNames = @()

# Sciezki, ktore ida do -Path: jeden folder albo lista konkretnych plikow
# (po przeciagnieciu ich na okno). Pole tekstowe pokazuje wtedy tylko
# podsumowanie, bo nie zmiesci listy.
$script:inputPaths = @()
$script:settingPath = $false   # pole tekstowe zmieniane programowo, nie przez uzytkownika

# Pliki zaznaczone w tabeli do zmiany nazwy, po starej sciezce.
$script:chosen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$script:syncingChecks = $false # blokada rekurencji, gdy sami ustawiamy pola wyboru
$script:relabeling = $false    # trwa przestawianie napisow na inny jezyk
$script:tzInfo = $null         # wersja i liczba stref, do odtworzenia paska stanu

# Kolumna "Stan" jest zarazem tekstem dla uzytkownika i wartoscia, po ktorej
# kod rozpoznaje wiersz. Tlumaczenia bierzemy raz, do zmiennych, zeby jezyk
# nie rozjechal sie miedzy zapisem a porownaniem.
$script:stChange = T 'gui.state.change'
$script:stSame = T 'gui.state.same'
$script:stSkip = T 'gui.state.skip'
$script:zoneAuto = T 'gui.zoneAuto'

# Etykiety gotowych formatow zaleza od jezyka, a same formaty nie - dlatego
# lista powstaje w funkcji i da sie ja zbudowac od nowa po zmianie jezyka.
function Get-Presets {
    return @(
        [pscustomobject]@{ Label = (T 'gui.preset.default'); Format = '%u-yyyyMMdd_HHmmss-%m' }
        [pscustomobject]@{ Label = (T 'gui.preset.utc'); Format = '%u-yyyyMMdd_HHmmss' }
        [pscustomobject]@{ Label = (T 'gui.preset.offset'); Format = '%u-yyyyMMdd_HHmmss(%z)-%m' }
        [pscustomobject]@{ Label = (T 'gui.preset.zone'); Format = '%u-yyyyMMdd_HHmmss-%Z' }
        [pscustomobject]@{ Label = (T 'gui.preset.short'); Format = 'yyyyMMdd_HHmmss-%m' }
        [pscustomobject]@{ Label = (T 'gui.preset.plain'); Format = 'yyyyMMdd_HHmmss' }
        [pscustomobject]@{ Label = (T 'gui.preset.custom'); Format = $null }
    )
}
$script:presets = Get-Presets

# ==================================================================== okno

$toolVersion = T 'ver.unknown'
$versionFile = Join-Path $scriptDir 'VERSION'
if (Test-Path -LiteralPath $versionFile) {
    $toolVersion = ([string](Get-Content -LiteralPath $versionFile -TotalCount 1)).Trim()
}

$form = New-Object System.Windows.Forms.Form
$form.Text = T 'gui.title' $toolVersion
$form.Size = New-Object System.Drawing.Size(1180, 720)
$form.MinimumSize = New-Object System.Drawing.Size(900, 520)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$form.AllowDrop = $true

function New-Label([string]$text, [int]$x, [int]$y, [int]$w) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text
    $l.Location = New-Object System.Drawing.Point($x, ($y + 3))
    $l.Size = New-Object System.Drawing.Size($w, 20)
    return $l
}

# ---- panel gorny -----------------------------------------------------------

$top = New-Object System.Windows.Forms.Panel
$top.Dock = 'Top'
$top.Height = 128
$top.Padding = New-Object System.Windows.Forms.Padding(10)
$form.Controls.Add($top)

$lblFolder = New-Label (T 'gui.folder') 10 12 60
$top.Controls.Add($lblFolder)

$txtPath = New-Object System.Windows.Forms.TextBox
$txtPath.Location = New-Object System.Drawing.Point(75, 12)
$txtPath.Size = New-Object System.Drawing.Size(720, 24)
$txtPath.Anchor = 'Top, Left, Right'
$txtPath.AllowDrop = $true
$top.Controls.Add($txtPath)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = T 'gui.browse'
$btnBrowse.Location = New-Object System.Drawing.Point(805, 11)
$btnBrowse.Size = New-Object System.Drawing.Size(95, 26)
$btnBrowse.Anchor = 'Top, Right'
$top.Controls.Add($btnBrowse)

$chkRecurse = New-Object System.Windows.Forms.CheckBox
$chkRecurse.Text = T 'gui.recurse'
$chkRecurse.Location = New-Object System.Drawing.Point(915, 13)
$chkRecurse.Size = New-Object System.Drawing.Size(95, 22)
$chkRecurse.Checked = $true
$chkRecurse.Anchor = 'Top, Right'
$top.Controls.Add($chkRecurse)

$chkVideo = New-Object System.Windows.Forms.CheckBox
$chkVideo.Text = T 'gui.video'
$chkVideo.Location = New-Object System.Drawing.Point(1015, 13)
$chkVideo.Size = New-Object System.Drawing.Size(80, 22)
$chkVideo.Anchor = 'Top, Right'
$top.Controls.Add($chkVideo)

# ---- format ----------------------------------------------------------------

$lblFormat = New-Label (T 'gui.format') 10 44 60
$top.Controls.Add($lblFormat)

$cmbPreset = New-Object System.Windows.Forms.ComboBox
$cmbPreset.Location = New-Object System.Drawing.Point(75, 44)
$cmbPreset.Size = New-Object System.Drawing.Size(330, 24)
$cmbPreset.DropDownStyle = 'DropDownList'
foreach ($p in $script:presets) { [void]$cmbPreset.Items.Add($p.Label) }
$cmbPreset.SelectedIndex = 0
$top.Controls.Add($cmbPreset)

$txtFormat = New-Object System.Windows.Forms.TextBox
$txtFormat.Location = New-Object System.Drawing.Point(415, 44)
$txtFormat.Size = New-Object System.Drawing.Size(240, 24)
$txtFormat.Text = $script:presets[0].Format
$txtFormat.ReadOnly = $true
$txtFormat.BackColor = [System.Drawing.SystemColors]::Control
$top.Controls.Add($txtFormat)

$lblZone = New-Label (T 'gui.zoneLabel') 665 44 85
$top.Controls.Add($lblZone)

$cmbZone = New-Object System.Windows.Forms.ComboBox
$cmbZone.Location = New-Object System.Drawing.Point(755, 44)
$cmbZone.Size = New-Object System.Drawing.Size(240, 24)
$cmbZone.DropDownStyle = 'DropDown'
$cmbZone.AutoCompleteMode = 'SuggestAppend'
$cmbZone.AutoCompleteSource = 'ListItems'
$cmbZone.Anchor = 'Top, Right'
$top.Controls.Add($cmbZone)

# ---- prefiks / sufiks ------------------------------------------------------

$lblPrefix = New-Label (T 'gui.prefix') 10 76 60
$top.Controls.Add($lblPrefix)
$txtPrefix = New-Object System.Windows.Forms.TextBox
$txtPrefix.Location = New-Object System.Drawing.Point(75, 76)
$txtPrefix.Size = New-Object System.Drawing.Size(150, 24)
$top.Controls.Add($txtPrefix)

$lblSuffix = New-Label (T 'gui.suffix') 240 76 50
$top.Controls.Add($lblSuffix)
$txtSuffix = New-Object System.Windows.Forms.TextBox
$txtSuffix.Location = New-Object System.Drawing.Point(292, 76)
$txtSuffix.Size = New-Object System.Drawing.Size(150, 24)
$top.Controls.Add($txtSuffix)

$lblHint = New-Object System.Windows.Forms.Label
$lblHint.Text = T 'gui.hint'
$lblHint.Location = New-Object System.Drawing.Point(460, 79)
$lblHint.Size = New-Object System.Drawing.Size(450, 20)
$lblHint.ForeColor = [System.Drawing.Color]::DimGray
$top.Controls.Add($lblHint)

# ---- jezyk -----------------------------------------------------------------

# Lista jezykow powstaje z tablicy tekstow, wiec dolozenie jezyka w Strings.ps1
# pokazuje go tutaj bez dotykania okna.
$lblLang = New-Label (T 'gui.language') 913 76 68
$lblLang.Anchor = 'Top, Right'
$top.Controls.Add($lblLang)

$cmbLang = New-Object System.Windows.Forms.ComboBox
$cmbLang.Location = New-Object System.Drawing.Point(985, 76)
$cmbLang.Size = New-Object System.Drawing.Size(110, 24)
$cmbLang.DropDownStyle = 'DropDownList'
$cmbLang.Anchor = 'Top, Right'
$script:langCodes = @($PhotoRenameTexts.Keys | Sort-Object)
foreach ($code in $script:langCodes) {
    $name = $PhotoRenameLangNames[$code]
    if (-not $name) { $name = $code }
    [void]$cmbLang.Items.Add($name)
}
$cmbLang.SelectedIndex = [Math]::Max(0, [Array]::IndexOf($script:langCodes, $script:uiLang))
$top.Controls.Add($cmbLang)

# ---- panel dolny -----------------------------------------------------------

$bottom = New-Object System.Windows.Forms.Panel
$bottom.Dock = 'Bottom'
$bottom.Height = 96
$form.Controls.Add($bottom)

$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Location = New-Object System.Drawing.Point(10, 8)
$progress.Size = New-Object System.Drawing.Size(1145, 16)
$progress.Anchor = 'Top, Left, Right'
$bottom.Controls.Add($progress)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = T 'gui.status.start'
$lblStatus.Location = New-Object System.Drawing.Point(10, 30)
$lblStatus.Size = New-Object System.Drawing.Size(1145, 20)
$lblStatus.Anchor = 'Top, Left, Right'
$bottom.Controls.Add($lblStatus)

$btnPreview = New-Object System.Windows.Forms.Button
$btnPreview.Text = T 'gui.preview'
$btnPreview.Location = New-Object System.Drawing.Point(10, 56)
$btnPreview.Size = New-Object System.Drawing.Size(120, 30)
$bottom.Controls.Add($btnPreview)

$btnCommit = New-Object System.Windows.Forms.Button
$btnCommit.Text = T 'gui.commit'
$btnCommit.Location = New-Object System.Drawing.Point(140, 56)
$btnCommit.Size = New-Object System.Drawing.Size(130, 30)
$btnCommit.Enabled = $false
$bottom.Controls.Add($btnCommit)

$btnUndo = New-Object System.Windows.Forms.Button
$btnUndo.Text = T 'gui.undo'
$btnUndo.Location = New-Object System.Drawing.Point(280, 56)
$btnUndo.Size = New-Object System.Drawing.Size(130, 30)
$bottom.Controls.Add($btnUndo)

$btnSelectAll = New-Object System.Windows.Forms.Button
$btnSelectAll.Text = T 'gui.selectAll'
$btnSelectAll.Location = New-Object System.Drawing.Point(420, 56)
$btnSelectAll.Size = New-Object System.Drawing.Size(150, 30)
$btnSelectAll.Enabled = $false
$bottom.Controls.Add($btnSelectAll)

# Filtr widoku, nie parametr skanowania - dlatego jest przy tabeli, a nie
# w panelu gornym. Przelaczenie nie uruchamia skanu od nowa.
$chkOnlyChanged = New-Object System.Windows.Forms.CheckBox
$chkOnlyChanged.Text = T 'gui.onlyChanged'
$chkOnlyChanged.Location = New-Object System.Drawing.Point(590, 62)
$chkOnlyChanged.Size = New-Object System.Drawing.Size(220, 22)
$bottom.Controls.Add($chkOnlyChanged)

$btnClose = New-Object System.Windows.Forms.Button
$btnClose.Text = T 'gui.close'
$btnClose.Location = New-Object System.Drawing.Point(1055, 56)
$btnClose.Size = New-Object System.Drawing.Size(100, 30)
$btnClose.Anchor = 'Top, Right'
$bottom.Controls.Add($btnClose)

# ---- tabela ----------------------------------------------------------------

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'
# Edytowalna jest wylacznie kolumna z polem wyboru - pozostale kolumny i
# wiersze bez zmiany nazwy dostaja ReadOnly przy kazdym wypelnieniu tabeli.
$grid.ReadOnly = $false
$grid.AllowUserToAddRows = $false
$grid.AllowUserToDeleteRows = $false
$grid.SelectionMode = 'FullRowSelect'
$grid.MultiSelect = $true
$grid.RowHeadersVisible = $false
$grid.AutoSizeColumnsMode = 'Fill'
$grid.AlternatingRowsDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(248, 248, 248)
$form.Controls.Add($grid)
$grid.BringToFront()

# Nazwy kolumn sa stale i angielskie, bo kod siega po nich po nazwie. Dla
# uzytkownika liczy sie HeaderText, i to jego tlumaczymy - dzieki temu zmiana
# jezyka nie moze zepsuc zadnego odwolania do komorki.
function Get-ColHeaders {
    return [ordered]@{
        'Pick'    = T 'gui.col.pick'
        'State'   = T 'gui.col.state'
        'OldName' = T 'col.oldName'
        'NewName' = T 'col.newName'
        'Zone'    = T 'col.zone'
        'Utc'     = 'UTC'
        'Place'   = T 'col.place'
        'Source'  = T 'col.source'
        'Notes'   = T 'gui.col.notes'
    }
}

# ================================================================= funkcje

# ---- co skanujemy ----------------------------------------------------------

# Ustawia wejscie na podana liste. Jedna pozycja trafia do pola tekstowego
# doslownie, kilka - jako podsumowanie, bo lista plikow sie tam nie zmiesci.
function Set-InputPaths([string[]]$paths) {
    $script:inputPaths = @($paths | Where-Object { $_ })
    $script:settingPath = $true
    try {
        if ($script:inputPaths.Count -eq 1) {
            $txtPath.Text = $script:inputPaths[0]
        } elseif ($script:inputPaths.Count -gt 1) {
            $dirs = @($script:inputPaths | Where-Object { Test-Path -LiteralPath $_ -PathType Container })
            $where = [System.IO.Path]::GetDirectoryName($script:inputPaths[0])
            $key = if ($dirs.Count -eq 0) { 'gui.path.files' } else { 'gui.path.items' }
            $txtPath.Text = T $key $script:inputPaths.Count $where
        }
    } finally {
        $script:settingPath = $false
    }
}

function Get-InputPaths {
    if ($script:inputPaths.Count -gt 0) { return $script:inputPaths }
    if ($txtPath.Text) { return @($txtPath.Text) }
    return @()
}

# ---- zaznaczanie plikow ----------------------------------------------------

function Get-RowOldPath($row) {
    $folder = [string]$row.Cells['Folder'].Value
    $name = [string]$row.Cells['OldName'].Value
    if (-not $folder -or -not $name) { return $null }
    return [System.IO.Path]::Combine($folder, $name)
}

function Set-RowChoice($row, [bool]$value) {
    $path = Get-RowOldPath $row
    if (-not $path) { return }
    if ([bool]$row.Cells['Pick'].Value -ne $value) { $row.Cells['Pick'].Value = $value }
    if ($value) { [void]$script:chosen.Add($path) } else { [void]$script:chosen.Remove($path) }
}

# Zaznaczenie przenosi sie na cala grupe plikow, bo pliki o wspolnej nazwie
# bazowej (IMG_1.jpg + IMG_1.dng) musza dostac te sama nowa nazwe - nie da sie
# zmienic nazwy tylko czesci z nich. Grupe wyznacza silnik i podaje ja w wyniku,
# wiec okno niczego tu nie zgaduje.
function Set-RowsChoice($rows, [bool]$value) {
    if ($script:syncingChecks) { return }     # to my sami ustawiamy pola wyboru
    $script:syncingChecks = $true
    try {
        $groups = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($r in $rows) {
            if ($r.Cells['Pick'].ReadOnly) { continue }
            Set-RowChoice $r $value
            $g = [string]$r.Cells['Group'].Value
            if ($g) { [void]$groups.Add($g) }
        }
        if ($groups.Count -gt 0) {
            foreach ($r in $grid.Rows) {
                if ($r.Cells['Pick'].ReadOnly) { continue }
                if ($groups.Contains([string]$r.Cells['Group'].Value)) { Set-RowChoice $r $value }
            }
        }
    } finally {
        $script:syncingChecks = $false
    }
    Update-ChoiceState
}

function Set-AllChoices([bool]$value) {
    Set-RowsChoice $grid.Rows $value
}

function Get-SelectableCount {
    if ($null -eq $script:lastResult) { return 0 }
    if ($script:lastResult.Phase -ne 'Preview') { return 0 }
    return $script:lastResult.Actions.Count
}

# Stan obu przyciskow zalezy tylko od liczby zaznaczonych plikow, wiec liczymy
# go w jednym miejscu i wolamy po kazdej zmianie zaznaczenia.
function Update-ChoiceState {
    $total = Get-SelectableCount
    $n = $script:chosen.Count
    $btnSelectAll.Enabled = ($total -gt 0) -and ($null -eq $script:job)
    if ($total -gt 0 -and $n -ge $total) { $btnSelectAll.Text = T 'gui.selectNone' }
    else { $btnSelectAll.Text = T 'gui.selectAll' }

    $btnCommit.Enabled = ($n -gt 0) -and ($total -gt 0) -and ($null -eq $script:job)
    if ($n -gt 0) { $btnCommit.Text = T 'gui.commitN' $n } else { $btnCommit.Text = T 'gui.commit' }
}

# Pasek stanu w spoczynku: podsumowanie ostatniego podgladu, a gdy go nie ma -
# zaproszenie z wersja danych stref. Potrzebne po zmianie jezyka, bo pasek
# trzyma gotowy tekst, ktorego nie da sie przetlumaczyc wstecz.
function Set-IdleStatus {
    if ($null -ne $script:lastResult -and $script:lastResult.Phase -eq 'Preview') {
        $r = $script:lastResult
        $lblStatus.Text = T 'gui.status.summary' `
            $r.Actions.Count $r.Unchanged.Count $r.Problems.Count `
            $r.CountGps $r.CountExif $r.CountLocal $r.TzVersion
    } elseif ($null -ne $script:tzInfo) {
        $lblStatus.Text = T 'gui.status.ready' $script:tzInfo.Version $script:tzInfo.Count
    } else {
        $lblStatus.Text = T 'gui.status.start'
    }
}

# Przestawia wszystkie napisy na aktualny jezyk. Kontrolki powstaja raz, wiec
# zmiana jezyka to przepisanie ich tekstow, a nie zbudowanie okna od nowa:
# ustawienia, zaznaczenie i wynik podgladu zostaja na miejscu.
function Update-UiTexts {
    $script:relabeling = $true
    try {
        $form.Text = T 'gui.title' $toolVersion

        $lblFolder.Text = T 'gui.folder'
        $lblFormat.Text = T 'gui.format'
        $lblZone.Text = T 'gui.zoneLabel'
        $lblPrefix.Text = T 'gui.prefix'
        $lblSuffix.Text = T 'gui.suffix'
        $lblLang.Text = T 'gui.language'
        $lblHint.Text = T 'gui.hint'
        $btnBrowse.Text = T 'gui.browse'
        $chkRecurse.Text = T 'gui.recurse'
        $chkVideo.Text = T 'gui.video'
        $chkOnlyChanged.Text = T 'gui.onlyChanged'
        $btnUndo.Text = T 'gui.undo'
        $btnClose.Text = T 'gui.close'
        $btnPreview.Text = T 'gui.preview'

        # Gotowe formaty: etykiety sie zmieniaja, wybor i wpisany format nie.
        $index = $cmbPreset.SelectedIndex
        $format = $txtFormat.Text
        $script:presets = Get-Presets
        $cmbPreset.Items.Clear()
        foreach ($p in $script:presets) { [void]$cmbPreset.Items.Add($p.Label) }
        $cmbPreset.SelectedIndex = $index
        $txtFormat.Text = $format

        # W liscie stref tlumaczy sie tylko pozycja zastepcza; nazwy IANA nie.
        $wasAuto = ($cmbZone.Text -eq $script:zoneAuto)
        $script:zoneAuto = T 'gui.zoneAuto'
        $cmbZone.Items[0] = $script:zoneAuto
        if ($wasAuto) { $cmbZone.SelectedIndex = 0 }

        $script:stChange = T 'gui.state.change'
        $script:stSame = T 'gui.state.same'
        $script:stSkip = T 'gui.state.skip'
    } finally {
        $script:relabeling = $false
    }

    Update-ChoiceState
    # Tabela trzyma gotowe teksty w komorkach, wiec rysujemy ja od nowa
    # z zapamietanego wyniku - bez ponownego czytania EXIF-u z dysku.
    if ($null -ne $script:lastResult) { Show-Result $script:lastResult }
    Set-IdleStatus
}

function Set-Busy([bool]$busy, [string]$status) {
    $btnUndo.Enabled = -not $busy
    $btnBrowse.Enabled = -not $busy
    $cmbLang.Enabled = -not $busy
    if ($busy) { $btnCommit.Enabled = $false; $btnSelectAll.Enabled = $false }

    if ($busy) {
        # Podglad tylko czyta pliki, wiec przerwanie go jest bezpieczne i przycisk
        # zamienia sie w "Przerwij". Zmiany nazw i cofania NIE dajemy przerywac:
        # log do cofniecia zapisuje sie po zakonczeniu petli, wiec przerwanie w
        # polowie zostawiloby przemianowane pliki bez sciezki powrotu.
        if ($script:jobKind -eq 'Preview') {
            $btnPreview.Text = T 'gui.stop'
            $btnPreview.Enabled = $true
        } else {
            # Wyszarzony napis "Przerwij" sugerowalby, ze przerwanie bylo mozliwe.
            $btnPreview.Text = T 'gui.preview'
            $btnPreview.Enabled = $false
        }
    } else {
        $btnPreview.Text = T 'gui.preview'
        $btnPreview.Enabled = $true
    }

    $progress.Style = if ($busy) { 'Marquee' } else { 'Continuous' }
    if (-not $busy) { $progress.Value = 0 }
    if ($status) { $lblStatus.Text = $status }
}

function Stop-Engine {
    if ($null -eq $script:job) { return }
    $timer.Stop()
    $script:jobHandle = $null          # timer sprawdza to zanim siegnie po job
    try { $script:job.Stop() } catch { }
    try { $script:job.Dispose() } catch { }
    $script:job = $null
    Set-Busy $false (T 'gui.status.aborted')
}

# Uruchamia podglad. $silent = wywolane automatycznie (po wybraniu folderu),
# wiec bez okienek z bledami - komunikat idzie w pasek stanu.
function Start-Preview([bool]$silent) {
    if ($null -ne $script:job) {
        $lblStatus.Text = T 'gui.busy'
        return
    }
    $paths = @(Get-InputPaths)
    if ($paths.Count -eq 0) {
        if (-not $silent) {
            [void][System.Windows.Forms.MessageBox]::Show((T 'gui.pickFolder'), (T 'gui.ttl.noFolder'), 'OK', 'Information')
        }
        return
    }
    $missing = @($paths | Where-Object { -not (Test-Path -LiteralPath $_) })
    if ($missing.Count -gt 0) {
        $msg = T 'warn.noSuchPath' $missing[0]
        if ($silent) { $lblStatus.Text = $msg }
        else { [void][System.Windows.Forms.MessageBox]::Show($msg, (T 'gui.ttl.noFolder'), 'OK', 'Warning') }
        return
    }
    $grid.DataSource = $null
    $script:lastResult = $null
    # Zaznaczenie dotyczy konkretnej listy plikow, wiec nowy skan zaczyna od zera.
    $script:chosen.Clear()
    Update-ChoiceState
    $script:jobKind = 'Preview'
    Set-Busy $true (T 'gui.status.exif')
    Start-Engine 'Preview' (Get-EngineParameters $false)
}

function Get-SelectedFormat {
    return $txtFormat.Text
}

function Get-EngineParameters([bool]$commit) {
    $p = @{
        Path     = @(Get-InputPaths)
        Format   = Get-SelectedFormat
        PassThru = $true
        # Uwagi i powody pominiecia przychodza z silnika gotowym tekstem,
        # wiec musi on mowic tym samym jezykiem, co okno.
        Language = $script:uiLang
    }
    if ($chkRecurse.Checked) { $p['Recurse'] = $true }
    if ($chkVideo.Checked) { $p['IncludeVideo'] = $true }
    if ($txtPrefix.Text) { $p['Prefix'] = $txtPrefix.Text }
    if ($txtSuffix.Text) { $p['Suffix'] = $txtSuffix.Text }
    $z = $cmbZone.Text
    if ($z -and $z -ne $script:zoneAuto) { $p['ReferenceZone'] = $z }
    if ($commit) {
        $p['Commit'] = $true
        # Skanujemy caly zbior, a zawezamy dopiero zmiane nazw - dzieki temu plik
        # dostaje dokladnie te nazwe, ktora pokazal podglad. Przy zawezeniu -Path
        # kolizje rozstrzygnelyby sie w mniejszym zbiorze i nazwa mogla by wyjsc inna.
        $only = New-Object string[] $script:chosen.Count
        $script:chosen.CopyTo($only)
        $p['Only'] = $only
    }
    return $p
}

function Start-Engine([string]$kind, $parameters) {
    $script:jobKind = $kind
    $script:job = [powershell]::Create()
    [void]$script:job.AddCommand($engine)
    [void]$script:job.AddParameters($parameters)
    $script:jobHandle = $script:job.BeginInvoke()
    $timer.Start()
}

# Sciezka pliku z wiersza tabeli. Kolejnosc prob ma znaczenie: w podgladzie
# plik lezy jeszcze pod stara nazwa, a po zatwierdzeniu - juz pod nowa.
function Get-RowFilePath($row) {
    $folder = [string]$row.Cells['Folder'].Value
    if (-not $folder) { return $null }
    foreach ($col in @('OldName', 'NewName')) {
        $name = [string]$row.Cells[$col].Value
        if (-not $name) { continue }
        $candidate = Join-Path $folder $name
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Add-ResultRow($table, [string]$state, [string]$oldPath, [string]$newName, $a, [string]$note) {
    $row = $table.NewRow()
    $row['Pick'] = $script:chosen.Contains($oldPath)
    $row['Group'] = if ($a -and $a.Group) { $a.Group } else { '' }
    $row['State'] = $state
    $row['OldName'] = Split-Path -Leaf $oldPath
    $row['NewName'] = $newName
    $row['Zone'] = if ($a -and $a.Zone) { $a.Zone } else { '-' }
    $row['Utc'] = if ($a) { $a.Offset } else { '-' }
    $row['Place'] = if ($a -and $a.Location) { $a.Location } else { '-' }
    $row['Source'] = if ($a) { $a.Source } else { '-' }
    $row['Notes'] = $note
    $row['Folder'] = Split-Path -Parent $oldPath
    $table.Rows.Add($row)
}

function Show-Result($result) {
    $table = New-Object System.Data.DataTable
    [void]$table.Columns.Add('Pick', [bool])
    foreach ($c in @('State', 'OldName', 'NewName', 'Zone', 'Utc', 'Place', 'Source', 'Notes', 'Folder', 'Group')) {
        [void]$table.Columns.Add($c, [string])
    }

    foreach ($a in $result.Actions) {
        $note = if ($a.Note) { $a.Note } else { '' }
        Add-ResultRow $table $script:stChange $a.Old (Split-Path -Leaf $a.New) $a $note
    }

    # Pliki o poprawnej nazwie pokazujemy tez - inaczej gotowy folder daje pusta
    # tabele, co wyglada jak awaria zamiast potwierdzenia, ze wszystko sie zgadza.
    if (-not $chkOnlyChanged.Checked) {
        foreach ($a in $result.Unchanged) {
            $note = if ($a.Note) { $a.Note } else { '' }
            Add-ResultRow $table $script:stSame $a.Old (Split-Path -Leaf $a.New) $a $note
        }
        foreach ($p in $result.Problems) {
            $row = $table.NewRow()
            $row['Pick'] = $false
            $row['Group'] = ''
            $row['State'] = $script:stSkip
            $row['OldName'] = $p.File
            $row['NewName'] = ''
            $row['Zone'] = '-'
            $row['Utc'] = '-'
            $row['Place'] = '-'
            $row['Source'] = '-'
            $row['Notes'] = $p.Reason
            $row['Folder'] = $p.Folder
            $table.Rows.Add($row)
        }
    }

    $grid.DataSource = $table
    $headers = Get-ColHeaders
    foreach ($name in $headers.Keys) { $grid.Columns[$name].HeaderText = $headers[$name] }
    $grid.Columns['Folder'].Visible = $false
    $grid.Columns['Group'].Visible = $false
    $grid.Columns['Place'].Visible = [bool]$cmbZone.Text -and $cmbZone.Text -ne $script:zoneAuto
    $grid.Columns['Pick'].FillWeight = 6
    $grid.Columns['Pick'].ToolTipText = T 'gui.tip.pick'
    $grid.Columns['State'].FillWeight = 9
    $grid.Columns['OldName'].FillWeight = 21
    $grid.Columns['NewName'].FillWeight = 27
    $grid.Columns['Zone'].FillWeight = 13
    $grid.Columns['Utc'].FillWeight = 7
    $grid.Columns['Source'].FillWeight = 14
    $grid.Columns['Notes'].FillWeight = 20

    # Zaznaczac mozna tylko to, co faktycznie da sie teraz przemianowac. Po
    # zatwierdzeniu tabela pokazuje juz wykonane zmiany, wiec pola wyboru gasna
    # do czasu ponownego podgladu.
    foreach ($c in $grid.Columns) { $c.ReadOnly = ($c.Name -ne 'Pick') }
    $selectable = ($result.Phase -eq 'Preview')

    # Kolor jest tylko dodatkiem - stan niesie kolumna tekstowa, wiec dziala tez
    # przy daltonizmie i daje sie sortowac klikniecim naglowka.
    $okColor = [System.Drawing.Color]::FromArgb(233, 246, 233)
    $skipColor = [System.Drawing.Color]::FromArgb(255, 246, 214)
    foreach ($r in $grid.Rows) {
        $state = [string]$r.Cells['State'].Value
        if ($state -eq $script:stSame) { $r.DefaultCellStyle.BackColor = $okColor }
        elseif ($state -eq $script:stSkip) { $r.DefaultCellStyle.BackColor = $skipColor }
        if (-not ($selectable -and $state -eq $script:stChange)) {
            $r.Cells['Pick'].ReadOnly = $true
        }
    }
    Update-ChoiceState
}

function Complete-Job {
    $timer.Stop()
    $result = $null
    $errText = ''
    try {
        $out = $script:job.EndInvoke($script:jobHandle)
        foreach ($o in $out) { if ($o -and $o.PSObject.Properties['Phase']) { $result = $o } }
        if ($script:job.Streams.Error.Count -gt 0) {
            $errText = ($script:job.Streams.Error | ForEach-Object { $_.ToString() }) -join "`r`n"
        }
    } catch {
        $errText = $_.Exception.Message
    } finally {
        $script:job.Dispose()
        $script:job = $null
        $script:jobHandle = $null
    }

    Set-Busy $false ''

    if ($errText -and -not $result) {
        $lblStatus.Text = T 'gui.status.error'
        [void][System.Windows.Forms.MessageBox]::Show($errText, (T 'gui.ttl.error'), 'OK', 'Error')
        return
    }

    if ($script:jobKind -eq 'Undo') {
        $lblStatus.Text = T 'gui.status.undoDone'
        $grid.DataSource = $null
        $script:lastResult = $null
        $script:chosen.Clear()
        Update-ChoiceState
        if ($errText) { [void][System.Windows.Forms.MessageBox]::Show($errText, (T 'gui.ttl.undoWarn'), 'OK', 'Warning') }
        return
    }

    if (-not $result) {
        $lblStatus.Text = T 'gui.status.noResult'
        return
    }

    $script:lastResult = $result
    # Po zmianie nazw zaznaczenie wskazuje juz nieistniejace sciezki.
    if ($result.Phase -eq 'Commit') { $script:chosen.Clear() }
    Show-Result $result

    if ($result.Phase -eq 'Commit') {
        $btnCommit.Enabled = $false
        $msg = T 'rep.renamed' $result.Renamed $result.Errors
        if ($result.LogPath) {
            $msg += "`r`n" + (T 'rep.undoLog' $result.LogPath)
        }
        $lblStatus.Text = $msg -replace "`r`n", '   '
        [void][System.Windows.Forms.MessageBox]::Show($msg, (T 'gui.ttl.done'), 'OK', 'Information')
    } else {
        Update-ChoiceState
        $lblStatus.Text = T 'gui.status.summary' `
            $result.Actions.Count $result.Unchanged.Count $result.Problems.Count `
            $result.CountGps $result.CountExif $result.CountLocal $result.TzVersion
    }
}

# =================================================================== timer

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 200
$timer.Add_Tick({
        if ($null -eq $script:jobHandle) { $timer.Stop(); return }
        # Pasek postepu karmimy strumieniem Progress z uruchomionego skryptu.
        $prog = $script:job.Streams.Progress
        if ($prog.Count -gt 0) {
            $last = $prog[$prog.Count - 1]
            if ($last.PercentComplete -ge 0) {
                $progress.Style = 'Continuous'
                $progress.Value = [Math]::Min(100, [Math]::Max(0, $last.PercentComplete))
                $lblStatus.Text = "$($last.Activity): $($last.StatusDescription)"
            }
        }
        if ($script:jobHandle.IsCompleted) { Complete-Job }
    })

# =================================================================== zdarzenia

$cmbPreset.Add_SelectedIndexChanged({
        # Przy zmianie jezyka przebudowujemy te liste, a to takze wyzwala
        # zdarzenie - wtedy nie wolno ruszac wpisanego formatu.
        if ($script:relabeling -or $cmbPreset.SelectedIndex -lt 0) { return }
        $p = $script:presets[$cmbPreset.SelectedIndex]
        if ($null -eq $p.Format) {
            $txtFormat.ReadOnly = $false
            $txtFormat.BackColor = [System.Drawing.Color]::White
            $txtFormat.Focus()
        } else {
            $txtFormat.Text = $p.Format
            $txtFormat.ReadOnly = $true
            $txtFormat.BackColor = [System.Drawing.SystemColors]::Control
        }
    })

$cmbLang.Add_SelectedIndexChanged({
        if ($script:relabeling -or $cmbLang.SelectedIndex -lt 0) { return }
        $code = $script:langCodes[$cmbLang.SelectedIndex]
        if ($code -eq $script:uiLang) { return }

        $script:uiLang = Set-PhotoRenameLanguage $code
        $saved = Set-PhotoRenameSetting 'language' $script:uiLang
        Update-UiTexts

        if (-not $saved) {
            # Folder tylko do odczytu albo brak prawa zapisu. Jezyk dziala do
            # konca sesji, ale uczciwiej powiedziec, ze nie zostanie zapamietany,
            # niz udawac, ze wszystko sie udalo.
            $lblStatus.Text = T 'gui.status.cfgFailed'
            return
        }

        # Uwagi i zrodla w tabeli przychodza gotowym tekstem z silnika, wiec zeby
        # cala tabela byla w jednym jezyku, trzeba ja przeliczyc. Tylko wtedy,
        # gdy jest co przeliczac i nic innego nie trwa.
        if ($null -eq $script:job -and $null -ne $script:lastResult -and
            $script:lastResult.Phase -eq 'Preview' -and (Get-InputPaths).Count -gt 0) {
            Start-Preview $true
        }
    })

$btnBrowse.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = T 'gui.dlg.pickFolder'
        if ($txtPath.Text -and (Test-Path -LiteralPath $txtPath.Text)) { $dlg.SelectedPath = $txtPath.Text }
        if ($dlg.ShowDialog() -eq 'OK') {
            Set-InputPaths @($dlg.SelectedPath)
            Start-Preview $true          # wskazanie folderu to juz prosba o podglad
        }
    })

# Wpisanie sciezki recznie kasuje liste plikow z przeciagniecia - od tej chwili
# prawda jest to, co widac w polu.
$txtPath.Add_TextChanged({
        if (-not $script:settingPath) { $script:inputPaths = @() }
    })

$dragEnter = {
    param($sender, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) { $e.Effect = 'Copy' }
}
$dragDrop = {
    param($sender, $e)
    $items = @($e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop))
    if ($items.Count -eq 0) { return }
    # Upuszczone pliki trafiaja na liste dokladnie takie, jakie sa. Wczytywanie
    # calego folderu, gdy ktos wskazal trzy zdjecia, dawalo tabele na tysiac
    # wierszy zamiast trzech.
    Set-InputPaths $items
    Start-Preview $true
}
$form.Add_DragEnter($dragEnter)
$form.Add_DragDrop($dragDrop)
$txtPath.Add_DragEnter($dragEnter)
$txtPath.Add_DragDrop($dragDrop)

$btnPreview.Add_Click({
        if ($null -ne $script:job) { Stop-Engine } else { Start-Preview $false }
    })

$btnSelectAll.Add_Click({
        $total = Get-SelectableCount
        Set-AllChoices ($script:chosen.Count -lt $total)
    })

# DataGridView zatwierdza zmiane pola wyboru dopiero przy wyjsciu z komorki,
# wiec bez tego pierwsze klikniecie nie dawaloby zdarzenia CellValueChanged.
$grid.Add_CurrentCellDirtyStateChanged({
        if ($grid.IsCurrentCellDirty) {
            $grid.CommitEdit([System.Windows.Forms.DataGridViewDataErrorContexts]::Commit)
        }
    })

$grid.Add_CellValueChanged({
        param($sender, $e)
        if ($e.RowIndex -lt 0 -or $e.ColumnIndex -lt 0) { return }
        if ($grid.Columns[$e.ColumnIndex].Name -ne 'Pick') { return }
        $row = $grid.Rows[$e.RowIndex]
        Set-RowsChoice @($row) ([bool]$row.Cells['Pick'].Value)
    })

# Spacja na wielu zaznaczonych wierszach przelacza je wszystkie naraz -
# przy wybieraniu kilkudziesieciu plikow klikanie po jednym jest meczace.
# Pojedynczy wiersz obsluguje sam DataGridView.
$grid.Add_KeyDown({
        param($sender, $e)
        if ($e.KeyCode -ne [System.Windows.Forms.Keys]::Space) { return }
        if ($grid.SelectedRows.Count -lt 2 -or $null -eq $grid.CurrentRow) { return }
        $value = -not [bool]$grid.CurrentRow.Cells['Pick'].Value
        Set-RowsChoice $grid.SelectedRows $value
        $e.Handled = $true
    })

$btnCommit.Add_Click({
        if ($null -eq $script:lastResult) { return }
        $n = $script:chosen.Count
        if ($n -eq 0) { return }
        $answer = [System.Windows.Forms.MessageBox]::Show(
            (T 'gui.ask.commit' $n), (T 'gui.ttl.confirm'), 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        $script:jobKind = 'Commit'      # Set-Busy to czyta, zeby nie dac przerwac
        Set-Busy $true (T 'gui.status.renaming')
        Start-Engine 'Commit' (Get-EngineParameters $true)
    })

$btnUndo.Add_Click({
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = T 'gui.dlg.pickLog'
        $dlg.Filter = T 'gui.dlg.logFilter'
        # Nowe logi sa w logs\, starsze moga jeszcze lezec obok skryptu.
        $logDirs = @((Join-Path $scriptDir 'logs'), $scriptDir) | Where-Object { Test-Path -LiteralPath $_ }
        $logs = @(foreach ($d in $logDirs) {
                Get-ChildItem -LiteralPath $d -Filter 'rename-log-*.csv' -ErrorAction SilentlyContinue
            })
        $newest = @($logs | Sort-Object LastWriteTime -Descending | Select-Object -First 1)
        if ($newest.Count -gt 0) {
            $dlg.InitialDirectory = $newest[0].DirectoryName
            $dlg.FileName = $newest[0].Name
        } else {
            $dlg.InitialDirectory = $logDirs[0]
        }
        if ($dlg.ShowDialog() -ne 'OK') { return }
        $script:jobKind = 'Undo'        # jak wyzej - cofania nie przerywamy
        Set-Busy $true (T 'gui.status.undoing')
        Start-Engine 'Undo' @{ Undo = $dlg.FileName; Language = $script:uiLang }
    })

$grid.Add_CellDoubleClick({
        param($sender, $e)
        if ($e.RowIndex -lt 0) { return }          # dwuklik w naglowek
        $path = Get-RowFilePath $grid.Rows[$e.RowIndex]
        if (-not $path) {
            [void][System.Windows.Forms.MessageBox]::Show(
                (T 'gui.msg.fileGone'), (T 'gui.ttl.fileGone'), 'OK', 'Information')
            return
        }
        try {
            Start-Process -FilePath $path
        } catch {
            [void][System.Windows.Forms.MessageBox]::Show(
                (T 'gui.msg.openFailed' $path $_.Exception.Message),
                (T 'gui.ttl.openFailed'), 'OK', 'Warning')
        }
    })

$chkOnlyChanged.Add_CheckedChanged({
        # Filtr widoku - przerysowujemy z zapamietanego wyniku, bez ponownego
        # czytania EXIF-u z dysku.
        if ($null -ne $script:lastResult) { Show-Result $script:lastResult }
    })

$btnClose.Add_Click({ $form.Close() })

$form.Add_FormClosing({
        param($sender, $e)
        if ($null -ne $script:job) {
            $answer = [System.Windows.Forms.MessageBox]::Show(
                (T 'gui.ask.close'), (T 'gui.ttl.running'), 'YesNo', 'Warning')
            if ($answer -ne 'Yes') { $e.Cancel = $true; return }
            try { $script:job.Stop(); $script:job.Dispose() } catch { }
        }
        $timer.Stop()
    })

# ============================================ wczytanie listy stref na start

[void]$cmbZone.Items.Add($script:zoneAuto)
$cmbZone.SelectedIndex = 0
try {
    $csPath = Join-Path $scriptDir 'PhotoTime.cs'
    $dllPath = Join-Path $scriptDir 'PhotoTime.dll'
    if (-not ('PhotoTime.TzDb' -as [type])) {
        if (Test-Path -LiteralPath $dllPath) { Add-Type -Path $dllPath } else { Add-Type -Path $csPath }
    }
    $dataFile = Join-Path $scriptDir 'tzdata.bin'
    $tz = [PhotoTime.TzDb]::Load($dataFile)
    foreach ($z in ($tz.ZoneNames | Sort-Object)) { [void]$cmbZone.Items.Add($z) }
    # Zapamietane, zeby pasek stanu dalo sie odtworzyc po zmianie jezyka.
    $script:tzInfo = @{ Version = $tz.TzVersion; Count = $tz.ZoneNames.Count }
    Set-IdleStatus
} catch {
    $lblStatus.Text = T 'gui.status.zonesFailed' $_.Exception.Message
}

# Folder albo pliki podane przy uruchomieniu (np. przeciagniete na
# PhotoRename-GUI.cmd) skanujemy sami - dopiero po pokazaniu okna, zeby pasek
# postepu byl widoczny.
if ($Path) { Set-InputPaths $Path }
$form.Add_Shown({
        if ($txtPath.Text) { Start-Preview $true }
    })

[void]$form.ShowDialog()
$form.Dispose()
