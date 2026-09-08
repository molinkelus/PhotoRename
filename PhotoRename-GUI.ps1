<#
.SYNOPSIS
    Okno do Rename-Photos.ps1.

.DESCRIPTION
    Cala logika - czytanie EXIF-u, strefy czasowe, planowanie nazw, zmiana nazw,
    cofanie - siedzi w Rename-Photos.ps1. To okno tylko zbiera parametry,
    uruchamia ten skrypt z -PassThru w osobnym runspace (zeby sie nie zawieszalo)
    i pokazuje zwrocone obiekty. Zadna decyzja o nazwie nie jest tu podejmowana,
    wiec nie ma dwoch kopii logiki, ktore moglyby sie rozjechac.

    Wymaga trybu STA. Uruchamiaj przez PhotoRename-GUI.cmd albo:
        powershell.exe -STA -ExecutionPolicy Bypass -File .\PhotoRename-GUI.ps1
#>
[CmdletBinding()]
param(
    [string]$Path
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$engine = Join-Path $scriptDir 'Rename-Photos.ps1'
if (-not (Test-Path -LiteralPath $engine)) {
    throw "Brak Rename-Photos.ps1 obok tego pliku ($scriptDir)."
}

if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    Write-Warning 'PowerShell nie jest w trybie STA - okno moze dzialac niestabilnie.'
    Write-Warning 'Uruchom przez PhotoRename-GUI.cmd albo dodaj -STA do powershell.exe.'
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

$presets = @(
    [pscustomobject]@{ Label = 'UTC + czas lokalny + model  (domyslny)'; Format = '%u-yyyyMMdd_HHmmss-%m' }
    [pscustomobject]@{ Label = 'UTC + czas lokalny'; Format = '%u-yyyyMMdd_HHmmss' }
    [pscustomobject]@{ Label = 'UTC + czas lokalny + offset + model'; Format = '%u-yyyyMMdd_HHmmss(%z)-%m' }
    [pscustomobject]@{ Label = 'UTC + czas lokalny + strefa'; Format = '%u-yyyyMMdd_HHmmss-%Z' }
    [pscustomobject]@{ Label = 'Krotki: czas lokalny + model'; Format = 'yyyyMMdd_HHmmss-%m' }
    [pscustomobject]@{ Label = 'Krotki: tylko czas lokalny'; Format = 'yyyyMMdd_HHmmss' }
    [pscustomobject]@{ Label = 'Wlasny...'; Format = $null }
)

# ==================================================================== okno

$toolVersion = 'nieznana'
$versionFile = Join-Path $scriptDir 'VERSION'
if (Test-Path -LiteralPath $versionFile) {
    $toolVersion = ([string](Get-Content -LiteralPath $versionFile -TotalCount 1)).Trim()
}

$form = New-Object System.Windows.Forms.Form
$form.Text = ('PhotoRename {0} - zmiana nazw zdjec wedlug czasu lokalnego miejsca' -f $toolVersion)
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

$top.Controls.Add((New-Label 'Folder:' 10 12 60))

$txtPath = New-Object System.Windows.Forms.TextBox
$txtPath.Location = New-Object System.Drawing.Point(75, 12)
$txtPath.Size = New-Object System.Drawing.Size(720, 24)
$txtPath.Anchor = 'Top, Left, Right'
$txtPath.AllowDrop = $true
if ($Path) { $txtPath.Text = $Path }
$top.Controls.Add($txtPath)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = 'Wybierz...'
$btnBrowse.Location = New-Object System.Drawing.Point(805, 11)
$btnBrowse.Size = New-Object System.Drawing.Size(95, 26)
$btnBrowse.Anchor = 'Top, Right'
$top.Controls.Add($btnBrowse)

$chkRecurse = New-Object System.Windows.Forms.CheckBox
$chkRecurse.Text = 'Podfoldery'
$chkRecurse.Location = New-Object System.Drawing.Point(915, 13)
$chkRecurse.Size = New-Object System.Drawing.Size(95, 22)
$chkRecurse.Checked = $true
$chkRecurse.Anchor = 'Top, Right'
$top.Controls.Add($chkRecurse)

$chkVideo = New-Object System.Windows.Forms.CheckBox
$chkVideo.Text = 'Filmy'
$chkVideo.Location = New-Object System.Drawing.Point(1015, 13)
$chkVideo.Size = New-Object System.Drawing.Size(80, 22)
$chkVideo.Anchor = 'Top, Right'
$top.Controls.Add($chkVideo)

# ---- format ----------------------------------------------------------------

$top.Controls.Add((New-Label 'Format:' 10 44 60))

$cmbPreset = New-Object System.Windows.Forms.ComboBox
$cmbPreset.Location = New-Object System.Drawing.Point(75, 44)
$cmbPreset.Size = New-Object System.Drawing.Size(330, 24)
$cmbPreset.DropDownStyle = 'DropDownList'
foreach ($p in $presets) { [void]$cmbPreset.Items.Add($p.Label) }
$cmbPreset.SelectedIndex = 0
$top.Controls.Add($cmbPreset)

$txtFormat = New-Object System.Windows.Forms.TextBox
$txtFormat.Location = New-Object System.Drawing.Point(415, 44)
$txtFormat.Size = New-Object System.Drawing.Size(240, 24)
$txtFormat.Text = $presets[0].Format
$txtFormat.ReadOnly = $true
$txtFormat.BackColor = [System.Drawing.SystemColors]::Control
$top.Controls.Add($txtFormat)

$top.Controls.Add((New-Label 'Strefa nazwy:' 665 44 85))

$cmbZone = New-Object System.Windows.Forms.ComboBox
$cmbZone.Location = New-Object System.Drawing.Point(755, 44)
$cmbZone.Size = New-Object System.Drawing.Size(240, 24)
$cmbZone.DropDownStyle = 'DropDown'
$cmbZone.AutoCompleteMode = 'SuggestAppend'
$cmbZone.AutoCompleteSource = 'ListItems'
$cmbZone.Anchor = 'Top, Right'
$top.Controls.Add($cmbZone)

# ---- prefiks / sufiks ------------------------------------------------------

$top.Controls.Add((New-Label 'Prefiks:' 10 76 60))
$txtPrefix = New-Object System.Windows.Forms.TextBox
$txtPrefix.Location = New-Object System.Drawing.Point(75, 76)
$txtPrefix.Size = New-Object System.Drawing.Size(150, 24)
$top.Controls.Add($txtPrefix)

$top.Controls.Add((New-Label 'Sufiks:' 240 76 50))
$txtSuffix = New-Object System.Windows.Forms.TextBox
$txtSuffix.Location = New-Object System.Drawing.Point(292, 76)
$txtSuffix.Size = New-Object System.Drawing.Size(150, 24)
$top.Controls.Add($txtSuffix)

$lblHint = New-Object System.Windows.Forms.Label
$lblHint.Text = 'Folder mozna przeciagnac na okno. Dwuklik na wierszu otwiera zdjecie. Podglad nic nie zmienia na dysku.'
$lblHint.Location = New-Object System.Drawing.Point(460, 79)
$lblHint.Size = New-Object System.Drawing.Size(540, 20)
$lblHint.ForeColor = [System.Drawing.Color]::DimGray
$top.Controls.Add($lblHint)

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
$lblStatus.Text = 'Wskaz folder ze zdjeciami i kliknij Podglad.'
$lblStatus.Location = New-Object System.Drawing.Point(10, 30)
$lblStatus.Size = New-Object System.Drawing.Size(1145, 20)
$lblStatus.Anchor = 'Top, Left, Right'
$bottom.Controls.Add($lblStatus)

$btnPreview = New-Object System.Windows.Forms.Button
$btnPreview.Text = 'Podglad'
$btnPreview.Location = New-Object System.Drawing.Point(10, 56)
$btnPreview.Size = New-Object System.Drawing.Size(120, 30)
$bottom.Controls.Add($btnPreview)

$btnCommit = New-Object System.Windows.Forms.Button
$btnCommit.Text = 'Zmien nazwy'
$btnCommit.Location = New-Object System.Drawing.Point(140, 56)
$btnCommit.Size = New-Object System.Drawing.Size(130, 30)
$btnCommit.Enabled = $false
$bottom.Controls.Add($btnCommit)

$btnUndo = New-Object System.Windows.Forms.Button
$btnUndo.Text = 'Cofnij z logu...'
$btnUndo.Location = New-Object System.Drawing.Point(280, 56)
$btnUndo.Size = New-Object System.Drawing.Size(130, 30)
$bottom.Controls.Add($btnUndo)

# Filtr widoku, nie parametr skanowania - dlatego jest przy tabeli, a nie
# w panelu gornym. Przelaczenie nie uruchamia skanu od nowa.
$chkOnlyChanged = New-Object System.Windows.Forms.CheckBox
$chkOnlyChanged.Text = 'Pokaz tylko pliki do zmiany'
$chkOnlyChanged.Location = New-Object System.Drawing.Point(430, 62)
$chkOnlyChanged.Size = New-Object System.Drawing.Size(220, 22)
$bottom.Controls.Add($chkOnlyChanged)

$btnClose = New-Object System.Windows.Forms.Button
$btnClose.Text = 'Zamknij'
$btnClose.Location = New-Object System.Drawing.Point(1055, 56)
$btnClose.Size = New-Object System.Drawing.Size(100, 30)
$btnClose.Anchor = 'Top, Right'
$bottom.Controls.Add($btnClose)

# ---- tabela ----------------------------------------------------------------

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'
$grid.ReadOnly = $true
$grid.AllowUserToAddRows = $false
$grid.AllowUserToDeleteRows = $false
$grid.SelectionMode = 'FullRowSelect'
$grid.MultiSelect = $true
$grid.RowHeadersVisible = $false
$grid.AutoSizeColumnsMode = 'Fill'
$grid.AlternatingRowsDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(248, 248, 248)
$form.Controls.Add($grid)
$grid.BringToFront()

# ================================================================= funkcje

function Set-Busy([bool]$busy, [string]$status) {
    $btnUndo.Enabled = -not $busy
    $btnBrowse.Enabled = -not $busy
    if ($busy) { $btnCommit.Enabled = $false }

    if ($busy) {
        # Podglad tylko czyta pliki, wiec przerwanie go jest bezpieczne i przycisk
        # zamienia sie w "Przerwij". Zmiany nazw i cofania NIE dajemy przerywac:
        # log do cofniecia zapisuje sie po zakonczeniu petli, wiec przerwanie w
        # polowie zostawiloby przemianowane pliki bez sciezki powrotu.
        if ($script:jobKind -eq 'Preview') {
            $btnPreview.Text = 'Przerwij'
            $btnPreview.Enabled = $true
        } else {
            # Wyszarzony napis "Przerwij" sugerowalby, ze przerwanie bylo mozliwe.
            $btnPreview.Text = 'Podglad'
            $btnPreview.Enabled = $false
        }
    } else {
        $btnPreview.Text = 'Podglad'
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
    Set-Busy $false 'Przerwane. Kliknij Podglad, zeby zaczac od nowa.'
}

# Uruchamia podglad. $silent = wywolane automatycznie (po wybraniu folderu),
# wiec bez okienek z bledami - komunikat idzie w pasek stanu.
function Start-Preview([bool]$silent) {
    if ($null -ne $script:job) {
        $lblStatus.Text = 'Trwa jeszcze poprzednia operacja.'
        return
    }
    $path = $txtPath.Text
    if (-not $path) {
        if (-not $silent) {
            [void][System.Windows.Forms.MessageBox]::Show('Najpierw wskaz folder ze zdjeciami.', 'Brak folderu', 'OK', 'Information')
        }
        return
    }
    if (-not (Test-Path -LiteralPath $path)) {
        if ($silent) { $lblStatus.Text = "Nie ma takiej sciezki: $path" }
        else { [void][System.Windows.Forms.MessageBox]::Show("Nie ma takiej sciezki:`r`n$path", 'Brak folderu', 'OK', 'Warning') }
        return
    }
    $grid.DataSource = $null
    $script:lastResult = $null
    $script:jobKind = 'Preview'
    Set-Busy $true 'Czytam EXIF...'
    Start-Engine 'Preview' (Get-EngineParameters $false)
}

function Get-SelectedFormat {
    return $txtFormat.Text
}

function Get-EngineParameters([bool]$commit) {
    $p = @{
        Path     = $txtPath.Text
        Format   = Get-SelectedFormat
        PassThru = $true
    }
    if ($chkRecurse.Checked) { $p['Recurse'] = $true }
    if ($chkVideo.Checked) { $p['IncludeVideo'] = $true }
    if ($txtPrefix.Text) { $p['Prefix'] = $txtPrefix.Text }
    if ($txtSuffix.Text) { $p['Suffix'] = $txtSuffix.Text }
    $z = $cmbZone.Text
    if ($z -and $z -ne '(czas lokalny miejsca)') { $p['ReferenceZone'] = $z }
    if ($commit) { $p['Commit'] = $true }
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
    foreach ($col in @('Stara nazwa', 'Nowa nazwa')) {
        $name = [string]$row.Cells[$col].Value
        if (-not $name) { continue }
        $candidate = Join-Path $folder $name
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Add-ResultRow($table, [string]$stan, [string]$oldPath, [string]$newName, $a, [string]$note) {
    $row = $table.NewRow()
    $row['Stan'] = $stan
    $row['Stara nazwa'] = Split-Path -Leaf $oldPath
    $row['Nowa nazwa'] = $newName
    $row['Strefa nazwy'] = if ($a -and $a.Zone) { $a.Zone } else { '-' }
    $row['UTC'] = if ($a) { $a.Offset } else { '-' }
    $row['Miejsce'] = if ($a -and $a.Location) { $a.Location } else { '-' }
    $row['Zrodlo'] = if ($a) { $a.Source } else { '-' }
    $row['Uwagi'] = $note
    $row['Folder'] = Split-Path -Parent $oldPath
    $table.Rows.Add($row)
}

function Show-Result($result) {
    $table = New-Object System.Data.DataTable
    foreach ($c in @('Stan', 'Stara nazwa', 'Nowa nazwa', 'Strefa nazwy', 'UTC', 'Miejsce', 'Zrodlo', 'Uwagi', 'Folder')) {
        [void]$table.Columns.Add($c, [string])
    }

    foreach ($a in $result.Actions) {
        $note = if ($a.Note) { $a.Note } else { '' }
        Add-ResultRow $table 'do zmiany' $a.Old (Split-Path -Leaf $a.New) $a $note
    }

    # Pliki o poprawnej nazwie pokazujemy tez - inaczej gotowy folder daje pusta
    # tabele, co wyglada jak awaria zamiast potwierdzenia, ze wszystko sie zgadza.
    if (-not $chkOnlyChanged.Checked) {
        foreach ($a in $result.Unchanged) {
            $note = if ($a.Note) { $a.Note } else { '' }
            Add-ResultRow $table 'bez zmian' $a.Old (Split-Path -Leaf $a.New) $a $note
        }
        foreach ($p in $result.Problems) {
            $row = $table.NewRow()
            $row['Stan'] = 'pominiety'
            $row['Stara nazwa'] = $p.Plik
            $row['Nowa nazwa'] = ''
            $row['Strefa nazwy'] = '-'
            $row['UTC'] = '-'
            $row['Miejsce'] = '-'
            $row['Zrodlo'] = '-'
            $row['Uwagi'] = $p.Powod
            $row['Folder'] = $p.Folder
            $table.Rows.Add($row)
        }
    }

    $grid.DataSource = $table
    $grid.Columns['Folder'].Visible = $false
    $grid.Columns['Miejsce'].Visible = [bool]$cmbZone.Text -and $cmbZone.Text -ne '(czas lokalny miejsca)'
    $grid.Columns['Stan'].FillWeight = 9
    $grid.Columns['Stara nazwa'].FillWeight = 21
    $grid.Columns['Nowa nazwa'].FillWeight = 27
    $grid.Columns['Strefa nazwy'].FillWeight = 13
    $grid.Columns['UTC'].FillWeight = 7
    $grid.Columns['Zrodlo'].FillWeight = 14
    $grid.Columns['Uwagi'].FillWeight = 20

    # Kolor jest tylko dodatkiem - stan niesie kolumna tekstowa, wiec dziala tez
    # przy daltonizmie i daje sie sortowac klikniecim naglowka.
    $okColor = [System.Drawing.Color]::FromArgb(233, 246, 233)
    $skipColor = [System.Drawing.Color]::FromArgb(255, 246, 214)
    foreach ($r in $grid.Rows) {
        switch ([string]$r.Cells['Stan'].Value) {
            'bez zmian' { $r.DefaultCellStyle.BackColor = $okColor }
            'pominiety' { $r.DefaultCellStyle.BackColor = $skipColor }
        }
    }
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
        $lblStatus.Text = 'Blad - szczegoly w okienku.'
        [void][System.Windows.Forms.MessageBox]::Show($errText, 'Blad', 'OK', 'Error')
        return
    }

    if ($script:jobKind -eq 'Undo') {
        $lblStatus.Text = 'Cofniecie zakonczone. Kliknij Podglad, zeby zobaczyc aktualny stan folderu.'
        $grid.DataSource = $null
        $btnCommit.Enabled = $false
        if ($errText) { [void][System.Windows.Forms.MessageBox]::Show($errText, 'Ostrzezenia przy cofaniu', 'OK', 'Warning') }
        return
    }

    if (-not $result) {
        $lblStatus.Text = 'Skrypt nie zwrocil wyniku - sprawdz sciezke i format.'
        return
    }

    $script:lastResult = $result
    Show-Result $result

    if ($result.Phase -eq 'Commit') {
        $btnCommit.Enabled = $false
        $msg = "Zmieniono nazwy: $($result.Renamed)   Bledy: $($result.Errors)"
        if ($result.LogPath) {
            $msg += "`r`nLog do cofniecia: $($result.LogPath)"
        }
        $lblStatus.Text = $msg -replace "`r`n", '   '
        [void][System.Windows.Forms.MessageBox]::Show($msg, 'Gotowe', 'OK', 'Information')
    } else {
        $btnCommit.Enabled = ($result.Actions.Count -gt 0)
        $lblStatus.Text = ('Do zmiany: {0}   Nazwa poprawna od razu: {1}   Pominiete: {2}   |   strefa z GPS: {3}, offset z EXIF: {4}, bez korekty: {5}   |   tzdata {6}' -f `
                $result.Actions.Count, $result.Unchanged.Count, $result.Problems.Count,
            $result.CountGps, $result.CountExif, $result.CountLocal, $result.TzVersion)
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
        $p = $presets[$cmbPreset.SelectedIndex]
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

$btnBrowse.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Wskaz folder ze zdjeciami'
        if ($txtPath.Text -and (Test-Path -LiteralPath $txtPath.Text)) { $dlg.SelectedPath = $txtPath.Text }
        if ($dlg.ShowDialog() -eq 'OK') {
            $txtPath.Text = $dlg.SelectedPath
            Start-Preview $true          # wskazanie folderu to juz prosba o podglad
        }
    })

$dragEnter = {
    param($sender, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) { $e.Effect = 'Copy' }
}
$dragDrop = {
    param($sender, $e)
    $items = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
    if ($items -and $items.Count -gt 0) {
        $first = $items[0]
        if (Test-Path -LiteralPath $first -PathType Container) { $txtPath.Text = $first }
        else { $txtPath.Text = Split-Path -Parent $first }
        Start-Preview $true
    }
}
$form.Add_DragEnter($dragEnter)
$form.Add_DragDrop($dragDrop)
$txtPath.Add_DragEnter($dragEnter)
$txtPath.Add_DragDrop($dragDrop)

$btnPreview.Add_Click({
        if ($null -ne $script:job) { Stop-Engine } else { Start-Preview $false }
    })

$btnCommit.Add_Click({
        if ($null -eq $script:lastResult) { return }
        $n = $script:lastResult.Actions.Count
        $answer = [System.Windows.Forms.MessageBox]::Show(
            "Zmienic nazwy $n plikow?`r`n`r`nZapisze sie log, ktorym mozna to cofnac.",
            'Potwierdzenie', 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        $script:jobKind = 'Commit'      # Set-Busy to czyta, zeby nie dac przerwac
        Set-Busy $true 'Zmieniam nazwy...'
        Start-Engine 'Commit' (Get-EngineParameters $true)
    })

$btnUndo.Add_Click({
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = 'Wybierz log do cofniecia'
        $dlg.Filter = 'Logi zmiany nazw (rename-log-*.csv)|rename-log-*.csv|Wszystkie pliki CSV (*.csv)|*.csv'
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
        Set-Busy $true 'Cofam zmiane nazw...'
        Start-Engine 'Undo' @{ Undo = $dlg.FileName }
    })

$grid.Add_CellDoubleClick({
        param($sender, $e)
        if ($e.RowIndex -lt 0) { return }          # dwuklik w naglowek
        $path = Get-RowFilePath $grid.Rows[$e.RowIndex]
        if (-not $path) {
            [void][System.Windows.Forms.MessageBox]::Show(
                'Nie znalazlem tego pliku na dysku. Kliknij Podglad, zeby odswiezyc liste.',
                'Plik nieodnaleziony', 'OK', 'Information')
            return
        }
        try {
            Start-Process -FilePath $path
        } catch {
            [void][System.Windows.Forms.MessageBox]::Show(
                ("Nie udalo sie otworzyc pliku:`r`n{0}`r`n`r`n{1}" -f $path, $_.Exception.Message),
                'Blad otwierania', 'OK', 'Warning')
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
                'Trwa jeszcze operacja. Zamknac okno?', 'Operacja w toku', 'YesNo', 'Warning')
            if ($answer -ne 'Yes') { $e.Cancel = $true; return }
            try { $script:job.Stop(); $script:job.Dispose() } catch { }
        }
        $timer.Stop()
    })

# ============================================ wczytanie listy stref na start

[void]$cmbZone.Items.Add('(czas lokalny miejsca)')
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
    $lblStatus.Text = ('Wskaz folder ze zdjeciami i kliknij Podglad.   (tzdata {0}, {1} stref)' -f $tz.TzVersion, $tz.ZoneNames.Count)
} catch {
    $lblStatus.Text = 'Nie udalo sie wczytac listy stref: ' + $_.Exception.Message
}

# Folder podany przy uruchomieniu (np. przeciagniety na PhotoRename-GUI.cmd)
# skanujemy sami - dopiero po pokazaniu okna, zeby pasek postepu byl widoczny.
$form.Add_Shown({
        if ($txtPath.Text) { Start-Preview $true }
    })

[void]$form.ShowDialog()
$form.Dispose()
