# PhotoRename 1.4.0

Renames photos to the date and time they were taken **in the time zone of the place where they were taken** — the zone is worked out from the GPS coordinates stored in the file.

Runs on Windows with no installation of any kind. Copy the folder and run it.

Version: `.\Rename-Photos.ps1 -Version`, or the window title bar. Change history and numbering rules: [CHANGELOG.md](CHANGELOG.md).

The interface speaks **English and Polish**. There is a language list in the window, and the choice is remembered; without one it follows the Windows display language. `-Language en` or `-Language pl` overrides both.

The code is under the [MIT](LICENSE) license. The file `tzdata.bin` is a data set derived from external sources under different licenses — details in [NOTICE.md](NOTICE.md).

---

## The window (GUI)

If you would rather not type in a console, double-click:

```
PhotoRename-GUI.cmd
```

You can also **drag a folder of photos, or a selection of files, onto that file** — or onto the open window.

The window has: a folder picker, subfolders/videos checkboxes, a list of ready-made formats (plus a field for your own), a prefix, a suffix, a reference zone with auto-complete and a language list. The middle is a sortable preview table — tick box, state, old name, new name, zone, offset, time source and notes. At the bottom there is a progress bar, the buttons (**Preview**, **Rename** with a confirmation, **Undo from log**, **Select all**) and a view switch.

**The table fills itself as soon as you point to a folder** — with the button, by dropping onto the window, or by dropping onto `PhotoRename-GUI.cmd`. Clicking "Preview" is only needed after changing a setting.

### What lands on the list

Dropping a **folder** loads its contents. Dropping **files** loads exactly those files and nothing more — selecting three photos is no reason to open a table of a thousand rows. The "Folder" field then shows a summary such as `3 selected files from D:\Holiday`; typing anything into that field by hand clears the list and goes back to a plain path.

It works the same way when you drop a selection onto `PhotoRename-GUI.cmd`.

### Picking the files to rename

The first column of the table is a **tick box**. After a folder is loaded nothing is ticked — renaming touches the disk, so it has to be told what it applies to. The **Select all** button ticks everything in one click and turns into **Clear all**. When picking a larger number of files, select the rows with the mouse (Shift, Ctrl) and press **space** — that toggles them all at once.

The **Rename** button shows the number of ticked files in brackets and stays disabled until something is ticked. Only rows in state `to rename` can be ticked; once the rename is done the tick boxes go dark until the next preview.

**Files sharing a base name are ticked together.** Clicking `IMG_1.jpg` also ticks `IMG_1.dng`, because both names have to stay the same — otherwise the pair would stop being a pair. The groups are worked out by the engine and returned with the result, so the window guesses nothing here.

Ticking **does not change the computed names**. The whole set you pointed at is scanned, and the narrowing only applies to the rename itself (the `-Only` parameter). Narrowing the input instead would settle collisions within a smaller set: a file that got `_1` in the preview because someone else took the clean name would, if ticked on its own, get the name without `_1` — a different name from the one shown.

While scanning, the "Preview" button turns into **"Stop"**. Since the scan starts by itself, there has to be a way to stop it — dropping a folder with 50 thousand photos should not tie your hands for several minutes.

Only **the preview** can be stopped, because it merely reads files. Renaming and undoing cannot be interrupted on purpose: the undo log is written once the loop finishes, so breaking it halfway would leave renamed files with no way back.

### The "State" column

The table shows **all** the files in the folder, not just the ones to be renamed:

| State | Background | Meaning |
|---|---|---|
| `to rename` | none | the name does not match the EXIF, it will be changed |
| `unchanged` | green | the name is already right — nothing will happen to it |
| `skipped` | yellow | the name cannot be worked out; the reason is in the "Notes" column |

So opening a finished folder gives you **confirmation** that every file is right, instead of an empty table that looks like a failure. It doubles as an archive check: if years later some file gets renamed by hand or dropped in from another source, it shows up as `to rename` among the green ones.

State is an ordinary text column, so it sorts on a header click and works when the colours cannot be seen. The colour is only an extra.

The **Show only files to rename** switch limits the view to what will actually change. Flipping it does not start a new scan — it redraws the table from the remembered result.

The switch only hides rows that could not be ticked anyway, so it never loses a selection.

