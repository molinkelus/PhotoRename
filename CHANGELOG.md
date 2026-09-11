# Historia zmian

Numeracja według [SemVer](https://semver.org/lang/pl/): `GŁÓWNA.MNIEJSZA.POPRAWKA`.

Dla tego narzędzia oznacza to:

- **GŁÓWNA** — zmienia się domyślny format nazwy albo znika parametr. Po takiej zmianie ponowne uruchomienie na już przemianowanym folderze zaproponuje nowe nazwy, więc trzeba świadomie zdecydować.
- **MNIEJSZA** — nowy parametr, nowy znacznik formatu, nowa funkcja w oknie. Dotychczasowe polecenia dają ten sam wynik co wcześniej.
- **POPRAWKA** — naprawa błędu albo odświeżenie `tzdata.bin`, bez zmian w interfejsie.

Numer wersji jest w pliku `VERSION` i to jedyne miejsce, w którym trzeba go podnieść. Skrypt i okno czytają go stamtąd.

Sprawdzenie wersji: `.\Rename-Photos.ps1 -Version` albo pasek tytułu okna.

---

## 1.3.0 — 2026-09-11

### Dodane

- **Wybór plików do zmiany nazwy.** Pierwsza kolumna tabeli to pole wyboru, a przycisk **Zaznacz wszystkie** obsługuje cały zbiór jednym kliknięciem (i zamienia się wtedy w **Odznacz wszystkie**). Po wczytaniu folderu nie jest zaznaczone nic: zmiana nazw dotyka dysku, więc wymaga wskazania, czego ma dotyczyć. Przycisk **Zmień nazwy** pokazuje w nawiasie liczbę zaznaczonych i jest nieaktywny, dopóki nic nie wybrano. Zaznaczenie większej liczby plików: wiersze myszką (Shift, Ctrl) i spacja.

  Zaznaczenie **nie zmienia wyliczonych nazw**. Silnik dostał parametr `-Only`, który zawęża zmianę nazw dopiero po ustaleniu nazw dla całego zbioru. Gdyby zamiast tego zawęzić wejście (`-Path`), kolizje rozstrzygnęłyby się w mniejszym zbiorze: plik, który w podglądzie dostał `_1`, bo ktoś inny zajął czystą nazwę, po zaznaczeniu w pojedynkę dostałby nazwę bez `_1`. Sprawdzone na zestawie testowym — zaznaczenie samego `IMG_12-kolizja-b.jpg` daje nazwę z `_1`, dokładnie tę z podglądu.

  Pliki o wspólnej nazwie bazowej zaznaczają się razem: kliknięcie `IMG_1.jpg` bierze też `IMG_1.dng`, bo obie nazwy muszą pozostać takie same. Grupę wyznacza silnik i podaje ją w wyniku (nowe pole `Group`), więc okno niczego tu nie zgaduje. To samo dobieranie działa w `-Only`, niezależnie od tego, kto go wywołuje.

- **Przeciągnięcie plików wczytuje tylko te pliki.** Dotąd upuszczenie pojedynczego zdjęcia otwierało cały jego folder. Teraz na listę trafia dokładnie to, co wskazano — zaznaczenie trzech zdjęć nie ma powodu otwierać tabeli na tysiąc wierszy. Pole „Folder" pokazuje wtedy podsumowanie, a ręczne wpisanie ścieżki wraca do zwykłego trybu.

  Działa tak samo po przeciągnięciu zaznaczenia na `PhotoRename-GUI.cmd`. Ścieżki idą tam pozycyjnie, bez `-Path`: przy nazwanym parametrze PowerShell związałby tylko pierwszą z nich, a resztę odrzucił jako nadmiarową.

## 1.2.0 — 2026-09-11

### Dodane

- **Nazwa urządzenia w nazwach filmów.** Dotąd znacznik `%m` w plikach mp4 był pusty i znikał razem z separatorem, bo mp4 nie ma EXIF-u. Model leży tam w atomach kontenera i narzędzie czyta go teraz z czterech miejsc: `moov/udta/©mod` (standard QuickTime), `moov/udta/smta/mdln` (Samsung), oraz list `keys`/`ilst` w `moov/udta/meta` i `moov/meta` — stamtąd biorą się klucze `com.android.model` (Android, w tym Pixel) i `com.apple.quicktime.model` (iOS). Brane są wszystkie klucze kończące się na `.model`, a producent z `.make`/`.manufacturer`, więc działa to też dla marek, których nie miałem do przetestowania.

  Sprawdzone na dwóch prawdziwych filmach: Pixel 10 Pro → `Pixel_10_Pro`, Galaxy A54 5G → `SM-A546B`. Oba człony są **identyczne jak w nazwach zdjęć z tych telefonów**, o co w tym chodziło.

  Pole `auth` w plikach Samsunga zawiera ładniejsze `Galaxy A54 5G`, ale jest to pole autora i w innych plikach może zawierać cokolwiek — dlatego nie jest używane.

> **Uwaga przy aktualizacji.** Filmy przemianowane starszą wersją dostaną teraz nowe nazwy z dodanym członem modelu, więc ponowne uruchomienie na takim folderze pokaże je jako do zmiany. Zdjęć to nie dotyczy. Stare nazwy odtworzysz przez `-Undo` z pliku dziennika sprzed aktualizacji.

### Poprawione

- W wydruku `-Inspect` linia „aparat" nie zaczyna się już spacją, gdy plik podaje model bez producenta.

## 1.1.3 — 2026-09-08

### Przyspieszone

Trzy zmiany w warstwie PowerShella, wybrane na podstawie profilowania. Zmierzone naprzemiennym A/B na 915 zdjęciach: **mediana 2222 ms → 1562 ms**, czyli 29,7%.

- **Jedno wylistowanie katalogu zamiast `Test-Path` na każdą kandydującą nazwę.** 185 ms → 11 ms na 915 plikach. Kolizje rozstrzygamy przed jakąkolwiek zmianą nazw, więc zbiór nie ma jak się zdezaktualizować.
- **`New-Object` zamienione na `::new()`** wszędzie. 109 ms → 7 ms na 915 alokacjach, czyli 15×.
- **`Join-Path` i `Split-Path` zamienione na statyczne `[System.IO.Path]`** w ścieżkach wywoływanych na plik. Każdy cmdlet to pełne wywołanie potoku; metoda statyczna jest ok. 6× tańsza.

Razem od 1.1.1: **6771 ms → 1562 ms**, czyli 4,3×.

### Rozważone i odrzucone

- **Pamięć wyników wyszukiwania strefy po zaokrąglonych współrzędnych.** Zmierzyłem: 903 zdjęcia z GPS-em mieszczą się w 207 komórkach po 0,001° (redukcja 4,4×) albo 64 komórkach po 0,01° (14×). Ale krawędź granicy strefy może przebiegać wnętrzem komórki, więc cache dodałby do ~111 m (albo ~1,1 km) niepewności przy granicach — czyli podwoiłby błąd, który już wynika z przycięcia granic do siatki. Za oszczędność ok. 150 ms (4% czasu) to zły interes w narzędziu, którego atutem jest poprawność. Cache na dosłownych współrzędnych daje redukcję tylko 1,3× (695 unikalnych na 903), więc nie ma sensu.

## 1.1.2 — 2026-09-08

### Naprawione

- **Pasek postępu zjadał 62% czasu działania.** `Write-Progress` był wywoływany w każdej iteracji, a jedno wywołanie odrysowuje pasek w konsoli i kosztuje ok. 4,5 ms. Przy 915 zdjęciach dawało to **4,2 s z 6,8 s** — więcej niż samo czytanie EXIF-u, które zajmuje ok. 0,55 s. Teraz pasek odświeża się najwyżej 40 razy na przebieg.

  Zmierzone na 915 zdjęciach: **6771 ms → 2446 ms**, czyli 2,8×. Wynik identyczny (915 do zmiany, 0 pominiętych). Okno dostaje 42 rekordy postępu zamiast 916 i pasek nadal idzie płynnie.

## 1.1.1 — 2026-09-08

Dwie poprawki znalezione przy weryfikacji obsługi czasu letniego. Obie dotyczyły warstwy PowerShella — silnik przeliczania czasu w `PhotoTime.cs` był poprawny.

### Naprawione

- **Znacznik `%z` wypisywał błędną godzinę dla stref niepełnogodzinnych.** PowerShell przy rzutowaniu `[int]` **zaokrągla**, nie obcina, więc `[int](20700 / 3600)` dawało `6` zamiast `5` i Katmandu `+05:45` trafiało do nazwy jako `+0645`. Dotyczyło każdej strefy o niepełnej godzinie: Indie `+05:30`, Nepal `+05:45`, Iran `+03:30`, Nowa Fundlandia `-03:30`, Lord Howe `+10:30`, Chatham `+12:45`. Poprawka: `[Math]::Floor`.

  Nie dotyczyło domyślnego formatu (nie ma w nim `%z`), kolumny „UTC" w raporcie (liczonej w C# dzieleniem całkowitym) ani samego przeliczania czasu.

- **Przy cofnięciu zegara kolejność sufiksów kolizyjnych mogła się odwrócić.** Godzina 02:00–02:59 występuje wtedy dwa razy i oba wystąpienia mają identyczny czas lokalny. Rozstrzygnięcie kolizji szło po czasie lokalnym, a dalej po nazwie pliku — czyli losowo. Późniejsze zdjęcie mogło dostać czystą nazwę, a wcześniejsze sufiks `_1`. Poprawka: sortowanie po momencie w UTC z dokładnością do milisekundy.

  Dotyczyło tylko formatów bez `%u`; w domyślnym człon UTC i tak wymusza prawidłową kolejność.

### Dodane do zestawu testowego

- para zdjęć z godziny występującej dwa razy (`IMG_21`, `IMG_22`) — przypadek, który wykrył drugi błąd
- zdjęcie ze strefy niepełnogodzinnej `Asia/Kolkata +05:30` (`IMG_23`) do sprawdzania `%z`

### Zweryfikowane

19 sprawdzeń obsługi czasu letniego względem reguł znanych z góry, wszystkie zgodne: moment przejścia co do sekundy w obie strony (UE), półkula południowa (Sydney), 30-minutowy czas letni (Lord Howe), strefa która zniosła DST (Iran, przed i po 2022), strefy bez DST i niepełnogodzinne.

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
