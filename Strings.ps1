# Strings.ps1 -- wszystkie teksty widoczne dla uzytkownika, w jednym miejscu.
#
# Dolaczany przez Rename-Photos.ps1 i PhotoRename-GUI.ps1 przez kropke, wiec
# funkcje i tablica laduja w zasiegu skryptu wolajacego.
#
# Dolozenie jezyka to dopisanie jednej galezi do $PhotoRenameTexts i niczego
# wiecej - kod nigdzie nie zaklada, ktore jezyki istnieja. Klucz, ktorego
# w danym jezyku brakuje, spada na angielski, wiec tlumaczenie moze byc
# niekompletne i nic sie nie psuje.
#
# Klucze 'cs.*' to komunikaty warstwy C# (PhotoTime.cs). Wedruja tam przez
# [PhotoTime.Msg]::Set(), zeby wszystkie teksty programu stac w jednym pliku,
# a nie w dwoch jezykach programowania.
#
# W tekstach {0}, {1}, ... to miejsca na wartosci, podstawiane przez
# [string]::Format. Kolejnosc moze sie roznic miedzy jezykami.

$PhotoRenameTexts = @{

    en = @{
        # ---- warstwa C# ----------------------------------------------------
        'cs.tz.badSignature'    = 'tzdata.bin: wrong file signature'
        'cs.tz.badVersion'      = 'tzdata.bin: unsupported version {0}'
        'cs.exif.truncated'     = 'truncated TIFF header'
        'cs.exif.byteOrder'     = 'bad TIFF byte-order mark'
        'cs.exif.pastEnd'       = 'read past the end of the data'
        'cs.file.tooSmall'      = 'file too small'
        'cs.file.unknownFormat' = 'unknown file format'
        'cs.err.noZone'         = 'no time zone for these coordinates'
        'cs.err.noGps'          = 'no GPS coordinates in the file'
        'cs.err.noDate'         = 'no capture date in the file'
        'cs.err.videoNoGps'     = 'video without GPS coordinates; no way to tell which local time applies'
        'cs.note.assumedZone'   = 'no camera offset tag; assumed the clock was already set to {0}'
        'cs.note.clockVsPlace'  = 'camera clock was on {0}, the location is on {1}'
        'cs.note.usedOffset'    = 'no GPS; used the camera clock offset'
        'cs.note.asRecorded'    = 'no GPS and no offset tag; used DateTimeOriginal unchanged'

        # ---- konsola -------------------------------------------------------
        'ver.unknown'        = 'unknown'
        'err.badChar'        = "-{0} '{1}' contains a character that is not allowed in a file name."
        'err.noPhotoTimeCs'  = 'Missing PhotoTime.cs next to the script ({0}).'
        'err.noTzData'       = 'Missing the time zone data file: {0}'
        'err.unknownZone'    = "Unknown zone '{0}'. Give an IANA name, e.g. Europe/Athens."
        'err.unknownZoneHint' = 'Did you mean: {0}'
        'err.formatBadChar'  = "Format '{0}' yields a name with a forbidden character: {1}"
        'err.noFreeName'     = 'Cannot find a free name for {0} in {1}'

        'warn.quoteInPath'   = 'The path contained a quotation mark (most likely a trailing backslash inside quotes). Using: {0}'
        'warn.renameFailed'  = 'Failed: {0} -> {1} : {2}'
        'warn.targetTaken'   = 'The target name is taken by a file from outside this run: {0}'
        'warn.cannotUntangle' = 'Cannot untangle the order for {0}: {1}'
        'warn.noSuchPath'    = 'No such path: {0}'
        'warn.badOnlyPath'   = 'Bad path in -Only: {0}'
        'warn.noLogDir'      = 'Cannot create the folder {0}: {1}'

        'info.allInZone'     = 'Every name in the {0} zone.'
        'info.noFilesWithExt' = 'No files found with these extensions: {0}'
        'info.filesFound'    = 'Found {0} files.'

        'prog.readingExif'   = 'Reading EXIF'

        'seq.applied'        = 'Sequence numbers by UTC time: {0} items, {1} digits.'
        'seq.warning'        = 'Note: adding photos to the folder and running again renumbers everything from scratch.'

        'only.nothingToDo'   = 'None of the files given in -Only needs renaming.'
        'only.narrowed'      = '-Only narrowing: {0} of {1} files to rename.'

        'skip.needsUtc'      = 'the format needs UTC time (%u), and this file cannot be placed on the UTC axis'

        # ---- tryb -Inspect -------------------------------------------------
        'insp.format'        = 'format'
        'insp.camera'        = 'camera'
        'insp.coords'        = 'coordinates'
        'insp.unknown'       = '(not determined)'
        'insp.zoneGps'       = 'zone from GPS'
        'insp.zoneName'      = 'zone in name'
        'insp.cameraClock'   = 'camera clock'
        'insp.localTime'     = 'local time'
        'insp.utcTime'       = 'UTC time'
        'insp.timeSource'    = 'time source'
        'insp.newName'       = 'new name'
        'insp.skipNoUtc'     = '(skipped - the format needs %u and there is no UTC time)'
        'insp.error'         = 'ERROR'
        'insp.note'          = 'note'

        # ---- raport --------------------------------------------------------
        'col.oldName'        = 'Old name'
        'col.newName'        = 'New name'
        'col.zone'           = 'Zone in name'
        'col.place'          = 'Place'
        'col.source'         = 'Source'
        'col.file'           = 'File'
        'col.folder'         = 'Folder'
        'col.reason'         = 'Reason'

        'rep.notes'          = 'Notes:'
        'rep.skipped'        = 'Skipped:'
        'rep.needsUtcHelp'   = @'
The files above have neither GPS coordinates nor an OffsetTimeOriginal tag, so there is
no way to tell at which UTC instant they were taken - and the default format starts with
UTC time. To name them by the EXIF clock alone, use a format without the %u marker:
    -Format 'yyyyMMdd_HHmmss'
'@
        'rep.counts'         = 'To rename: {0}   Already correct: {1}   Skipped: {2}'
        'rep.sources'        = 'Zone from GPS: {0}   Offset from EXIF: {1}   Local time as recorded: {2}'
        'rep.previewOnly'    = 'That was a preview only. Add -Commit to carry out the rename.'
        'rep.nothingToDo'    = 'Nothing to do.'
        'rep.renamed'        = 'Renamed: {0}   Errors: {1}'
        'rep.undoLog'        = 'Undo log: {0}'
        'rep.undoHow'        = 'To undo:  .\Rename-Photos.ps1 -Undo "{0}"'

        # ---- cofanie -------------------------------------------------------
        'undo.noLogFile'     = 'No such log file: {0}'
        'undo.emptyLog'      = 'The log is empty, nothing to undo.'
        'undo.skipMissing'   = 'Skipping (file is gone): {0}'
        'undo.done'          = 'Undone: {0}   Skipped/failed: {1}'

        # ---- okno (PhotoRename-GUI.ps1) ------------------------------------
        'gui.title'          = 'PhotoRename {0} - renaming photos to the local time of the place'
        'gui.folder'         = 'Folder:'
        'gui.browse'         = 'Browse...'
        'gui.recurse'        = 'Subfolders'
        'gui.video'          = 'Videos'
        'gui.format'         = 'Format:'
        'gui.zoneLabel'      = 'Zone in name:'
        'gui.language'       = 'Language:'
        'gui.prefix'         = 'Prefix:'
        'gui.suffix'         = 'Suffix:'
        'gui.hint'           = 'Drag a folder or single files onto the window. Double-click opens a file.'
        'gui.preview'        = 'Preview'
        'gui.stop'           = 'Stop'
        'gui.commit'         = 'Rename'
        'gui.commitN'        = 'Rename ({0})'
        'gui.undo'           = 'Undo from log...'
        'gui.selectAll'      = 'Select all'
        'gui.selectNone'     = 'Clear all'
        'gui.onlyChanged'    = 'Show only files to rename'
        'gui.close'          = 'Close'

        'gui.zoneAuto'       = '(local time of the place)'

        'gui.preset.default' = 'UTC + local time + model  (default)'
        'gui.preset.utc'     = 'UTC + local time'
        'gui.preset.offset'  = 'UTC + local time + offset + model'
        'gui.preset.zone'    = 'UTC + local time + zone'
        'gui.preset.short'   = 'Short: local time + model'
        'gui.preset.plain'   = 'Short: local time only'
        'gui.preset.custom'  = 'Custom...'

        'gui.col.pick'       = 'Rename'
        'gui.col.state'      = 'State'
        'gui.col.notes'      = 'Notes'
        'gui.tip.pick'       = 'Tick the files to rename'
        'gui.state.change'   = 'to rename'
        'gui.state.same'     = 'unchanged'
        'gui.state.skip'     = 'skipped'

        'gui.path.files'     = '{0} selected files from {1}'
        'gui.path.items'     = '{0} selected items from {1}'

        'gui.err.noEngine'   = 'Missing Rename-Photos.ps1 next to this file ({0}).'
        'gui.warn.notSta1'   = 'PowerShell is not in STA mode - the window may be unstable.'
        'gui.warn.notSta2'   = 'Start it through PhotoRename-GUI.cmd, or add -STA to powershell.exe.'

        'gui.busy'           = 'The previous operation is still running.'
        'gui.pickFolder'     = 'Point to a folder with photos first.'
        'gui.dlg.pickFolder' = 'Point to a folder with photos'
        'gui.dlg.pickLog'    = 'Choose the log to undo'
        'gui.dlg.logFilter'  = 'Rename logs (rename-log-*.csv)|rename-log-*.csv|All CSV files (*.csv)|*.csv'

        'gui.status.start'   = 'Point to a folder with photos and click Preview.'
        'gui.status.ready'   = 'Point to a folder with photos and click Preview.   (tzdata {0}, {1} zones)'
        'gui.status.exif'    = 'Reading EXIF...'
        'gui.status.renaming' = 'Renaming...'
        'gui.status.undoing' = 'Undoing the rename...'
        'gui.status.aborted' = 'Stopped. Click Preview to start again.'
        'gui.status.error'   = 'Error - details in the dialog.'
        'gui.status.noResult' = 'The script returned no result - check the path and the format.'
        'gui.status.undoDone' = 'Undo finished. Click Preview to see the current state of the folder.'
        'gui.status.zonesFailed' = 'Could not load the zone list: {0}'
        'gui.status.cfgFailed' = 'The language has changed, but it could not be saved to PhotoRename.config.json - is the folder read-only?'
        'gui.status.summary' = 'To rename: {0}   Already correct: {1}   Skipped: {2}   |   zone from GPS: {3}, offset from EXIF: {4}, as recorded: {5}   |   tzdata {6}'

        'gui.ask.commit'     = "Rename {0} files?`r`n`r`nA log will be written so you can undo it."
        'gui.ask.close'      = 'An operation is still running. Close the window?'
        'gui.msg.fileGone'   = 'I cannot find that file on disk. Click Preview to refresh the list.'
        'gui.msg.openFailed' = "Could not open the file:`r`n{0}`r`n`r`n{1}"

        'gui.ttl.noFolder'   = 'No folder'
        'gui.ttl.error'      = 'Error'
        'gui.ttl.undoWarn'   = 'Warnings while undoing'
        'gui.ttl.done'       = 'Done'
        'gui.ttl.confirm'    = 'Confirmation'
        'gui.ttl.fileGone'   = 'File not found'
        'gui.ttl.openFailed' = 'Cannot open'
        'gui.ttl.running'    = 'Operation in progress'
    }

    pl = @{
        # ---- warstwa C# ----------------------------------------------------
        'cs.tz.badSignature'    = 'tzdata.bin: bledna sygnatura pliku'
        'cs.tz.badVersion'      = 'tzdata.bin: nieobslugiwana wersja {0}'
        'cs.exif.truncated'     = 'obciety naglowek TIFF'
        'cs.exif.byteOrder'     = 'bledny znacznik kolejnosci bajtow TIFF'
        'cs.exif.pastEnd'       = 'odczyt poza koncem danych'
        'cs.file.tooSmall'      = 'plik za maly'
        'cs.file.unknownFormat' = 'nieznany format pliku'
        'cs.err.noZone'         = 'brak strefy czasowej dla tych wspolrzednych'
        'cs.err.noGps'          = 'brak wspolrzednych GPS w pliku'
        'cs.err.noDate'         = 'brak daty wykonania w pliku'
        'cs.err.videoNoGps'     = 'film bez wspolrzednych GPS; nie wiadomo, jaki czas lokalny zastosowac'
        'cs.note.assumedZone'   = 'brak offsetu aparatu; zalozono, ze zegar byl juz ustawiony na {0}'
        'cs.note.clockVsPlace'  = 'zegar aparatu byl na {0}, a miejsce ma {1}'
        'cs.note.usedOffset'    = 'brak GPS; uzyto offsetu zegara aparatu'
        'cs.note.asRecorded'    = 'brak GPS i brak tagu offsetu; uzyto DateTimeOriginal bez zmian'

        # ---- konsola -------------------------------------------------------
        'ver.unknown'        = 'nieznana'
        'err.badChar'        = "-{0} '{1}' zawiera znak niedozwolony w nazwie pliku."
        'err.noPhotoTimeCs'  = 'Brak pliku PhotoTime.cs obok skryptu ({0}).'
        'err.noTzData'       = 'Brak pliku danych stref czasowych: {0}'
        'err.unknownZone'    = "Nie znam strefy '{0}'. Podaj nazwe IANA, np. Europe/Athens."
        'err.unknownZoneHint' = 'Moze chodzilo o: {0}'
        'err.formatBadChar'  = "Format '{0}' daje nazwe z niedozwolonym znakiem: {1}"
        'err.noFreeName'     = 'Nie moge znalezc wolnej nazwy dla {0} w {1}'

        'warn.quoteInPath'   = 'Sciezka zawierala cudzyslow (najpewniej przez koncowy backslash w cudzyslowach). Uzywam: {0}'
        'warn.renameFailed'  = 'Nie udalo sie: {0} -> {1} : {2}'
        'warn.targetTaken'   = 'Nazwa docelowa jest zajeta przez plik z zewnatrz: {0}'
        'warn.cannotUntangle' = 'Nie moge rozplatac kolejnosci dla {0}: {1}'
        'warn.noSuchPath'    = 'Nie ma sciezki: {0}'
        'warn.badOnlyPath'   = 'Zla sciezka w -Only: {0}'
        'warn.noLogDir'      = 'Nie moge utworzyc folderu {0}: {1}'

        'info.allInZone'     = 'Wszystkie nazwy w strefie {0}.'
        'info.noFilesWithExt' = 'Nie znaleziono plikow o rozszerzeniach: {0}'
        'info.filesFound'    = 'Znaleziono {0} plikow.'

        'prog.readingExif'   = 'Czytam EXIF'

        'seq.applied'        = 'Numeracja porzadkowa wg czasu UTC: {0} pozycji, {1} cyfr.'
        'seq.warning'        = 'Uwaga: dosypanie zdjec do folderu i ponowne uruchomienie przenumeruje wszystko od nowa.'

        'only.nothingToDo'   = 'Zaden z plikow podanych w -Only nie wymaga zmiany nazwy.'
        'only.narrowed'      = 'Zawezenie -Only: {0} z {1} plikow do zmiany.'

        'skip.needsUtc'      = 'format wymaga czasu UTC (%u), a tego pliku nie da sie umiescic na osi UTC'

        # ---- tryb -Inspect -------------------------------------------------
        'insp.format'        = 'format'
        'insp.camera'        = 'aparat'
        'insp.coords'        = 'wspolrzedne'
        'insp.unknown'       = '(nie ustalono)'
        'insp.zoneGps'       = 'strefa z GPS'
        'insp.zoneName'      = 'strefa nazwy'
        'insp.cameraClock'   = 'zegar aparatu'
        'insp.localTime'     = 'czas lokalny'
        'insp.utcTime'       = 'czas UTC'
        'insp.timeSource'    = 'zrodlo czasu'
        'insp.newName'       = 'nowa nazwa'
        'insp.skipNoUtc'     = '(pominiete - format wymaga %u, a brak czasu UTC)'
        'insp.error'         = 'BLAD'
        'insp.note'          = 'uwaga'

        # ---- raport --------------------------------------------------------
        'col.oldName'        = 'Stara nazwa'
        'col.newName'        = 'Nowa nazwa'
        'col.zone'           = 'Strefa nazwy'
        'col.place'          = 'Miejsce'
        'col.source'         = 'Zrodlo'
        'col.file'           = 'Plik'
        'col.folder'         = 'Folder'
        'col.reason'         = 'Powod'

        'rep.notes'          = 'Uwagi:'
        'rep.skipped'        = 'Pominiete:'
        'rep.needsUtcHelp'   = @'
Powyzsze pliki nie maja ani wspolrzednych GPS, ani tagu OffsetTimeOriginal, wiec nie
wiadomo, w ktorej chwili UTC powstaly - a domyslny format zaczyna sie od czasu UTC.
Zeby je nazwac samym czasem z EXIF-u, uzyj formatu bez znacznika %u:
    -Format 'yyyyMMdd_HHmmss'
'@
        'rep.counts'         = 'Do zmiany: {0}   Nazwa poprawna od razu: {1}   Pominiete: {2}'
        'rep.sources'        = 'Strefa z GPS: {0}   Offset z EXIF: {1}   Czas lokalny bez korekty: {2}'
        'rep.previewOnly'    = 'To byl tylko podglad. Dodaj -Commit, zeby wykonac zmiane nazw.'
        'rep.nothingToDo'    = 'Nic do zrobienia.'
        'rep.renamed'        = 'Zmieniono nazwy: {0}   Bledy: {1}'
        'rep.undoLog'        = 'Log do cofniecia: {0}'
        'rep.undoHow'        = 'Cofniecie:  .\Rename-Photos.ps1 -Undo "{0}"'

        # ---- cofanie -------------------------------------------------------
        'undo.noLogFile'     = 'Nie ma pliku logu: {0}'
        'undo.emptyLog'      = 'Log jest pusty, nic do cofania.'
        'undo.skipMissing'   = 'Pomijam (nie ma pliku): {0}'
        'undo.done'          = 'Cofnieto: {0}   Pominieto/blad: {1}'

        # ---- okno (PhotoRename-GUI.ps1) ------------------------------------
        'gui.title'          = 'PhotoRename {0} - zmiana nazw zdjec wedlug czasu lokalnego miejsca'
        'gui.folder'         = 'Folder:'
        'gui.browse'         = 'Wybierz...'
        'gui.recurse'        = 'Podfoldery'
        'gui.video'          = 'Filmy'
        'gui.format'         = 'Format:'
        'gui.zoneLabel'      = 'Strefa nazwy:'
        'gui.language'       = 'Jezyk:'
        'gui.prefix'         = 'Prefiks:'
        'gui.suffix'         = 'Sufiks:'
        'gui.hint'           = 'Przeciagnij na okno folder albo pojedyncze pliki. Dwuklik otwiera plik.'
        'gui.preview'        = 'Podglad'
        'gui.stop'           = 'Przerwij'
        'gui.commit'         = 'Zmien nazwy'
        'gui.commitN'        = 'Zmien nazwy ({0})'
        'gui.undo'           = 'Cofnij z logu...'
        'gui.selectAll'      = 'Zaznacz wszystkie'
        'gui.selectNone'     = 'Odznacz wszystkie'
        'gui.onlyChanged'    = 'Pokaz tylko pliki do zmiany'
        'gui.close'          = 'Zamknij'

        'gui.zoneAuto'       = '(czas lokalny miejsca)'

        'gui.preset.default' = 'UTC + czas lokalny + model  (domyslny)'
        'gui.preset.utc'     = 'UTC + czas lokalny'
        'gui.preset.offset'  = 'UTC + czas lokalny + offset + model'
        'gui.preset.zone'    = 'UTC + czas lokalny + strefa'
        'gui.preset.short'   = 'Krotki: czas lokalny + model'
        'gui.preset.plain'   = 'Krotki: tylko czas lokalny'
        'gui.preset.custom'  = 'Wlasny...'

        'gui.col.pick'       = 'Zmien'
        'gui.col.state'      = 'Stan'
        'gui.col.notes'      = 'Uwagi'
        'gui.tip.pick'       = 'Zaznacz pliki, ktorym zmienic nazwe'
        'gui.state.change'   = 'do zmiany'
        'gui.state.same'     = 'bez zmian'
        'gui.state.skip'     = 'pominiety'

        'gui.path.files'     = '{0} wskazanych plikow z {1}'
        'gui.path.items'     = '{0} wskazanych pozycji z {1}'

        'gui.err.noEngine'   = 'Brak Rename-Photos.ps1 obok tego pliku ({0}).'
        'gui.warn.notSta1'   = 'PowerShell nie jest w trybie STA - okno moze dzialac niestabilnie.'
        'gui.warn.notSta2'   = 'Uruchom przez PhotoRename-GUI.cmd albo dodaj -STA do powershell.exe.'

        'gui.busy'           = 'Trwa jeszcze poprzednia operacja.'
        'gui.pickFolder'     = 'Najpierw wskaz folder ze zdjeciami.'
        'gui.dlg.pickFolder' = 'Wskaz folder ze zdjeciami'
        'gui.dlg.pickLog'    = 'Wybierz log do cofniecia'
        'gui.dlg.logFilter'  = 'Logi zmiany nazw (rename-log-*.csv)|rename-log-*.csv|Wszystkie pliki CSV (*.csv)|*.csv'

        'gui.status.start'   = 'Wskaz folder ze zdjeciami i kliknij Podglad.'
        'gui.status.ready'   = 'Wskaz folder ze zdjeciami i kliknij Podglad.   (tzdata {0}, {1} stref)'
        'gui.status.exif'    = 'Czytam EXIF...'
        'gui.status.renaming' = 'Zmieniam nazwy...'
        'gui.status.undoing' = 'Cofam zmiane nazw...'
        'gui.status.aborted' = 'Przerwane. Kliknij Podglad, zeby zaczac od nowa.'
        'gui.status.error'   = 'Blad - szczegoly w okienku.'
        'gui.status.noResult' = 'Skrypt nie zwrocil wyniku - sprawdz sciezke i format.'
        'gui.status.undoDone' = 'Cofniecie zakonczone. Kliknij Podglad, zeby zobaczyc aktualny stan folderu.'
        'gui.status.zonesFailed' = 'Nie udalo sie wczytac listy stref: {0}'
        'gui.status.cfgFailed' = 'Jezyk zmieniony, ale nie udalo sie go zapisac w PhotoRename.config.json - czy folder nie jest tylko do odczytu?'
        'gui.status.summary' = 'Do zmiany: {0}   Nazwa poprawna od razu: {1}   Pominiete: {2}   |   strefa z GPS: {3}, offset z EXIF: {4}, bez korekty: {5}   |   tzdata {6}'

        'gui.ask.commit'     = "Zmienic nazwy {0} plikow?`r`n`r`nZapisze sie log, ktorym mozna to cofnac."
        'gui.ask.close'      = 'Trwa jeszcze operacja. Zamknac okno?'
        'gui.msg.fileGone'   = 'Nie znalazlem tego pliku na dysku. Kliknij Podglad, zeby odswiezyc liste.'
        'gui.msg.openFailed' = "Nie udalo sie otworzyc pliku:`r`n{0}`r`n`r`n{1}"

        'gui.ttl.noFolder'   = 'Brak folderu'
        'gui.ttl.error'      = 'Blad'
        'gui.ttl.undoWarn'   = 'Ostrzezenia przy cofaniu'
        'gui.ttl.done'       = 'Gotowe'
        'gui.ttl.confirm'    = 'Potwierdzenie'
        'gui.ttl.fileGone'   = 'Plik nieodnaleziony'
        'gui.ttl.openFailed' = 'Blad otwierania'
        'gui.ttl.running'    = 'Operacja w toku'
    }
}