### Looking at a photo

**Double-clicking a row** opens the file in the default photo viewer. It works for any state — including skipped files, which helps when checking why the tool could not name them.

The path is resolved against what is actually on disk: during a preview the file is still under its old name, after a commit it is already under the new one. If the file is gone (moved outside the tool), a message offers to refresh the list.

The scan runs in a separate runspace, so the window does not freeze — with 2000 files the progress bar keeps moving.

The window holds no naming logic. It runs `Rename-Photos.ps1` with the `-PassThru` switch and only displays the returned objects, so there are no two copies of the engine that could drift apart.

### The language list

The list at the top right switches the interface between **English** and **Polski** without restarting the window — the settings, the ticks and the preview result all stay where they are. Because the "Source" and "Notes" columns arrive as finished text from the engine, the folder is read again right after the switch, so the whole table ends up in one language. The scan can be stopped like any other preview.

The choice is written to **`PhotoRename.config.json`** next to the scripts and applies the next time, to the console as well. The file sits in the tool's own folder rather than in your user profile, so copying the folder takes the settings with it. If the folder is read-only the language still works until the window is closed, and the status bar says it could not be saved.

A `-Language` passed on the command line always wins over the saved choice, and the saved choice wins over the Windows display language.

---

## Quick start (console)

```powershell
cd C:\CLAUDE\PhotoRename
.\Rename-Photos.ps1 -Path D:\Photos -Recurse
```

That is a **preview** only — it shows an "old name → new name" table and touches nothing.

The default name looks like this:

```
20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg
└──── UTC + ms ────┘ └── local time ─┘ └── model ──┘
```

