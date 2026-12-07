# Config.ps1 -- ustawienia zapamietywane miedzy uruchomieniami.
#
# Dolaczany przez kropke, tak samo jak Strings.ps1.
#
# Plik lezy obok skryptow, a nie w profilu uzytkownika, bo narzedzie ma byc
# przenosne: skopiowanie folderu zabiera ze soba takze ustawienia. Gdy folder
# jest tylko do odczytu, zapis po prostu sie nie udaje - ustawienie dziala do
# konca sesji i nikt nie oglada bledu o czyms, o co nie prosil.
#
# Format jest celowo plaski i dopuszcza nieznane klucze: starsza wersja
# narzedzia nie wykasuje ustawienia, ktorego nie rozumie.

$PhotoRenameConfigPath = [System.IO.Path]::Combine($PSScriptRoot, 'PhotoRename.config.json')

<#
.SYNOPSIS
    Reads the settings file. Returns an empty table when it is missing, empty
    or damaged - a broken settings file must never stop the tool from running.
#>
function Get-PhotoRenameConfig {
    $table = @{}
    if (-not (Test-Path -LiteralPath $PhotoRenameConfigPath -PathType Leaf)) { return $table }
    try {
        $raw = Get-Content -LiteralPath $PhotoRenameConfigPath -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) { return $table }
        $obj = ConvertFrom-Json $raw
        foreach ($p in $obj.PSObject.Properties) { $table[$p.Name] = $p.Value }
    } catch {
        return @{}
    }
    return $table
}

<#
.SYNOPSIS
    Writes one setting, keeping everything else the file already holds.
    Returns $true when it was saved.
#>
function Set-PhotoRenameSetting([string]$name, $value) {
    $table = Get-PhotoRenameConfig
    $table[$name] = $value
    try {
        $json = $table | ConvertTo-Json -Depth 3
        # Bez BOM-u: plik ma byc czytelny takze dla narzedzi spoza Windowsa.
        $utf8 = New-Object System.Text.UTF8Encoding $false
        [System.IO.File]::WriteAllText($PhotoRenameConfigPath, $json, $utf8)
        return $true
    } catch {
        return $false
    }
}

<#
.SYNOPSIS
    Resolves the interface language: an explicit choice wins, then the saved
    one, and only then the Windows display language.
.DESCRIPTION
    Needs the texts from Strings.ps1 already loaded, because a saved language
    the build does not know is ignored rather than trusted.
#>
function Resolve-PhotoRenameLanguage([string]$choice) {
    if ($choice -and $choice -ne 'auto') { return $choice }
    $saved = [string](Get-PhotoRenameConfig)['language']
    if ($saved -and $PhotoRenameTexts.ContainsKey($saved)) { return $saved }
    return 'auto'
}
