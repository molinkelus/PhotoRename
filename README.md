# PhotoRename 1.3.0

Zmiana nazw zdjęć na datę i godzinę wykonania **w strefie czasowej miejsca, w którym zdjęcie powstało** — strefa jest wyznaczana ze współrzędnych GPS zapisanych w pliku.

Działa na Windows, bez żadnych instalacji. Skopiuj folder i uruchom.

Wersja: `.\Rename-Photos.ps1 -Version` albo pasek tytułu okna. Historia zmian i zasady numeracji: [CHANGELOG.md](CHANGELOG.md).

Kod na licencji [MIT](LICENSE). Plik `tzdata.bin` to zbiór danych pochodny od zewnętrznych źródeł na innych licencjach — szczegóły w [NOTICE.md](NOTICE.md).

---

## Okno (GUI)

Jeśli nie chcesz pisać w konsoli, kliknij dwukrotnie:

```
PhotoRename-GUI.cmd
```

Na ten plik — albo na otwarte okno — można też **przeciągnąć folder ze zdjęciami lub zaznaczone pliki**.

W oknie: wybór folderu, checkboxy podfoldery/filmy, lista gotowych formatów (plus pole na własny), prefiks, sufiks i strefa odniesienia z podpowiadaniem. Środek zajmuje sortowalna tabela podglądu — pole wyboru, stan, stara nazwa, nowa nazwa, strefa, offset, źródło czasu i uwagi. Na dole pasek postępu, przyciski (**Podgląd**, **Zmień nazwy** z potwierdzeniem, **Cofnij z logu**, **Zaznacz wszystkie**) i przełącznik widoku.

**Tabela wypełnia się sama, gdy wskażesz folder** — przyciskiem, przeciągnięciem na okno albo przeciągnięciem na `PhotoRename-GUI.cmd`. Klikanie „Podgląd" jest potrzebne tylko po zmianie ustawień.

### Co trafia na listę

Przeciągnięcie **folderu** wczytuje jego zawartość. Przeciągnięcie **plików** wczytuje dokładnie te pliki i nic więcej — zaznaczenie trzech zdjęć nie ma powodu otwierać tabeli na tysiąc wierszy. Pole „Folder" pokazuje wtedy podsumowanie w rodzaju `3 wskazanych plikow z D:\Wakacje`; wpisanie czegokolwiek w to pole ręcznie kasuje listę i wraca do zwykłej ścieżki.

Działa to tak samo po przeciągnięciu zaznaczenia na `PhotoRename-GUI.cmd`.

### Zaznaczanie plików do zmiany

Pierwsza kolumna tabeli to **pole wyboru**. Po wczytaniu folderu nie jest zaznaczone nic — zmiana nazw to operacja na dysku, więc wymaga wskazania, czego ma dotyczyć. Przycisk **Zaznacz wszystkie** zaznacza wszystko jednym kliknięciem i zamienia się wtedy w **Odznacz wszystkie**. Przy wybieraniu większej liczby plików zaznacz wiersze myszką (Shift, Ctrl) i naciśnij **spację** — przełączy je wszystkie naraz.

Przycisk **Zmień nazwy** pokazuje w nawiasie liczbę zaznaczonych plików i jest nieaktywny, dopóki nic nie jest zaznaczone. Zaznaczać da się wyłącznie wiersze `do zmiany`; po wykonaniu zmiany pola wyboru gasną do czasu ponownego podglądu.

**Pliki o wspólnej nazwie bazowej zaznaczają się razem.** Kliknięcie `IMG_1.jpg` zaznacza też `IMG_1.dng`, bo obie te nazwy muszą pozostać takie same — inaczej para przestałaby być parą. Grupy wyznacza silnik i podaje je w wyniku, więc okno niczego tu nie zgaduje.

Zaznaczenie **nie zmienia wyliczonych nazw**. Skanowany jest cały wskazany zbiór, a zawężenie działa dopiero przy samej zmianie nazw (parametr `-Only`). Gdyby zamiast tego zawęzić wejście, kolizje rozstrzygnęłyby się w mniejszym zbiorze: plik, który w podglądzie dostał `_1`, bo ktoś inny zajął czystą nazwę, po zaznaczeniu w pojedynkę dostałby nazwę bez `_1` — czyli inną niż pokazana.

Na czas skanowania przycisk „Podgląd" zmienia się w **„Przerwij"**. Skoro skanowanie startuje samo, musi być jak je zatrzymać — upuszczenie folderu z 50 tysiącami zdjęć nie powinno wiązać rąk na kilka minut.

Przerwać można **tylko podgląd**, bo on jedynie czyta pliki. Zmiany nazw i cofania nie da się przerwać celowo: log do cofnięcia zapisuje się po zakończeniu, więc przerwanie w połowie zostawiłoby przemianowane pliki bez ścieżki powrotu.

