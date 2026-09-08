@echo off
setlocal
rem ---------------------------------------------------------------------------
rem  Uruchamia Rename-Photos.ps1 bez zmieniania polityki wykonywania skryptow
rem  w systemie. Wszystkie parametry sa przekazywane dalej, np.:
rem
rem     Zmien-Nazwy.cmd -Path D:\Zdjecia -Recurse
rem     Zmien-Nazwy.cmd -Path D:\Zdjecia -Recurse -Commit
rem     Zmien-Nazwy.cmd -Path D:\Zdjecia\IMG_0001.jpg -Inspect
rem ---------------------------------------------------------------------------

set "PSARGS=%*"

rem Sciezka z koncowym backslashem dociera tu jako "...\" - backslash eskejpuje
rem wtedy cudzyslow i parser powershell.exe scala argumenty w jeden. Zamiana
rem \" na " przywraca prawidlowe granice. W nazwach plikow Windows nie moze
rem wystapic cudzyslow, wiec ta zamiana nie psuje poprawnych przypadkow.
if defined PSARGS set PSARGS=%PSARGS:\"="%

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Rename-Photos.ps1" %PSARGS%
set EXITCODE=%ERRORLEVEL%

rem Bez parametrow skrypt zostal najpewniej uruchomiony dwuklikiem - wtedy
rem zatrzymujemy okno, zeby dalo sie przeczytac wynik.
if "%~1"=="" (
    echo.
    echo Podaj folder ze zdjeciami, np.:
    echo     Zmien-Nazwy.cmd -Path D:\Zdjecia -Recurse
    echo.
    pause
)

exit /b %EXITCODE%
