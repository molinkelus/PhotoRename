# Historia zmian

Numeracja według [SemVer](https://semver.org/lang/pl/): `GŁÓWNA.MNIEJSZA.POPRAWKA`.

Dla tego narzędzia oznacza to:

- **GŁÓWNA** — zmienia się domyślny format nazwy albo znika parametr. Po takiej zmianie ponowne uruchomienie na już przemianowanym folderze zaproponuje nowe nazwy, więc trzeba świadomie zdecydować.
- **MNIEJSZA** — nowy parametr, nowy znacznik formatu, nowa funkcja w oknie. Dotychczasowe polecenia dają ten sam wynik co wcześniej.
- **POPRAWKA** — naprawa błędu albo odświeżenie `tzdata.bin`, bez zmian w interfejsie.

Numer wersji jest w pliku `VERSION` i to jedyne miejsce, w którym trzeba go podnieść. Skrypt i okno czytają go stamtąd.

Sprawdzenie wersji: `.\Rename-Photos.ps1 -Version` albo pasek tytułu okna.

---

## 1.1.0 — 2026-09-08

### Dodane

- **Tabela wypełnia się od razu po wskazaniu folderu.** Wcześniej trzeba było jeszcze kliknąć „Podgląd", a okno pokazywało w tym czasie pustą albo poprzednią zawartość. Działa dla wszystkich trzech dróg wskazania folderu: przyciskiem, przeciągnięciem na okno i parametrem startowym (przeciągnięcie folderu na `PhotoRename-GUI.cmd`).
- **Przerwanie trwającego podglądu.** Przycisk „Podgląd" zmienia się w „Przerwij" na czas skanowania. Skoro skanowanie startuje teraz samo, musi być jak je zatrzymać — inaczej upuszczenie folderu z 50 tysiącami zdjęć wiązałoby ręce na kilka minut.

### Uwagi projektowe

- Przerwać można **tylko podgląd**, bo on jedynie czyta pliki. Zmiana nazw i cofanie nie dają się przerwać celowo: log do cofnięcia zapisuje się po zakończeniu pętli, więc przerwanie w połowie zostawiłoby przemianowane pliki bez ścieżki powrotu. W trakcie tych operacji przycisk jest wyszarzony i wraca do napisu „Podgląd".
- Automatyczne uruchomienie nie pokazuje okienek z błędami — nieistniejąca ścieżka trafia w pasek stanu. Modalne okno przy czynności, o którą użytkownik nie prosił wprost, byłoby nachalne.

## 1.0.0 — 2026-09-07

Pierwsza wydana wersja. Narzędzie działa w praktyce: przetestowane na 380 zdjęciach z wycieczki Grecja–Albania oraz na 21 wygenerowanych plikach pokrywających przypadki brzegowe.

### Jak ustala czas

- Moment wykonania w UTC z `DateTimeOriginal` minus przesunięcie zegara aparatu (`OffsetTimeOriginal`, a gdy brak — z różnicy względem czasu GPS, zaokrąglonej do 15 minut).
- Strefa czasowa IANA wyznaczana ze współrzędnych GPS przez sprawdzenie, w którym wielokącie granic stref leży punkt.
- Przeliczenie UTC na czas lokalny tej strefy z uwzględnieniem czasu letniego obowiązującego w danym dniu.
- Czas GPS nigdy nie jest brany jako moment zdjęcia — to czas ostatniego namiaru satelitarnego, na badanych danych starszy średnio o 26 s, maksymalnie o 404 s.

### Obsługiwane pliki

JPG, HEIC/HEIF, DNG, TIF oraz — po `-IncludeVideo` — MP4/MOV/3GP (czas z atomu `mvhd`, współrzędne z `©xyz`).

### Format nazwy

- Domyślnie `%u-yyyyMMdd_HHmmss-%m`, np. `20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg`
- Znaczniki: `%u` (UTC z milisekundami), `%m` (model aparatu), `%z` (przesunięcie), `%Z` (nazwa strefy)
- Parametry `-Prefix` i `-Suffix` wstawiane dosłownie, poza formatem daty
- `-ReferenceZone` wyraża wszystkie czasy w jednej strefie; `-Sequence` dodaje numer porządkowy według UTC

### Bezpieczeństwo

- Bez `-Commit` nic się nie dzieje — sam podgląd
- Nigdy nie nadpisuje: kolizje dostają sufiks `_1`, `_2`
- Rozpoznaje zamiany i łańcuchy nazw, rozplatając je przez nazwę tymczasową
- Każda wykonana zmiana zapisuje log do `logs\`, którym można ją cofnąć
- Zmienia wyłącznie nazwy — nie dotyka zawartości plików ani EXIF-u

### Okno

`PhotoRename-GUI.cmd` — tabela ze wszystkimi plikami i kolumną stanu (`do zmiany` / `bez zmian` / `pominiety`), filtr widoku, dwuklik otwiera zdjęcie w domyślnej przeglądarce, pasek postępu, skanowanie w tle. Okno nie zawiera logiki nazewnictwa — uruchamia silnik z `-PassThru`.

### Dane stref czasowych

- Granice: timezone-boundary-builder, wariant `with-oceans-1970`, 304 strefy, 992 wielokąty, siatka 0,001° (~111 m)
- Reguły czasu letniego: IANA **tzdata 2026c**, 116 928 przejść
- Razem 2,8 MB po kompresji; odświeżenie przez `build\Update-TzData.ps1`

### Wymagania

Windows z .NET Framework 4 (jest w systemie od Windows 8). Żadnych instalacji.