### Kolumna „Stan"

Tabela pokazuje **wszystkie** pliki w folderze, nie tylko te do przemianowania:

| Stan | Tło | Znaczenie |
|---|---|---|
| `do zmiany` | brak | nazwa nie zgadza się z EXIF-em, zostanie zmieniona |
| `bez zmian` | zielone | nazwa już jest poprawna — nic się z nim nie stanie |
| `pominiety` | żółte | nie da się ustalić nazwy; powód w kolumnie „Uwagi" |

Dzięki temu otwarcie gotowego folderu daje **potwierdzenie**, że wszystkie pliki się zgadzają, a nie pustą tabelę wyglądającą jak awaria. To zarazem tryb weryfikacji archiwum: jeśli po latach jakiś plik zostanie ręcznie przemianowany albo wrzucony z innego źródła, wyskoczy jako `do zmiany` wśród zielonych.

Stan jest zwykłą kolumną tekstową, więc daje się sortować kliknięciem nagłówka i działa też, gdy kolorów nie widać. Kolor jest tylko dodatkiem.

Przełącznik **Pokaż tylko pliki do zmiany** ogranicza widok do tego, co faktycznie zostanie zmienione. Przełączenie nie uruchamia skanowania od nowa — przerysowuje tabelę z zapamiętanego wyniku.

Przełącznik ukrywa tylko wiersze, których i tak nie da się zaznaczyć, więc nie gubi zaznaczenia.

### Podejrzenie zdjęcia

**Dwuklik na wierszu** otwiera plik w domyślnej przeglądarce zdjęć. Działa dla każdego stanu — także dla pominiętych, co pomaga sprawdzić, czemu narzędzie nie umiało ich nazwać.

Ścieżka jest rozwiązywana z uwzględnieniem tego, co faktycznie leży na dysku: w podglądzie plik jest jeszcze pod starą nazwą, a po zatwierdzeniu już pod nową. Gdyby plik zniknął (przeniesiony poza narzędziem), pojawi się komunikat z propozycją odświeżenia listy.

Skanowanie leci w osobnym runspace, więc okno nie zamarza — przy 2000 plików pasek postępu idzie na bieżąco.

Okno nie zawiera żadnej logiki nazewnictwa. Uruchamia `Rename-Photos.ps1` z przełącznikiem `-PassThru` i tylko wyświetla zwrócone obiekty, więc nie ma dwóch kopii silnika, które mogłyby się rozjechać.

---

## Szybki start (konsola)

```powershell
cd C:\CLAUDE\PhotoRename
.\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse
```

To tylko **podgląd** — pokazuje tabelę „stara nazwa → nowa nazwa" i niczego nie rusza.

Domyślna nazwa wygląda tak:

```
20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg
└──── UTC + ms ────┘ └─ czas lokalny ─┘ └── model ──┘
```

