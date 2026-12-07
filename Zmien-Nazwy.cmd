@echo off
setlocal
rem ---------------------------------------------------------------------------
rem  Runs Rename-Photos.ps1 without changing the system's script execution
rem  policy. Every parameter is passed straight through, e.g.:
rem
rem     Zmien-Nazwy.cmd -Path D:\Photos -Recurse
rem     Zmien-Nazwy.cmd -Path D:\Photos -Recurse -Commit
rem     Zmien-Nazwy.cmd -Path D:\Photos\IMG_0001.jpg -Inspect
rem ---------------------------------------------------------------------------

set "PSARGS=%*"

rem A path with a trailing backslash arrives here as "...\" - the backslash then
rem escapes the quotation mark and the powershell.exe parser merges the
rem arguments into one. Turning \" back into " restores the right boundaries.
rem A quotation mark cannot occur in a Windows file name, so this substitution
rem never breaks a correct case.
if defined PSARGS set PSARGS=%PSARGS:\"="%

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Rename-Photos.ps1" %PSARGS%
set EXITCODE=%ERRORLEVEL%

rem With no parameters the script was most likely started by a double-click -
rem then we hold the window open so the result can be read.
if "%~1"=="" (
    echo.
    echo Give a folder with photos, e.g.:
    echo     Zmien-Nazwy.cmd -Path D:\Photos -Recurse
    echo.
    pause
)

exit /b %EXITCODE%
