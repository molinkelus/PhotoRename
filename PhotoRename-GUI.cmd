@echo off
rem ---------------------------------------------------------------------------
rem  Otwiera okno PhotoRename. Nie zmienia polityki wykonywania skryptow
rem  w systemie. Tryb -STA jest wymagany przez WinForms.
rem
rem  Na ten plik mozna przeciagnac folder ze zdjeciami albo zaznaczone pliki -
rem  okno otworzy sie z nimi wczytanymi. Pliki trafiaja na liste dokladnie
rem  takie, jakie zostaly wskazane, bez reszty folderu.
rem ---------------------------------------------------------------------------

if "%~1"=="" (
    start "" powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PhotoRename-GUI.ps1"
) else (
    rem Sciezki ida pozycyjnie, bez -Path: przy nazwanym parametrze PowerShell
    rem zwiazalby tylko pierwsza z nich, a reszte odrzucil jako nadmiarowa.
    start "" powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PhotoRename-GUI.ps1" %*
)