Pierwszy człon to czas UTC — gwarantuje, że sortowanie po nazwie jest zgodne z chronologią, także gdy zdjęcia pochodzą z kilku stref czasowych. Drugi to czas lokalny miejsca, w którym zdjęcie powstało. Offsetu nie ma w nazwie, bo jest różnicą tych dwóch. Szczegóły i alternatywy: [Format nazwy](#format-nazwy) oraz [Wycieczka przez kilka stref](#wycieczka-przez-kilka-stref-kolejność-chronologiczna).

Krótkie nazwy z samym czasem lokalnym: `-Format 'yyyyMMdd_HHmmss'`.

Gdy wynik wygląda dobrze:

```powershell
.\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse -Commit
```

Zapisze się log, którym można cofnąć całą operację:

```powershell
.\Rename-Photos.ps1 -Undo rename-log-20260907-101500.csv
```

Logi lądują w podfolderze **`logs\`**, a przy cofaniu wystarczy sama nazwa pliku — skrypt szuka go w `logs\`, a potem obok siebie (dla starszego układu). Pełna ścieżka też działa, a `-LogPath` pozwala wskazać własną.

### Gdy PowerShell odmawia uruchomienia skryptu

> `Rename-Photos.ps1 cannot be loaded because running scripts is disabled on this system`

Świeży Windows ma politykę wykonywania skryptów ustawioną na `Restricted`. Dwie drogi:

**A. Launcher — nie zmienia żadnych ustawień systemu.** Użyj `Zmien-Nazwy.cmd` zamiast `.ps1`, z tymi samymi parametrami:

```
Zmien-Nazwy.cmd -Path D:\Zdjecia -Recurse
Zmien-Nazwy.cmd -Path D:\Zdjecia -Recurse -Commit
```

**B. Zezwól na własne skrypty raz na zawsze.** Nie wymaga uprawnień administratora:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

`RemoteSigned` przepuszcza skrypty utworzone lokalnie, a od pobranych z internetu nadal wymaga podpisu — czyli to najmniejsze potrzebne poluzowanie. Sprawdzenie stanu: `Get-ExecutionPolicy -List`.

Jeśli chcesz odblokować tylko na czas jednego okna PowerShella: `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`.

Uwaga: jeśli skopiujesz folder z internetu albo z maila, pliki dostaną znacznik strefy i `RemoteSigned` je zablokuje. Wtedy albo użyj launchera, albo zdejmij znacznik: `Get-ChildItem C:\CLAUDE\PhotoRename -Recurse | Unblock-File`.

### Ścieżka z końcowym backslashem

> `Test-Path : Illegal characters in path.`

Ścieżka w cudzysłowach kończąca się backslashem — `-Path 'D:\Zdjecia\'` — to znana pułapka Windowsa: końcowy `\` eskejpuje cudzysłów, więc odbiorca sklei argumenty w jeden. Launcher i skrypt to teraz rozpoznają i naprawiają, ale najprościej po prostu nie pisać końcowego backslasha:

```powershell
.\Zmien-Nazwy.cmd -Path 'D:\Zdjecia' -Recurse
```

(Tab w PowerShellu przy dopełnianiu nazwy folderu dokłada ten backslash sam — warto go skasować.)

---

## Na czym polega problem ze strefami

Telefon zapisuje w zdjęciu **wskazanie swojego zegara** (`DateTimeOriginal`) — czyli czas lokalny tej strefy, na którą zegar był ustawiony. Jeśli poleciałeś do Tokio, a telefon miał wyłączone automatyczne ustawianie strefy, zdjęcie z Tokio ma w EXIF-ie godzinę warszawską. Zwykłe narzędzia do zmiany nazw wpiszą tę błędną godzinę do nazwy pliku.

To narzędzie robi inaczej:

1. **Ustala moment wykonania w UTC** — z `DateTimeOriginal` minus przesunięcie zegara aparatu (tag `OffsetTimeOriginal`, a gdy go nie ma, z różnicy między `DateTimeOriginal` a czasem GPS).
2. **Ustala strefę z współrzędnych** — sprawdza, w którym wielokącie granic stref czasowych leży punkt, i dostaje nazwę IANA, np. `Asia/Tokyo`.
3. **Przelicza UTC na czas lokalny tej strefy** — z uwzględnieniem czasu letniego obowiązującego w tym konkretnym dniu.

Przykład: zdjęcie z Tokio, zegar telefonu na czasie warszawskim (`14:32:05 +02:00`) → UTC `12:32:05` → Tokio to `+09:00` → nazwa **`20260715_123205000Z-20260715_213205-Pixel_10_Pro.jpg`**, czyli `21:32:05` czasu tokijskiego.

### Dlaczego czas GPS nie jest brany bezpośrednio

`GPSDateStamp` / `GPSTimeStamp` to czas **ostatniego namiaru satelitarnego**, który może być o kilka sekund lub minut starszy niż samo zdjęcie. Dokładny czas migawki jest w `DateTimeOriginal`. Dlatego czas GPS służy tylko do wyliczenia, na jakie przesunięcie UTC był ustawiony zegar aparatu (zaokrąglone do 15 minut — wszystkie strefy świata są wielokrotnością 15 minut), a sekundy bierzemy z `DateTimeOriginal`.

---

## Wycieczka przez kilka stref: kolejność chronologiczna

Jeśli w folderze są zdjęcia z dwóch stref czasowych, **nazwy z czasem lokalnym miejsca nie posortują się chronologicznie**. To nie usterka, a nieunikniona konsekwencja: przy przejściu z Grecji (`Europe/Athens`, UTC+3) do Albanii (`Europe/Tirane`, UTC+2) czas lokalny cofa się o godzinę, więc zdjęcie zrobione później dostaje nazwę wcześniejszą.

Ta sama chwila, 12:00 UTC, to 15:00 w Grecji i 14:00 w Albanii.

Są trzy wyjścia. Pierwsze daje jedno i drugie naraz i jest zalecane.

### A. Czas UTC na początku nazwy — znacznik `%u` (domyślne)

To jest domyślny format, więc nie trzeba nic podawać:

```powershell
.\Rename-Photos.ps1 -Path D:\Wycieczka -Recurse
```

```
20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg
└──── UTC + ms ────┘ └─ czas lokalny ─┘ └── model ──┘
```

Pierwszy człon to UTC z milisekundami — jedna globalna oś czasu, bez skoków na granicach stref i bez cofania przy zmianie czasu. Sortowanie po nazwie jest **tożsame** z porządkiem chronologicznym, zawsze. Drugi człon niesie czas lokalny miejsca wykonania, trzeci — model urządzenia.

Offsetu w nazwie nie ma, bo byłby redundantny: skoro widzisz UTC i czas lokalny, offset jest ich różnicą. Gdybyś jednak chciał go wprost, dodaj `%z`: `-Format '%u-yyyyMMdd_HHmmss(%z)'` → `...070725(+0300)`. Nawiasy warto zachować — bez nich ujemny offset (`-0200`) zlewa się z myślnikiem separatora.

Zalety, których nie mają dwa pozostałe warianty:

- **prawdziwy czas lokalny miejsca** zostaje w nazwie — nic nie jest przeliczane na obcą strefę
- **stabilne** — nazwa zależy tylko od EXIF-u, więc dosypanie zdjęć niczego nie przenumeruje, a ponowne uruchomienie nie zmienia nic
- **milisekundy usuwają kolizje** — żadnych sufiksów `_1` przy seriach zdjęć

Cena to długość nazwy (52 znaki dla Pixela) i dwa podobne stemple obok siebie — dlatego pierwszy kończy się literą `Z`, żeby było widać, który jest który.

Sprawdzone na 380 zdjęciach z wycieczki Grecja–Albania: 0 miejsc łamiących chronologię (było 6) i 0 sufiksów kolizyjnych (było 48).

Pierwszy człon liczy się z EXIF-u jako `DateTimeOriginal` − `OffsetTimeOriginal` + `SubSecTimeOriginal`, więc działa niezależnie od obecnej nazwy pliku i od producenta aparatu. Na plikach z Pixela odtwarza dokładnie stempel, który telefon wpisał w oryginalną nazwę `PXL_...` (Pixel nazywa pliki czasem UTC) — zweryfikowane na 380 z 380 plików co do milisekundy.

**Zdjęcia, których nie da się umieścić na osi UTC** (brak GPS-u i brak tagu `OffsetTimeOriginal`) są przy `%u` pomijane i wypisane w sekcji „Pominiete" — bo pierwszy człon musiałby kłamać. Bez `%u` są nazywane normalnie, z `DateTimeOriginal` wprost.

### B. Jedna strefa odniesienia — `-ReferenceZone`

Wszystkie nazwy w jednej strefie, np. tej, w której wycieczka się zaczęła. Człon UTC jest tu niepotrzebny — strefa odniesienia sama zapewnia kolejność — więc format skracamy:

```powershell
.\Rename-Photos.ps1 -Path D:\Wycieczka -Recurse -Format 'yyyyMMdd_HHmmss' -ReferenceZone 'Europe/Athens'
```

| Plik | Miejsce | Nazwa |
|---|---|---|
| 09:40 UTC | Grecja | `20260819_124000.jpg` |
| 10:00 UTC | Albania | `20260819_130000.jpg` |
| 10:20 UTC | Albania | `20260819_132000.jpg` |

Kolejność zawsze poprawna, bez kolizji nazw, i **stabilna** — dosypanie zdjęć później niczego nie przenumeruje. Kolumna „Miejsce" w raporcie nadal pokazuje, gdzie zdjęcie faktycznie powstało, a `-Inspect` wypisuje obie strefy.

Cenę widać w nazwie albańskiego zdjęcia: `13:00` to czas ateński, na miejscu było `12:00`. Przy Grecji i Albanii rozjazd to godzina — w praktyce niewiele.

Sensowne strefy odniesienia: ta, gdzie wycieczka się zaczęła, albo Twoja domowa (`Europe/Warsaw`). Zdjęcia bez GPS-u, ale z tagiem `OffsetTimeOriginal`, też są przeliczane, więc cały folder wychodzi spójny.

### C. Numer porządkowy — `-Sequence`

Zachowuje czas lokalny miejsca, a kolejność wymusza numerem nadanym według czasu UTC. Człon UTC jest tu zbędny, więc format skracamy:

```powershell
.\Rename-Photos.ps1 -Path D:\Wycieczka -Recurse -Format 'yyyyMMdd_HHmmss' -Sequence
```

| Plik | Miejsce | Nazwa |
|---|---|---|
| 09:40 UTC | Grecja | `0006_20260819_124000.jpg` |
| 10:00 UTC | Albania | `0007_20260819_120000.jpg` |
| 10:20 UTC | Albania | `0008_20260819_122000.jpg` |

Nazwa mówi prawdę o czasie lokalnym i sortuje się chronologicznie. Numeracja usuwa też kolizje nazw.

Minus: numeracja jest liczona dla przetwarzanego zbioru, więc **dosypanie zdjęć i ponowne uruchomienie przenumeruje wszystko od nowa**. Do zamkniętego folderu z wycieczki nadaje się dobrze, do rosnącej biblioteki nie. Skrypt ostrzega o tym przy każdym użyciu.

Szerokość numeru to liczba cyfr potrzebna dla zbioru, minimum 4.

### Którego użyć

**A** (`%u`) — format domyślny. Jedyny, który daje i prawdziwy czas lokalny, i chronologię, i stabilność. Bierz go, chyba że długie nazwy Ci przeszkadzają.

**B** (`-ReferenceZone`, razem z `-Format 'yyyyMMdd_HHmmss'`) — gdy chcesz krótkie, czyste nazwy z jedną datą i godziną, i akceptujesz, że część zdjęć pokaże godzinę z obcej strefy. Wybierz strefę, w której masz najwięcej zdjęć — wtedy najmniej plików zmieni nazwę.

**C** (`-Sequence`) — dziś już rzadko potrzebny; `%u` robi to samo, tylko bez przenumerowywania. Ma sens, jeśli zależy Ci na krótkim numerze zamiast pełnego stempla UTC, a folder jest zamknięty.

Łączenie ich nie ma sensu — każdy sam zapewnia kolejność.

---

## Obsługiwane pliki

| Format | Skąd czas | Skąd współrzędne | Skąd model |
|---|---|---|---|
| JPG / JPEG | EXIF | EXIF GPS | tag `Model` |
| HEIC / HEIF | EXIF w kontenerze ISO-BMFF | EXIF GPS | tag `Model` |
| DNG / TIF / TIFF | EXIF | EXIF GPS | tag `Model` |
| MP4 / MOV / 3GP (`-IncludeVideo`) | atom `mvhd` (czas UTC) | atom `©xyz` (ISO 6709) | atomy `meta`, `©mod`, `smta/mdln` |

Pixel 10 Pro domyślnie zapisuje JPEG z tagiem `OffsetTimeOriginal` i pełnym GPS-em, czyli najlepszy możliwy przypadek. Zdjęcia ruchome (motion photos) są w tym telefonie jednym plikiem JPEG, więc nie ma osobnych plików `.MP4` do dowiązania.

Filmy są domyślnie **pominięte** — dodaj `-IncludeVideo`. Film bez współrzędnych GPS zostaje pominięty, bo `mvhd` podaje czas UTC i bez lokalizacji nie wiadomo, jaki czas lokalny zastosować. Nazwa urządzenia jest czytana z atomów kontenera — szczegóły w sekcji [Model aparatu w nazwie](#model-aparatu-w-nazwie).

---

## Gdy w pliku brakuje danych

Tryb `Auto` (domyślny) schodzi po kolei:

| Sytuacja | Co robi | Etykieta w kolumnie „Zrodlo" |
|---|---|---|
| są współrzędne + przesunięcie zegara | strefa z GPS, przeliczenie na czas lokalny | `GPS-zone/OffsetTimeOriginal` |
| są współrzędne, brak tagu przesunięcia, jest czas GPS | przesunięcie wyliczone z różnicy | `GPS-zone/DateTimeOriginal-GPS` |
| są współrzędne, nic więcej | przyjmuje, że zegar był już w tej strefie (z uwagą w raporcie) | `GPS-zone` |
| brak współrzędnych, jest `OffsetTimeOriginal` | czas z zegara aparatu bez zmian | `ExifOffset` |
| brak jednego i drugiego | `DateTimeOriginal` dosłownie | `LocalAsIs` |
| brak daty wykonania | plik pominięty, wypisany w sekcji „Pominiete" | — |

Każdy przypadek inny niż pierwszy jest wypisywany w sekcji **Uwagi**, więc widać, czego narzędzie nie było pewne.

Żeby przetworzyć tylko zdjęcia, w których strefa naprawdę wynika z GPS-u, i pominąć resztę:

```powershell
.\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse -TimeSource Gps
```

---

## Sprawdzanie pojedynczego pliku

```powershell
.\Rename-Photos.ps1 -Path D:\Zdjecia\PXL_20260715_123205123.jpg -Inspect
```

```
  format         : JPEG
  aparat         : Google Pixel 10 Pro
  wspolrzedne    : 35.676200, 139.650300
  strefa z GPS   : Asia/Tokyo
  zegar aparatu  : UTC+02:00
  czas lokalny   : 2026-07-15 21:32:05 +09:00
  zrodlo czasu   : GPS-zone/OffsetTimeOriginal
  nowa nazwa     : 20260715_213205.jpg
  uwaga          : zegar aparatu byl na +02:00, a miejsce ma +09:00
```

---

## Format nazwy

Domyślnie `%u-yyyyMMdd_HHmmss-%m` → `20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg`

Krócej, samym czasem lokalnym → `-Format 'yyyyMMdd_HHmmss'` → `20260819_150007.jpg`

### Model aparatu w nazwie

Ostatni człon domyślnej nazwy to znacznik `%m` — tag `Model` z EXIF-u, ze spacjami zamienionymi na podkreślnik, żeby myślnik pozostał wyłącznie separatorem członów:

| `Model` w EXIF | W nazwie |
|---|---|
| `Pixel 10 Pro` | `Pixel_10_Pro` |
| `Canon EOS 5D Mark IV` | `Canon_EOS_5D_Mark_IV` |
| `ILCE-7M3` | `ILCE-7M3` |

Znaki zabronione w nazwach plików są usuwane. Gdy w pliku nie ma nazwy urządzenia, znacznik znika **razem z poprzedzającym separatorem**, więc nazwa nie kończy się wiszącym myślnikiem: `20260715_123205000Z-20260715_213205.mp4`.

**W filmach model nie leży w EXIF-ie**, bo mp4 go nie ma. Narzędzie przegląda więc cztery miejsca w kontenerze, w tej kolejności:

| Źródło | Kto tak zapisuje | Przykład |
|---|---|---|
| `moov/udta/©mod` | standard QuickTime | `iPhone 15 Pro` |
| `moov/udta/smta/mdln` | Samsung | `SM-A546B` |
| `moov/udta/meta` → klucz `com.android.model` | Android, w tym Pixel | `Pixel 10 Pro` |
| `moov/meta` → klucz `com.apple.quicktime.model` | iOS | `iPhone 15 Pro` |

Dwa ostatnie to lista `keys` z nazwami kluczy i lista `ilst` z wartościami, powiązane numerem porządkowym. Brane są klucze kończące się na `.model` (oraz `.make`/`.manufacturer` dla producenta), więc działa to też dla producentów, których nie widziałem na oczy.

Dzięki temu film i zdjęcie z tego samego telefonu dostają **ten sam człon nazwy** — Pixel `Pixel_10_Pro`, Samsung `SM-A546B`. Pole `auth` w plikach Samsunga zawiera co prawda ładniejsze `Galaxy A54 5G`, ale jest to pole autora, które w innych plikach może zawierać cokolwiek, więc nie jest używane.

Bez modelu w nazwie: `-Format '%u-yyyyMMdd_HHmmss'`.

### Stały prefiks lub sufiks

Niezależnie od formatu można dokleić własny tekst:

```powershell
# 20260819_040725644Z-20260819_070725-Pixel_10_Pro-Grecja.jpg
.\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse -Suffix '-Grecja'

# Wakacje-20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg
.\Rename-Photos.ps1 -Path D:\Zdjecia -Recurse -Prefix 'Wakacje-'
```

Separator (`-` czy `_`) wpisujesz sam — tekst jest wstawiany dosłownie.

**Nie wpisuj takiego tekstu do `-Format`.** W formacie daty litery są specyfikatorami, więc `-Format 'yyyyMMdd_HHmmss_FOTO'` dałoby `20260819_150007_OTO` (`F` to części sekundy), a `_DATA` zgubiłoby `t` (oznaczenie AM/PM). `-Prefix` i `-Suffix` są doklejane już po sformatowaniu daty, więc dowolny tekst przechodzi bez zmian. Znaki zabronione w nazwach plików (`\ / : * ? " < > |`) są odrzucane od razu z komunikatem.

Przy kolizji licznik trafia na sam koniec, po sufiksie — choć przy domyślnym formacie kolizje nie występują, bo milisekundy w członie UTC czynią nazwę unikalną.

### Własny format daty

`-Format` przyjmuje [format daty .NET](https://learn.microsoft.com/dotnet/standard/base-types/custom-date-and-time-format-strings) plus dwa własne znaczniki:

| Znacznik | Znaczenie | Przykład |
|---|---|---|
| `%u` | czas UTC z milisekundami i literą `Z` | `20260819_040725644Z` |
| `%m` | model urządzenia (EXIF, a w filmach atomy kontenera) | `Pixel_10_Pro` |
| `%z` | przesunięcie strefy | `+0900` |
| `%Z` | nazwa strefy IANA (`/` zamienione na `-`) | `Asia-Tokyo` |

Sam format opisuje czas lokalny; `%u` jest jedynym sposobem na nazwy sortujące się chronologicznie przy zdjęciach z kilku stref — patrz sekcja o wycieczce wyżej.

```powershell
# 20260715_213205_+0900_Asia-Tokyo.jpg
-Format 'yyyyMMdd_HHmmss_%z_%Z'

# 2026-07-15_21-32-05.jpg
-Format 'yyyy-MM-dd_HH-mm-ss'

# z subsekundami z tagu SubSecTimeOriginal: 20260715_213205_123.jpg
-Format 'yyyyMMdd_HHmmss_fff'

# z prefiksem
-Format 'IMG_yyyyMMdd_HHmmss'
```

---

## Zachowanie przy zmianie nazw

- **Nic bez `-Commit`.** Domyślnie tylko podgląd.
- **Nigdy nie nadpisuje.** Gdy nazwa jest zajęta, dopisuje `_1`, `_2`, …
- **Pliki parami dostają tę samą nazwę.** `IMG_1.dng` + `IMG_1.jpg` → `20260715_213205.dng` + `20260715_213205.jpg`. Dotyczy też plików `.xmp` i `.aae`. Wyłącznik: `-NoGroupSidecars`. Zdjęcia i filmy nie są ze sobą łączone.
- **Rozpoznaje zamianę i łańcuchy.** Jeśli plik A ma dostać nazwę pliku B, a B nazwę A, robi to przez nazwę tymczasową. Cofanie też.
- **Można uruchamiać wielokrotnie.** Pliki już poprawnie nazwane są zliczane jako „Nazwa poprawna od razu" i nie są ruszane.
- **Zmienia tylko nazwy.** Nie przenosi plików między folderami i nie modyfikuje ich zawartości ani EXIF-u.

---

## Wydajność

Około **8 ms na plik** (2000 plików ≈ 16 s). Dominuje koszt otwarcia pliku i skanowania przez antywirusa — wyszukanie strefy z geometrii zajmuje 0,1–0,3 ms. Start skryptu to ok. 0,2 s.

---

## Co jest w folderze

| Plik | Rola |
|---|---|
| `Rename-Photos.ps1` | silnik i interfejs konsolowy |
| `PhotoRename-GUI.ps1` | okno; uruchamia silnik z `-PassThru` i wyświetla wynik |
| `PhotoRename-GUI.cmd` | uruchamia okno w trybie STA, z pominięciem polityki skryptów |
| `Zmien-Nazwy.cmd` | launcher omijający politykę wykonywania skryptów; przekazuje parametry dalej |
| `PhotoTime.cs` | biblioteka: czytanie EXIF, geometria stref, przeliczanie czasu |
| `PhotoTime.dll` | skompilowana wersja powyższego, tworzona automatycznie przy pierwszym uruchomieniu |
| `tzdata.bin` | granice stref czasowych + reguły czasu letniego (2,8 MB) |
| `VERSION` | numer wersji — jedyne miejsce, w którym się go podnosi |
| `LICENSE` | licencja MIT — obejmuje kod |
| `NOTICE.md` | pochodzenie i licencje danych w `tzdata.bin` |
| `CHANGELOG.md` | historia zmian i zasady numeracji |
| `logs` | logi do cofania, jeden plik na wykonaną zmianę nazw |
| `build/Update-TzData.ps1` | przebudowa `tzdata.bin` ze świeżych źródeł |
| `build/TzBuild.cs` | konwerter danych źródłowych na `tzdata.bin` |
| `build/TestGen.cs` | generator plików testowych z kontrolowanym EXIF-em |
| `build/TripGen.cs` | generator zestawu „wycieczka przez dwie strefy czasowe" |

`PhotoTime.dll` jest kompilowany przy pierwszym uruchomieniu przez kompilator C# wbudowany w .NET Framework (jest w każdym Windowsie od wersji 8). Jeśli folder jest tylko do czytania, skrypt kompiluje w pamięci — działa, tylko każdy start jest o ok. sekundę dłuższy. `PhotoTime.dll` można spokojnie usunąć, odtworzy się sam.

Do przeniesienia na inny komputer wystarczą `Rename-Photos.ps1`, `PhotoTime.cs` i `tzdata.bin` — plus `Zmien-Nazwy.cmd`, jeśli tam też polityka wykonywania skryptów jest domyślna.

---

## Dane stref czasowych

`tzdata.bin` zawiera 304 strefy IANA, 992 wielokąty granic (4,16 mln punktów) i 116 928 przejść czasu — razem 2,8 MB po kompresji.

- **Granice**: [timezone-boundary-builder](https://github.com/evansiroky/timezone-boundary-builder), wariant `with-oceans-1970` (licencja ODbL). „With oceans" oznacza, że każdy punkt na Ziemi ma przypisaną strefę, także na morzu — zdjęcie z pokładu statku też dostanie sensowną nazwę. „1970" oznacza, że zachowane są wszystkie strefy różniące się regułami od 1970 roku.
- **Reguły czasu letniego**: baza IANA tzdata (wersja **2026c**) w postaci spakowanej z pakietu [moment-timezone](https://github.com/moment/moment-timezone) (licencja MIT).

Współrzędne granic są zaokrąglone do 0,001 stopnia (ok. 111 m). Ma to znaczenie tylko dla zdjęcia zrobionego bliżej niż ok. 100 m od granicy stref.

Reguły czasu nie są brane z Windowsa — Windows używa własnych identyfikatorów stref, a przejście z nazw IANA wymagałoby dodatkowej tablicy mapowania i gubiłoby część stref. Dlatego reguły IANA są w `tzdata.bin` i wynik nie zależy od tego, jak zaktualizowany jest Windows.

### Aktualizacja

Reguły stref zmieniają się kilka razy w roku. Żeby odświeżyć dane:

```powershell
.\build\Update-TzData.ps1
```

Skrypt pobiera oba źródła (ok. 50 MB), przebudowuje `tzdata.bin` i sprząta po sobie. Wymaga internetu.

### Jedna osobliwość: nazwy stref morskich

Na otwartym morzu strefa dostaje nazwę zastępczą. Punkt 40°N 30°W (Atlantyk, na północ od Azorów) pokaże się jako `Atlantic/South_Georgia`. Przesunięcie **jest poprawne** (`-02:00`, morski czas dla tego pasa) — to tylko nazwa reprezentanta, bo wariant „1970" scala strefy o identycznych regułach, a jedyną lądową strefą trwale na `-02:00` jest Georgia Południowa. Dla nazwy pliku liczy się przesunięcie, więc nie ma to wpływu na wynik. Strefy lądowe mają prawidłowe nazwy (`Europe/Warsaw`, `Asia/Tokyo`, `Asia/Kathmandu`).

---

## Wszystkie parametry

| Parametr | Opis |
|---|---|
| `-Path <ścieżki>` | pliki lub foldery; domyślnie bieżący katalog |
| `-Recurse` | wejdź w podfoldery |
| `-Commit` | wykonaj zmianę nazw (bez tego tylko podgląd) |
| `-Only <ścieżki>` | zmień nazwy tylko tym plikom, mimo że przetwarzany jest cały zbiór z `-Path`; używa tego zaznaczanie w oknie |
| `-Inspect` | wypisz wszystko, co udało się odczytać z każdego pliku, i zakończ |
| `-Format <wzór>` | format nazwy; domyślnie `%u-yyyyMMdd_HHmmss-%m` |
| `-Prefix <tekst>` | tekst przed datą, dosłownie, np. `'PXL_'` |
| `-Suffix <tekst>` | tekst po dacie, dosłownie, np. `'_PXL'` |
| `-ReferenceZone <strefa>` | wyraź wszystkie czasy w jednej strefie IANA, np. `'Europe/Athens'` |
| `-Sequence` | dodaj numer porządkowy wg czasu UTC na początku nazwy |
| `-TimeSource <tryb>` | `Auto` (domyślnie), `Gps`, `Exif`, `Local` |
| `-Extension <lista>` | własna lista rozszerzeń, np. `-Extension jpg,dng` |
| `-IncludeVideo` | obejmij też `mp4`, `mov`, `3gp` |
| `-NoGroupSidecars` | nie łącz plików o tej samej nazwie bazowej |
| `-LogPath <plik>` | gdzie zapisać log do cofnięcia |
| `-Undo <plik>` | cofnij zmianę nazw z logu |
| `-PassThru` | zwróć obiekt z wynikiem zamiast raportu tekstowego (używa tego GUI) |
| `-DataFile <plik>` | inna lokalizacja `tzdata.bin` |
| `-Verbose` | pokaż wersję tzdata i czas wczytywania danych |

Pełna pomoc: `Get-Help .\Rename-Photos.ps1 -Full`

---

## Testy

`build/TestGen.cs` generuje 21 plików z kontrolowanym EXIF-em, obejmujących m.in.:

- Warszawa zimą (`+01:00`) i latem (`+02:00`)
- Tokio przy zegarze ustawionym na czas warszawski
- brak tagu `OffsetTimeOriginal` (przesunięcie wyliczone z czasu GPS)
- brak GPS-u; brak GPS-u i przesunięcia
- półkula południowa z czasem letnim w styczniu (Sydney `+11:00`)
- strefy niepełnogodzinne (Katmandu `+05:45`) i `+14:00` (Kiritimati)
- moment zmiany czasu w Polsce: `02:59 +02:00` i pół godziny później `02:29 +01:00`
- kolizje nazw, para `.jpg` + `.dng`, HEIC, MP4 z GPS-em i bez

Kompilacja i uruchomienie generatora:

```powershell
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" -nologo -r:System.Drawing.dll -out:build\TestGen.exe build\TestGen.cs
.\build\TestGen.exe C:\temp\testdata
.\Rename-Photos.ps1 -Path C:\temp\testdata -IncludeVideo -Inspect
```

Generator wypisuje oczekiwany wynik dla każdego pliku, więc wystarczy porównać go z tym, co pokazuje `-Inspect`.
