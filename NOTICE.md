# Data provenance and licenses

The code of this project is under the MIT license — see [LICENSE](LICENSE).

The file **`tzdata.bin`** is not code. It is a data set built from two external
sources, each under its own license. Below is a description of exactly what
comes from them and which conditions come with it.

> I am not a lawyer and this is not legal advice. What follows is a description
> of the sources and their terms, so that they can be met deliberately — or the
> way the tool is distributed changed deliberately.

---

## Time zone boundaries — ODbL 1.0

**Source:** [timezone-boundary-builder](https://github.com/evansiroky/timezone-boundary-builder),
release **2026c**, file `timezones-with-oceans-1970.geojson.zip`

**License:** [Open Data Commons Open Database License (ODbL) 1.0](https://opendatacommons.org/licenses/odbl/1-0/)

This data comes from [OpenStreetMap](https://www.openstreetmap.org/copyright),
© OpenStreetMap contributors, and inherits the ODbL license.

**What that means in practice.** ODbL is a share-alike license for databases.
`tzdata.bin` is a **derivative database** (the boundary coordinates were snapped
to a 0.001° grid, delta-encoded and compressed), so public redistribution carries:

- **attribution** — naming the source and the license, which this file and the
  "Time zone data" section of [README.md](README.md) do
- **share-alike** — the derivative database itself, that is `tzdata.bin`, stays
  under ODbL, regardless of the code being under MIT

The MIT license **does not cover** `tzdata.bin`.

**How to avoid this, if you prefer.** Remove `tzdata.bin` from the repository and
add it to `.gitignore`. The tool rebuilds the file locally through
`build\Update-TzData.ps1`, which downloads the data straight from the sources.
Then you redistribute nobody else's data — at the cost of the tool not working
right after a clone.

---

## Daylight saving rules — IANA tz database

**Source:** the [IANA tz database](https://www.iana.org/time-zones), version
**2026c**, taken in packed form from the
[moment-timezone](https://github.com/moment/moment-timezone) package
(file `data/packed/latest.json`)

**License:** the IANA tzdata database itself is in the **public domain** — as its
own `LICENSE` file states. The `moment-timezone` package, used as a convenient
way of delivering that data, is under the **MIT** license.

There are no share-alike obligations from this side. Attribution here is a matter
of honesty, not a requirement.

---

## What exactly went into `tzdata.bin`

| Item | Count | Source |
|---|---|---|
| IANA time zones | 304 | both sources |
| boundary polygons | 992 | timezone-boundary-builder (ODbL) |
| boundary points | 4,163,464 | timezone-boundary-builder (ODbL) |
| time transitions | 116,928 | IANA tzdata (public domain) |

The script that builds this file from the sources is
[build/TzBuild.cs](build/TzBuild.cs) — it is in the repository, so every
processing step can be checked and repeated.
