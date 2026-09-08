@echo off
rem ---------------------------------------------------------------------------
rem  Otwiera okno PhotoRename. Nie zmienia polityki wykonywania skryptow
rem  w systemie. Tryb -STA jest wymagany przez WinForms.
rem
rem  Mozna przeciagnac folder ze zdjeciami na ten plik - otworzy sie z nim
rem  wpisanym w pole Folder.
rem ---------------------------------------------------------------------------

if "%~1"=="" (
    start "" powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PhotoRename-GUI.ps1"
) else (
    start "" powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PhotoRename-GUI.ps1" -Path "%~1"
)
