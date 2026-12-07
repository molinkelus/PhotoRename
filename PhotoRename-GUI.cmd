@echo off
rem ---------------------------------------------------------------------------
rem  Opens the PhotoRename window. Does not change the system's script
rem  execution policy. WinForms requires -STA mode.
rem
rem  You can drop a folder of photos, or a selection of files, onto this file -
rem  the window opens with them loaded. Files land on the list exactly as they
rem  were given, without the rest of the folder.
rem ---------------------------------------------------------------------------

if "%~1"=="" (
    start "" powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PhotoRename-GUI.ps1"
) else (
    rem Paths go positionally, without -Path: with a named parameter PowerShell
    rem would bind only the first one and reject the rest as surplus.
    start "" powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0PhotoRename-GUI.ps1" %*
)
