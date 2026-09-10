# Pochodzenie danych i licencje

Kod tego projektu jest na licencji MIT — patrz [LICENSE](LICENSE).

Plik **`tzdata.bin`** nie jest kodem. To zbiór danych zbudowany z dwóch
zewnętrznych źródeł, każde na własnej licencji. Poniżej opis, co dokładnie
z nich pochodzi i jakie warunki się z tym wiążą.

> Nie jestem prawnikiem, a to nie jest porada prawna. Poniżej opis źródeł
> i ich warunków, żeby dało się je świadomie spełnić albo świadomie zmienić
> sposób dystrybucji.

---

## Granice stref czasowych — ODbL 1.0

**Źródło:** [timezone-boundary-builder](https://github.com/evansiroky/timezone-boundary-builder),
wydanie **2026c**, plik `timezones-with-oceans-1970.geojson.zip`

**Licencja:** [Open Data Commons Open Database License (ODbL) 1.0](https://opendatacommons.org/licenses/odbl/1-0/)

Dane te pochodzą z [OpenStreetMap](https://www.openstreetmap.org/copyright),
© kontrybutorzy OpenStreetMap, i dziedziczą licencję ODbL.

**Co z tego wynika w praktyce.** ODbL to licencja typu share-alike dla baz
danych. `tzdata.bin` jest **bazą pochodną** (współrzędne granic zostały
przycięte do siatki 0,001°, przekodowane różnicowo i skompresowane), więc przy
publicznej redystrybucji obowiązują:

- **atrybucja** — wskazanie źródła i licencji, co robi ten plik oraz sekcja
  „Dane stref czasowych" w [README.md](README.md)
- **share-alike** — sama baza pochodna, czyli `tzdata.bin`, pozostaje na ODbL,
  niezależnie od tego, że kod jest na MIT

Licencja MIT **nie obejmuje** `tzdata.bin`.

**Jak tego uniknąć, jeśli wolisz.** Usuń `tzdata.bin` z repozytorium i dodaj go
do `.gitignore`. Narzędzie odtworzy plik lokalnie przez `build\Update-TzData.ps1`,
które pobiera dane bezpośrednio ze źródeł. Wtedy nie redystrybuujesz żadnych
cudzych danych — kosztem tego, że po sklonowaniu narzędzie nie działa od razu.

---

## Reguły czasu letniego — IANA tz database

**Źródło:** baza [IANA tz database](https://www.iana.org/time-zones), wersja
**2026c**, pobrana w postaci spakowanej z pakietu
[moment-timezone](https://github.com/moment/moment-timezone)
(plik `data/packed/latest.json`)

**Licencja:** sama baza IANA tzdata jest w **domenie publicznej** — tak stwierdza
plik `LICENSE` w jej dystrybucji. Pakiet `moment-timezone`, użyty jako wygodna
forma dostarczenia tych danych, jest na licencji **MIT**.

Z tej strony nie ma zobowiązań typu share-alike. Atrybucja jest tu kwestią
uczciwości, nie wymogu.

---

## Co dokładnie znalazło się w `tzdata.bin`

| Element | Liczba | Źródło |
|---|---|---|
| strefy czasowe IANA | 304 | oba źródła |
| wielokąty granic | 992 | timezone-boundary-builder (ODbL) |
| punkty granic | 4 163 464 | timezone-boundary-builder (ODbL) |
| przejścia czasu | 116 928 | IANA tzdata (domena publiczna) |

Skrypt, który buduje ten plik ze źródeł, to [build/TzBuild.cs](build/TzBuild.cs) —
jest w repozytorium, więc każdy krok przetworzenia da się sprawdzić i powtórzyć.