# Nazwy jezykow w nich samych - "Polski", nie "Polish". Lista wyboru w oknie
# wyglada tak samo niezaleznie od tego, jaki jezyk jest akurat ustawiony, wiec
# da sie z niej wyjsc nawet po przypadkowym wybraniu jezyka, ktorego sie nie zna.
# Dlatego sa tutaj, a nie w tablicach tlumaczen.
$PhotoRenameLangNames = @{
    'en' = 'English'
    'pl' = 'Polski'
}

$PhotoRenameLang = 'en'

<#
.SYNOPSIS
    Picks the message language: 'auto' (default), or a key of $PhotoRenameTexts.
.DESCRIPTION
    Auto follows the Windows display language. An unknown or unsupported choice
    falls back to English rather than failing - a missing translation is never
    a reason to refuse to rename photos.
#>
function Set-PhotoRenameLanguage([string]$choice) {
    if ([string]::IsNullOrWhiteSpace($choice) -or $choice -eq 'auto') {
        $choice = [System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName
    }
    $choice = $choice.ToLowerInvariant()
    if (-not $PhotoRenameTexts.ContainsKey($choice)) { $choice = 'en' }
    $script:PhotoRenameLang = $choice
    Sync-PhotoTimeMessages
    return $choice
}

<#
.SYNOPSIS
    Returns the text for a key, with {0}, {1}, ... filled in from the remaining
    arguments.
#>
function T([string]$key) {
    $values = @($args)
    $text = $PhotoRenameTexts[$script:PhotoRenameLang][$key]
    # Brakujacy klucz spada na angielski, a gdy i tam go nie ma - zwracamy sam
    # klucz. Widac wtedy, czego brakuje, i nic nie wybucha u uzytkownika.
    if ($null -eq $text) { $text = $PhotoRenameTexts['en'][$key] }
    if ($null -eq $text) { return $key }
    if ($values.Count -eq 0) { return $text }
    return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, $text, $values)
}

<#
.SYNOPSIS
    Pushes the 'cs.*' texts into the C# layer, which otherwise speaks English.
.DESCRIPTION
    Safe to call before the library is loaded - it just does nothing then, and
    the caller calls it again after Add-Type.
#>
function Sync-PhotoTimeMessages {
    if (-not ('PhotoTime.Msg' -as [type])) { return }
    $table = $PhotoRenameTexts[$script:PhotoRenameLang]
    foreach ($key in $table.Keys) {
        if ($key.StartsWith('cs.')) { [PhotoTime.Msg]::Set($key.Substring(3), $table[$key]) }
    }
}