The first part is UTC time — it guarantees that sorting by name matches chronology, even when the photos come from several time zones. The second is the local time of the place where the photo was taken. The offset is not in the name, because it is the difference between those two. Details and alternatives: [Name format](#name-format) and [A trip across several zones](#a-trip-across-several-zones-chronological-order).

Short names with local time only: `-Format 'yyyyMMdd_HHmmss'`.

When the result looks right:

```powershell
.\Rename-Photos.ps1 -Path D:\Photos -Recurse -Commit
```

A log is written, and the whole operation can be undone with it:

```powershell
.\Rename-Photos.ps1 -Undo rename-log-20260907-101500.csv
```

Logs land in the **`logs\`** subfolder, and undoing needs only the file name — the script looks for it in `logs\`, then next to itself (for the older layout). A full path works too, and `-LogPath` lets you name your own.

### When PowerShell refuses to run the script

> `Rename-Photos.ps1 cannot be loaded because running scripts is disabled on this system`

A fresh Windows has its script execution policy set to `Restricted`. Two ways out:

**A. The launcher — changes no system setting.** Use `Zmien-Nazwy.cmd` instead of the `.ps1`, with the same parameters:

```
Zmien-Nazwy.cmd -Path D:\Photos -Recurse
Zmien-Nazwy.cmd -Path D:\Photos -Recurse -Commit
```

**B. Allow your own scripts once and for all.** Needs no administrator rights:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

`RemoteSigned` lets locally created scripts through and still demands a signature from anything downloaded, which is the smallest loosening that does the job. To check the state: `Get-ExecutionPolicy -List`.

To unblock only for the lifetime of one PowerShell window: `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`.

Note: if you copy the folder from the internet or from an e-mail, the files get a zone marker and `RemoteSigned` will block them. Then either use the launcher, or take the marker off: `Get-ChildItem C:\CLAUDE\PhotoRename -Recurse | Unblock-File`.

### A path with a trailing backslash

> `Test-Path : Illegal characters in path.`

A quoted path ending in a backslash — `-Path 'D:\Photos\'` — is a well-known Windows trap: the trailing `\` escapes the quotation mark, so the receiving side glues the arguments into one. The launcher and the script now spot and repair that, but the simplest thing is not to write the trailing backslash at all:

```powershell
.\Zmien-Nazwy.cmd -Path 'D:\Photos' -Recurse
```

(Tab completion of a folder name in PowerShell adds that backslash by itself — it is worth deleting.)

---

## What the time zone problem actually is

A phone records **the reading of its own clock** in the photo (`DateTimeOriginal`) — that is, the local time of whichever zone the clock was set to. If you flew to Tokyo with automatic time zone switched off, a photo from Tokyo carries a Warsaw hour in its EXIF. Ordinary renaming tools write that wrong hour into the file name.

This tool does it differently:

1. **It establishes the moment in UTC** — from `DateTimeOriginal` minus the camera clock offset (the `OffsetTimeOriginal` tag, or, when it is missing, from the difference between `DateTimeOriginal` and GPS time).
2. **It establishes the zone from the coordinates** — it checks which time zone boundary polygon the point falls in, and gets an IANA name, e.g. `Asia/Tokyo`.
3. **It converts UTC into the local time of that zone** — taking into account the daylight saving rules in force on that particular day.

An example: a photo from Tokyo, phone clock on Warsaw time (`14:32:05 +02:00`) → UTC `12:32:05` → Tokyo is `+09:00` → the name **`20260715_123205000Z-20260715_213205-Pixel_10_Pro.jpg`**, that is `21:32:05` Tokyo time.

### Why GPS time is not taken directly

`GPSDateStamp` / `GPSTimeStamp` is the time of the **last satellite fix**, which may be seconds or minutes older than the photo itself. The exact shutter time is in `DateTimeOriginal`. So GPS time serves only to work out which UTC offset the camera clock was set to (rounded to 15 minutes — every zone in the world is a multiple of 15 minutes), and the seconds come from `DateTimeOriginal`.

---

## A trip across several zones: chronological order

If a folder holds photos from two time zones, **names carrying the local time of the place will not sort chronologically**. That is not a defect but an unavoidable consequence: crossing from Greece (`Europe/Athens`, UTC+3) into Albania (`Europe/Tirane`, UTC+2) turns the local clock back an hour, so a photo taken later gets an earlier name.

The same instant, 12:00 UTC, is 15:00 in Greece and 14:00 in Albania.

There are three ways out. The first gives you both at once and is the recommended one.

### A. UTC time at the front of the name — the `%u` marker (default)

This is the default format, so there is nothing to pass:

```powershell
.\Rename-Photos.ps1 -Path D:\Trip -Recurse
```

```
20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg
└──── UTC + ms ────┘ └── local time ─┘ └── model ──┘
```

The first part is UTC with milliseconds — one global time axis, with no jumps at zone boundaries and no going backwards when the clocks change. Sorting by name is **identical** to chronological order, always. The second part carries the local time of the place, the third the device model.

The offset is not in the name because it would be redundant: once you see UTC and local time, the offset is their difference. If you do want it spelled out, add `%z`: `-Format '%u-yyyyMMdd_HHmmss(%z)'` → `...070725(+0300)`. Keep the brackets — without them a negative offset (`-0200`) blends into the separating dash.

Advantages the other two variants do not have:

- **the true local time of the place** stays in the name — nothing is converted into a foreign zone
- **stable** — the name depends only on the EXIF, so adding photos renumbers nothing and a second run changes nothing
- **milliseconds remove collisions** — no `_1` suffixes on burst shots

The price is the length of the name (52 characters for a Pixel) and two similar stamps side by side — which is why the first one ends in the letter `Z`, so you can see which is which.

Checked on 380 photos from a Greece–Albania trip: 0 places breaking chronology (there were 6) and 0 collision suffixes (there were 48).

The first part is computed from the EXIF as `DateTimeOriginal` − `OffsetTimeOriginal` + `SubSecTimeOriginal`, so it works regardless of the current file name and of the camera maker. On Pixel files it reproduces exactly the stamp the phone wrote into the original `PXL_...` name (a Pixel names files with UTC time) — verified on 380 of 380 files to the millisecond.

**Photos that cannot be placed on the UTC axis** (no GPS and no `OffsetTimeOriginal` tag) are skipped under `%u` and listed in the "Skipped" section — because the first part would have to lie. Without `%u` they are named normally, straight from `DateTimeOriginal`.

### B. One reference zone — `-ReferenceZone`

Every name in one zone, for instance the one the trip started in. The UTC part is not needed here — the reference zone guarantees the order by itself — so the format gets shorter:

```powershell
.\Rename-Photos.ps1 -Path D:\Trip -Recurse -Format 'yyyyMMdd_HHmmss' -ReferenceZone 'Europe/Athens'
```

| File | Place | Name |
|---|---|---|
| 09:40 UTC | Greece | `20260819_124000.jpg` |
| 10:00 UTC | Albania | `20260819_130000.jpg` |
| 10:20 UTC | Albania | `20260819_132000.jpg` |

The order is always right, there are no name collisions, and it is **stable** — adding photos later renumbers nothing. The "Place" column in the report still shows where the photo was actually taken, and `-Inspect` prints both zones.

The price is visible in the name of the Albanian photo: `13:00` is Athens time, on the spot it was `12:00`. Between Greece and Albania the drift is an hour — in practice, not much.

Sensible reference zones: the one the trip started in, or your home one (`Europe/Warsaw`). Photos with no GPS but with an `OffsetTimeOriginal` tag are converted as well, so the whole folder comes out consistent.

### C. A sequence number — `-Sequence`

Keeps the local time of the place and forces the order with a number assigned by UTC time. The UTC part is superfluous here, so the format gets shorter:

```powershell
.\Rename-Photos.ps1 -Path D:\Trip -Recurse -Format 'yyyyMMdd_HHmmss' -Sequence
```

| File | Place | Name |
|---|---|---|
| 09:40 UTC | Greece | `0006_20260819_124000.jpg` |
| 10:00 UTC | Albania | `0007_20260819_120000.jpg` |
| 10:20 UTC | Albania | `0008_20260819_122000.jpg` |

The name tells the truth about local time and sorts chronologically. The numbering also removes name collisions.

The downside: the numbering is computed for the set being processed, so **adding photos and running again renumbers everything from scratch**. It suits a closed folder from one trip well, a growing library not at all. The script warns about it on every use.

The width of the number is however many digits the set needs, minimum 4.

### Which one to use

**A** (`%u`) — the default format. The only one that gives you the true local time, chronology and stability at once. Take it unless long names bother you.

**B** (`-ReferenceZone`, together with `-Format 'yyyyMMdd_HHmmss'`) — when you want short, clean names with a single date and time, and accept that some photos will show an hour from a foreign zone. Pick the zone most of your photos are in — then the fewest files change name.

**C** (`-Sequence`) — rarely needed these days; `%u` does the same without the renumbering. It makes sense if you prefer a short number to a full UTC stamp and the folder is closed.

Combining them makes no sense — each one guarantees the order on its own.

---

## Supported files

| Format | Time from | Coordinates from | Model from |
|---|---|---|---|
| JPG / JPEG | EXIF | EXIF GPS | `Model` tag |
| HEIC / HEIF | EXIF in an ISO-BMFF container | EXIF GPS | `Model` tag |
| DNG / TIF / TIFF | EXIF | EXIF GPS | `Model` tag |
| MP4 / MOV / 3GP (`-IncludeVideo`) | `mvhd` atom (UTC time) | `©xyz` atom (ISO 6709) | `meta`, `©mod`, `smta/mdln` atoms |

A Pixel 10 Pro writes JPEG with an `OffsetTimeOriginal` tag and full GPS by default, which is the best possible case. Motion photos are a single JPEG file on that phone, so there are no separate `.MP4` files to tie together.

Videos are **skipped** by default — add `-IncludeVideo`. A video with no GPS coordinates is skipped, because `mvhd` gives UTC time and without a location there is no telling which local time applies. The device name is read from the container atoms — details in [The camera model in the name](#the-camera-model-in-the-name).

---

## When the file is missing data

`Auto` mode (the default) walks down this ladder:

| Situation | What it does | Label in the "Source" column |
|---|---|---|
| coordinates + clock offset | zone from GPS, converted to local time | `GPS-zone/OffsetTimeOriginal` |
| coordinates, no offset tag, GPS time present | offset computed from the difference | `GPS-zone/DateTimeOriginal-GPS` |
| coordinates, nothing else | assumes the clock was already in that zone (with a note in the report) | `GPS-zone` |
| no coordinates, `OffsetTimeOriginal` present | camera clock time unchanged | `ExifOffset` |
| neither of the two | `DateTimeOriginal` literally | `LocalAsIs` |
| no capture date | file skipped, listed in the "Skipped" section | — |

Every case but the first is listed in the **Notes** section, so you can see what the tool was unsure about.

To process only the photos whose zone really follows from GPS, and skip the rest:

```powershell
.\Rename-Photos.ps1 -Path D:\Photos -Recurse -TimeSource Gps
```

---

## Checking a single file

```powershell
.\Rename-Photos.ps1 -Path D:\Photos\PXL_20260715_123205123.jpg -Inspect
```

```
  format         : JPEG
  camera         : Google Pixel 10 Pro
  coordinates    : 35.676200, 139.650300
  zone from GPS  : Asia/Tokyo
  camera clock   : UTC+02:00
  local time     : 2026-07-15 21:32:05 +09:00
  time source    : GPS-zone/OffsetTimeOriginal
  new name       : 20260715_213205.jpg
  note           : camera clock was on +02:00, the location is on +09:00
```

---

## Name format

By default `%u-yyyyMMdd_HHmmss-%m` → `20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg`

Shorter, local time only → `-Format 'yyyyMMdd_HHmmss'` → `20260819_150007.jpg`

### The camera model in the name

The last part of the default name is the `%m` marker — the `Model` tag from the EXIF, with spaces turned into underscores so that the dash stays purely a separator of parts:

| `Model` in EXIF | In the name |
|---|---|
| `Pixel 10 Pro` | `Pixel_10_Pro` |
| `Canon EOS 5D Mark IV` | `Canon_EOS_5D_Mark_IV` |
| `ILCE-7M3` | `ILCE-7M3` |

Characters forbidden in file names are stripped. When the file holds no device name, the marker disappears **together with the separator before it**, so the name does not end in a dangling dash: `20260715_123205000Z-20260715_213205.mp4`.

**In videos the model is not in the EXIF**, because mp4 has none. So the tool looks in four places in the container, in this order:

| Source | Who writes it that way | Example |
|---|---|---|
| `moov/udta/©mod` | the QuickTime standard | `iPhone 15 Pro` |
| `moov/udta/smta/mdln` | Samsung | `SM-A546B` |
| `moov/udta/meta` → key `com.android.model` | Android, Pixel included | `Pixel 10 Pro` |
| `moov/meta` → key `com.apple.quicktime.model` | iOS | `iPhone 15 Pro` |

The last two are a `keys` list of key names and an `ilst` list of values, linked by an index. Keys ending in `.model` are taken (and `.make`/`.manufacturer` for the maker), so it works for manufacturers I have never laid eyes on as well.

Thanks to that, a video and a photo from the same phone get **the same part of the name** — Pixel `Pixel_10_Pro`, Samsung `SM-A546B`. The `auth` field in Samsung files does hold a prettier `Galaxy A54 5G`, but it is an author field that in other files may hold anything, so it is not used.

Without the model in the name: `-Format '%u-yyyyMMdd_HHmmss'`.

### A fixed prefix or suffix

Whatever the format, you can glue your own text on:

```powershell
# 20260819_040725644Z-20260819_070725-Pixel_10_Pro-Greece.jpg
.\Rename-Photos.ps1 -Path D:\Photos -Recurse -Suffix '-Greece'

# Holiday-20260819_040725644Z-20260819_070725-Pixel_10_Pro.jpg
.\Rename-Photos.ps1 -Path D:\Photos -Recurse -Prefix 'Holiday-'
```

You type the separator (`-` or `_`) yourself — the text is inserted literally.

**Do not put such text into `-Format`.** In a date format the letters are specifiers, so `-Format 'yyyyMMdd_HHmmss_FOTO'` would give `20260819_150007_OTO` (`F` means fractions of a second), and `_DATA` would lose the `t` (the AM/PM marker). `-Prefix` and `-Suffix` are glued on after the date has been formatted, so any text passes through untouched. Characters forbidden in file names (`\ / : * ? " < > |`) are rejected straight away with a message.

On a collision the counter goes right at the end, after the suffix — though with the default format collisions do not happen, because the milliseconds in the UTC part make the name unique.

### Your own date format

`-Format` takes a [.NET date format](https://learn.microsoft.com/dotnet/standard/base-types/custom-date-and-time-format-strings) plus four markers of its own:

| Marker | Meaning | Example |
|---|---|---|
| `%u` | UTC time with milliseconds and the letter `Z` | `20260819_040725644Z` |
| `%m` | device model (EXIF, or container atoms in videos) | `Pixel_10_Pro` |
| `%z` | zone offset | `+0900` |
| `%Z` | IANA zone name (`/` turned into `-`) | `Asia-Tokyo` |

The format itself describes local time; `%u` is the only way to get names that sort chronologically when photos come from several zones — see the section on the trip above.

```powershell
# 20260715_213205_+0900_Asia-Tokyo.jpg
-Format 'yyyyMMdd_HHmmss_%z_%Z'

# 2026-07-15_21-32-05.jpg
-Format 'yyyy-MM-dd_HH-mm-ss'

# with sub-seconds from the SubSecTimeOriginal tag: 20260715_213205_123.jpg
-Format 'yyyyMMdd_HHmmss_fff'

# with a prefix
-Format 'IMG_yyyyMMdd_HHmmss'
```

---

## How renaming behaves

- **Nothing without `-Commit`.** A preview by default.
- **It never overwrites.** When a name is taken, it appends `_1`, `_2`, …
- **Paired files get the same name.** `IMG_1.dng` + `IMG_1.jpg` → `20260715_213205.dng` + `20260715_213205.jpg`. This covers `.xmp` and `.aae` files too. Switch it off with `-NoGroupSidecars`. Photos and videos are never tied together.
- **It recognises swaps and chains.** If file A is to take file B's name and B is to take A's, it goes through a temporary name. So does the undo.
- **It can be run repeatedly.** Files already named correctly are counted as "Already correct" and left alone.
- **It changes names only.** It does not move files between folders and does not modify their contents or EXIF.

---

## Performance

About **8 ms per file** (2000 files ≈ 16 s). The cost is dominated by opening the file and the antivirus scanning it — looking the zone up from the geometry takes 0.1–0.3 ms. Script start-up is about 0.2 s.

---

## What is in the folder

| File | Role |
|---|---|
| `Rename-Photos.ps1` | the engine and the console interface |
| `PhotoRename-GUI.ps1` | the window; runs the engine with `-PassThru` and displays the result |
| `PhotoRename-GUI.cmd` | starts the window in STA mode, bypassing the script policy |
| `Zmien-Nazwy.cmd` | a launcher that bypasses the script execution policy; passes parameters through |
| `Strings.ps1` | every text the user sees, English and Polish, in one place |
| `Config.ps1` | reads and writes the settings file; optional, the engine works without it |
| `PhotoRename.config.json` | the remembered language; created when it is first chosen in the window |
| `PhotoTime.cs` | the library: reading EXIF, zone geometry, time conversion |
| `PhotoTime.dll` | the compiled version of the above, created automatically on the first run |
| `tzdata.bin` | time zone boundaries + daylight saving rules (2.8 MB) |
| `VERSION` | the version number — the one place it is raised |
| `LICENSE` | the MIT license — covers the code |
| `NOTICE.md` | provenance and licenses of the data in `tzdata.bin` |
| `CHANGELOG.md` | change history and numbering rules |
| `logs` | undo logs, one file per rename carried out |
| `build/Update-TzData.ps1` | rebuilds `tzdata.bin` from fresh sources |
| `build/TzBuild.cs` | converts the source data into `tzdata.bin` |
| `build/TestGen.cs` | generates test files with controlled EXIF |
| `build/TripGen.cs` | generates the "a trip across two time zones" set |

`PhotoTime.dll` is compiled on the first run by the C# compiler built into .NET Framework (present in every Windows since version 8). If the folder is read-only, the script compiles in memory — it works, only every start takes about a second longer. `PhotoTime.dll` can safely be deleted; it comes back by itself.

To move the tool to another computer you need `Rename-Photos.ps1`, `Strings.ps1`, `PhotoTime.cs` and `tzdata.bin` — plus `Zmien-Nazwy.cmd` if the script execution policy is at its default over there too.

---

## Time zone data

`tzdata.bin` holds 304 IANA zones, 992 boundary polygons (4.16 million points) and 116,928 time transitions — 2.8 MB in all after compression.

- **Boundaries**: [timezone-boundary-builder](https://github.com/evansiroky/timezone-boundary-builder), the `with-oceans-1970` variant (ODbL license). "With oceans" means every point on Earth has a zone assigned, at sea as well — a photo from the deck of a ship gets a sensible name too. "1970" means every zone whose rules have differed since 1970 is kept.
- **Daylight saving rules**: the IANA tzdata database (version **2026c**) in the packed form from the [moment-timezone](https://github.com/moment/moment-timezone) package (MIT license).

Boundary coordinates are rounded to 0.001 degree (about 111 m). That matters only for a photo taken closer than roughly 100 m to a zone boundary.

The time rules are not taken from Windows — Windows uses its own zone identifiers, and getting from IANA names to those would need an extra mapping table and would lose some zones. So the IANA rules live in `tzdata.bin` and the result does not depend on how up to date Windows is.

### Updating

Zone rules change a few times a year. To refresh the data:

```powershell
.\build\Update-TzData.ps1
```

The script downloads both sources (about 50 MB), rebuilds `tzdata.bin` and cleans up after itself. It needs the internet.

### One oddity: the names of sea zones

On the open sea a zone gets a stand-in name. The point 40°N 30°W (the Atlantic, north of the Azores) shows up as `Atlantic/South_Georgia`. The offset **is correct** (`-02:00`, the nautical time for that band) — it is only the name of a representative, because the "1970" variant merges zones with identical rules, and the only land zone permanently on `-02:00` is South Georgia. What counts for a file name is the offset, so this has no effect on the result. Land zones have proper names (`Europe/Warsaw`, `Asia/Tokyo`, `Asia/Kathmandu`).

---

## Every parameter

| Parameter | Description |
|---|---|
| `-Path <paths>` | files or folders; the current directory by default |
| `-Recurse` | go into subfolders |
| `-Commit` | carry the rename out (without it, a preview only) |
| `-Only <paths>` | rename only these files, even though the whole set from `-Path` is processed; this is what ticking in the window uses |
| `-Inspect` | print everything that could be read from each file, then stop |
| `-Format <pattern>` | the name format; `%u-yyyyMMdd_HHmmss-%m` by default |
| `-Prefix <text>` | text before the date, literally, e.g. `'PXL_'` |
| `-Suffix <text>` | text after the date, literally, e.g. `'_PXL'` |
| `-ReferenceZone <zone>` | express every time in one IANA zone, e.g. `'Europe/Athens'` |
| `-Sequence` | add a sequence number by UTC time at the front of the name |
| `-TimeSource <mode>` | `Auto` (default), `Gps`, `Exif`, `Local` |
| `-Extension <list>` | your own list of extensions, e.g. `-Extension jpg,dng` |
| `-IncludeVideo` | cover `mp4`, `mov`, `3gp` as well |
| `-NoGroupSidecars` | do not tie together files sharing a base name |
| `-Language <lang>` | `auto` (the language saved in the window, otherwise the Windows one), `en`, `pl` |
| `-LogPath <file>` | where to write the undo log |
| `-Undo <file>` | undo a rename from a log |
| `-PassThru` | return a result object instead of a text report (this is what the GUI uses) |
| `-DataFile <file>` | another location for `tzdata.bin` |
| `-Verbose` | show the tzdata version and the data loading time |

Full help: `Get-Help .\Rename-Photos.ps1 -Full`

---

## Tests

`build/TestGen.cs` generates 21 files with controlled EXIF, covering among others:

- Warsaw in winter (`+01:00`) and in summer (`+02:00`)
- Tokyo with the clock set to Warsaw time
- a missing `OffsetTimeOriginal` tag (offset computed from GPS time)
- no GPS; no GPS and no offset
- the southern hemisphere on summer time in January (Sydney `+11:00`)
- zones that are not whole hours (Kathmandu `+05:45`) and `+14:00` (Kiritimati)
- the moment the clocks change in Poland: `02:59 +02:00` and half an hour later `02:29 +01:00`
- name collisions, a `.jpg` + `.dng` pair, HEIC, MP4 with and without GPS

Compiling and running the generator:

```powershell
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" -nologo -r:System.Drawing.dll -out:build\TestGen.exe build\TestGen.cs
.\build\TestGen.exe C:\temp\testdata
.\Rename-Photos.ps1 -Path C:\temp\testdata -IncludeVideo -Inspect
```

The generator prints the expected result for each file, so all you have to do is compare it with what `-Inspect` shows.
